import CalculationCore
import CanonicalCoding
import Foundation

/// Pure Swift cross-platform `actor` implementation of all `ProjectStore` repositories.
/// Enforces immutable append-only runs, typed port compatibility, DAG cycle detection,
/// transactional cascade deletes, and computed transitive staleness.
public actor InMemoryProjectStore:
    ProjectRepository,
    CalculationRunRepository,
    ProjectGraphRepository,
    CatalogSnapshotRepository,
    ReportExportRepository,
    UserEquipmentRepository
{
    private let clock: any ProjectClock
    private let idGenerator: any IdentifierGenerator

    private var projects: [String: ProjectRecord] = [:]
    private var slots: [String: SlotRecord] = [:]
    private var runs: [String: CalculationRunRecord] = [:]
    private var linksByDownstreamKey: [LinkKey: SlotLinkRecord] = [:]
    private var snapshotsBySHA: [String: CatalogSnapshotRecord] = [:]
    private var exportsById: [String: ReportExportRecord] = [:]
    private var userEquipmentById: [String: UserEquipmentRecord] = [:]

    private struct LinkKey: Hashable {
        let downstreamSlotId: String
        let downstreamPort: ProjectPort
    }

    public init(
        clock: any ProjectClock = SystemProjectClock(),
        idGenerator: any IdentifierGenerator = UUIDIdentifierGenerator()
    ) {
        self.clock = clock
        self.idGenerator = idGenerator
    }

    private func nowISO() -> String {
        CanonicalTimestamp.format(clock.now())
    }

    // MARK: - ProjectRepository

    public func createProject(_ draft: ProjectDraft) async throws -> ProjectRecord {
        let trimmed = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ProjectStoreError.invalidInput("Project name must not be empty.")
        }
        let timestamp = nowISO()
        let record = ProjectRecord(
            projectId: idGenerator.nextIdentifier(),
            name: trimmed,
            siteName: draft.siteName,
            customerName: draft.customerName,
            notes: draft.notes,
            normativeProfile: "RU",
            createdAt: timestamp,
            updatedAt: timestamp,
            isArchived: false,
            revision: 1
        )
        projects[record.projectId] = record
        return record
    }

    public func project(id: String) async throws -> ProjectRecord? {
        projects[id]
    }

    public func listProjects(includeArchived: Bool) async throws -> [ProjectSummary] {
        projects.values
            .filter { includeArchived || !$0.isArchived }
            .sorted { ($0.updatedAt, $0.projectId) > ($1.updatedAt, $1.projectId) }
            .map { project in
                let count = slots.values.filter { $0.projectId == project.projectId }.count
                return ProjectSummary(
                    projectId: project.projectId,
                    name: project.name,
                    updatedAt: project.updatedAt,
                    isArchived: project.isArchived,
                    slotCount: count
                )
            }
    }

    public func updateMetadata(
        id: String,
        expectedRevision: Int,
        patch: ProjectMetadataPatch
    ) async throws -> ProjectRecord {
        guard let existing = projects[id] else {
            throw ProjectStoreError.projectNotFound(id)
        }
        guard existing.revision == expectedRevision else {
            throw ProjectStoreError.revisionConflict(
                projectId: id,
                expected: expectedRevision,
                actual: existing.revision
            )
        }
        let nextName = (patch.name ?? existing.name).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nextName.isEmpty else {
            throw ProjectStoreError.invalidInput("Updated project name must not be empty.")
        }
        let updated = ProjectRecord(
            projectId: existing.projectId,
            name: nextName,
            siteName: patch.siteName ?? existing.siteName,
            customerName: patch.customerName ?? existing.customerName,
            notes: patch.notes ?? existing.notes,
            normativeProfile: existing.normativeProfile,
            createdAt: existing.createdAt,
            updatedAt: nowISO(),
            isArchived: existing.isArchived,
            revision: existing.revision + 1
        )
        projects[id] = updated
        return updated
    }

    public func setArchived(id: String, archived: Bool) async throws -> ProjectRecord {
        guard let existing = projects[id] else {
            throw ProjectStoreError.projectNotFound(id)
        }
        let updated = ProjectRecord(
            projectId: existing.projectId,
            name: existing.name,
            siteName: existing.siteName,
            customerName: existing.customerName,
            notes: existing.notes,
            normativeProfile: existing.normativeProfile,
            createdAt: existing.createdAt,
            updatedAt: nowISO(),
            isArchived: archived,
            revision: existing.revision + 1
        )
        projects[id] = updated
        return updated
    }

    public func deleteProject(id: String) async throws {
        guard projects[id] != nil else {
            throw ProjectStoreError.projectNotFound(id)
        }
        let slotIds = Set(slots.values.filter { $0.projectId == id }.map(\.slotId))

        // Mirror ON DELETE CASCADE for links/slots/runs/lineage & ON DELETE SET NULL for report_exports
        linksByDownstreamKey = linksByDownstreamKey.filter { _, link in
            link.projectId != id
        }
        let runIdsToDelete = Set(runs.values.filter { run in
            if let sId = run.slotId { return slotIds.contains(sId) }
            return false
        }.map(\.runId))
        for rId in runIdsToDelete {
            runs.removeValue(forKey: rId)
        }
        for sId in slotIds {
            slots.removeValue(forKey: sId)
        }
        for (eId, exp) in exportsById where exp.projectId == id {
            exportsById[eId] = ReportExportRecord(
                exportId: exp.exportId,
                projectId: nil,
                reportKind: exp.reportKind,
                format: exp.format,
                language: exp.language,
                documentSHA256: exp.documentSHA256,
                runIds: exp.runIds,
                createdAt: exp.createdAt
            )
        }
        projects.removeValue(forKey: id)
    }

    // MARK: - CalculationRunRepository

    private func verifiedResultDigest(for run: NewCalculationRun) throws -> String {
        guard run.resultDigest.count == 64, run.resultDigest.allSatisfy(\.isHexDigit) else {
            throw ProjectStoreError.invalidInput("resultDigest must be 64 hex characters.")
        }
        let recomputed: String
        do {
            recomputed = try CanonicalJSON.digest(
                jsonData: run.resultJSON,
                excludingPaths: ResultDigestPolicy.v1ExcludedPaths
            )
        } catch {
            throw ProjectStoreError.invalidInput("Unable to parse resultJSON for digest verification: \(error.localizedDescription)")
        }
        guard recomputed == run.resultDigest.lowercased() else {
            throw ProjectStoreError.invalidInput(
                "resultDigest mismatch: caller supplied '\(run.resultDigest)' but recomputed '\(recomputed)'."
            )
        }
        return recomputed
    }

    public func saveStandalone(_ run: NewCalculationRun) async throws -> CalculationRunRecord {
        let verifiedDigest = try verifiedResultDigest(for: run)
        let timestamp = nowISO()
        let record = CalculationRunRecord(
            runId: idGenerator.nextIdentifier(),
            slotId: nil,
            moduleId: run.moduleId,
            mode: run.mode,
            status: run.status,
            inputPayloadVersion: run.inputPayloadVersion,
            outputPayloadVersion: run.outputPayloadVersion,
            inputJSON: run.inputJSON,
            inputSHA256: CanonicalJSON.sha256Hex(of: run.inputJSON),
            resultJSON: run.resultJSON,
            resultDigest: verifiedDigest,
            resultDigestPolicy: ResultDigestPolicy.v1Identifier,
            provenance: run.provenance,
            computedAt: timestamp,
            supersededByRunId: nil,
            isCurrent: true,
            isLegacyPayload: run.isLegacyPayload,
            lineage: []
        )
        runs[record.runId] = record
        return record
    }

    public func saveInSlot(
        _ run: NewCalculationRun,
        slotId: String,
        lineage: [LineageEntry]
    ) async throws -> CalculationRunRecord {
        let verifiedDigest = try verifiedResultDigest(for: run)
        guard let slot = slots[slotId] else {
            throw ProjectStoreError.slotNotFound(slotId)
        }
        guard slot.moduleId == run.moduleId else {
            throw ProjectStoreError.invalidInput(
                "Run module \(run.moduleId.rawValue) does not match slot module \(slot.moduleId.rawValue)."
            )
        }
        for entry in lineage {
            guard runs[entry.upstreamRunId] != nil else {
                throw ProjectStoreError.invalidLineage("Upstream run '\(entry.upstreamRunId)' does not exist.")
            }
            guard entry.upstreamResultDigest.count == 64 else {
                throw ProjectStoreError.invalidLineage("Invalid upstreamResultDigest length.")
            }
        }

        let timestamp = nowISO()
        let newRunId = idGenerator.nextIdentifier()

        // Mark previous current run in this slot as superseded
        if let prevCurrent = runs.values.first(where: { $0.slotId == slotId && $0.isCurrent }) {
            runs[prevCurrent.runId] = CalculationRunRecord(
                runId: prevCurrent.runId,
                slotId: prevCurrent.slotId,
                moduleId: prevCurrent.moduleId,
                mode: prevCurrent.mode,
                status: prevCurrent.status,
                inputPayloadVersion: prevCurrent.inputPayloadVersion,
                outputPayloadVersion: prevCurrent.outputPayloadVersion,
                inputJSON: prevCurrent.inputJSON,
                inputSHA256: prevCurrent.inputSHA256,
                resultJSON: prevCurrent.resultJSON,
                resultDigest: prevCurrent.resultDigest,
                resultDigestPolicy: prevCurrent.resultDigestPolicy,
                provenance: prevCurrent.provenance,
                computedAt: prevCurrent.computedAt,
                supersededByRunId: newRunId,
                isCurrent: false,
                isLegacyPayload: prevCurrent.isLegacyPayload,
                lineage: prevCurrent.lineage
            )
        }

        let record = CalculationRunRecord(
            runId: newRunId,
            slotId: slotId,
            moduleId: run.moduleId,
            mode: run.mode,
            status: run.status,
            inputPayloadVersion: run.inputPayloadVersion,
            outputPayloadVersion: run.outputPayloadVersion,
            inputJSON: run.inputJSON,
            inputSHA256: CanonicalJSON.sha256Hex(of: run.inputJSON),
            resultJSON: run.resultJSON,
            resultDigest: verifiedDigest,
            resultDigestPolicy: ResultDigestPolicy.v1Identifier,
            provenance: run.provenance,
            computedAt: timestamp,
            supersededByRunId: nil,
            isCurrent: true,
            isLegacyPayload: run.isLegacyPayload,
            lineage: lineage
        )
        runs[newRunId] = record

        if let proj = projects[slot.projectId] {
            projects[slot.projectId] = ProjectRecord(
                projectId: proj.projectId,
                name: proj.name,
                siteName: proj.siteName,
                customerName: proj.customerName,
                notes: proj.notes,
                normativeProfile: proj.normativeProfile,
                createdAt: proj.createdAt,
                updatedAt: timestamp,
                isArchived: proj.isArchived,
                revision: proj.revision + 1
            )
        }

        return record
    }

    public func run(id: String) async throws -> CalculationRunRecord? {
        runs[id]
    }

    public func currentRun(slotId: String) async throws -> CalculationRunRecord? {
        runs.values.first { $0.slotId == slotId && $0.isCurrent }
    }

    public func history(slotId: String) async throws -> [CalculationRunRecord] {
        runs.values
            .filter { $0.slotId == slotId }
            .sorted { ($0.computedAt, $0.runId) > ($1.computedAt, $1.runId) }
    }

    public func standaloneRuns(module: ModuleID?, limit: Int) async throws -> [CalculationRunSummary] {
        guard limit > 0 else { return [] }
        return Array(
            runs.values
                .filter { $0.slotId == nil && (module == nil || $0.moduleId == module) }
                .sorted { ($0.computedAt, $0.runId) > ($1.computedAt, $1.runId) }
                .prefix(limit)
                .map {
                    CalculationRunSummary(
                        runId: $0.runId,
                        moduleId: $0.moduleId,
                        mode: $0.mode,
                        status: $0.status,
                        resultDigest: $0.resultDigest,
                        computedAt: $0.computedAt,
                        isCurrent: $0.isCurrent
                    )
                }
        )
    }

    // MARK: - ProjectGraphRepository

    public func addSlot(
        projectId: String,
        moduleId: ModuleID,
        instanceLabel: String = "default"
    ) async throws -> SlotRecord {
        guard projects[projectId] != nil else {
            throw ProjectStoreError.projectNotFound(projectId)
        }
        let label = instanceLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else {
            throw ProjectStoreError.invalidInput("instanceLabel must not be empty.")
        }
        if slots.values.contains(where: { $0.projectId == projectId && $0.moduleId == moduleId && $0.instanceLabel == label }) {
            throw ProjectStoreError.duplicateSlot(moduleId: moduleId, instanceLabel: label)
        }
        let record = SlotRecord(
            slotId: idGenerator.nextIdentifier(),
            projectId: projectId,
            moduleId: moduleId,
            instanceLabel: label,
            createdAt: nowISO()
        )
        slots[record.slotId] = record
        return record
    }

    public func slots(projectId: String) async throws -> [SlotRecord] {
        slots.values
            .filter { $0.projectId == projectId }
            .sorted { ($0.createdAt, $0.slotId) < ($1.createdAt, $1.slotId) }
    }

    public func link(_ draft: SlotLinkDraft) async throws -> SlotLinkRecord {
        guard let upSlot = slots[draft.upstreamSlotId] else {
            throw ProjectStoreError.slotNotFound(draft.upstreamSlotId)
        }
        guard let downSlot = slots[draft.downstreamSlotId] else {
            throw ProjectStoreError.slotNotFound(draft.downstreamSlotId)
        }
        guard upSlot.projectId == draft.projectId, downSlot.projectId == draft.projectId else {
            throw ProjectStoreError.crossProjectLink(
                upstreamProject: upSlot.projectId,
                downstreamProject: downSlot.projectId
            )
        }
        guard draft.upstreamSlotId != draft.downstreamSlotId else {
            throw ProjectStoreError.cycleDetected(path: [draft.upstreamSlotId, draft.downstreamSlotId])
        }
        guard ProjectPortCompatibility.isCompatible(
            upstreamModule: upSlot.moduleId,
            upstreamPort: draft.upstreamPort,
            downstreamModule: downSlot.moduleId,
            downstreamPort: draft.downstreamPort
        ) else {
            throw ProjectStoreError.incompatiblePortLink(
                "Incompatible port link \(upSlot.moduleId.rawValue).\(draft.upstreamPort.rawValue) -> \(downSlot.moduleId.rawValue).\(draft.downstreamPort.rawValue)."
            )
        }

        // Cycle check: verify downstreamSlot cannot reach upstreamSlot along existing edges
        if let cyclePath = findPath(from: draft.downstreamSlotId, to: draft.upstreamSlotId, inProject: draft.projectId) {
            throw ProjectStoreError.cycleDetected(path: [draft.upstreamSlotId] + cyclePath)
        }

        let record = SlotLinkRecord(
            projectId: draft.projectId,
            upstreamSlotId: draft.upstreamSlotId,
            upstreamPort: draft.upstreamPort,
            downstreamSlotId: draft.downstreamSlotId,
            downstreamPort: draft.downstreamPort,
            createdAt: nowISO()
        )
        let key = LinkKey(downstreamSlotId: draft.downstreamSlotId, downstreamPort: draft.downstreamPort)
        linksByDownstreamKey[key] = record
        return record
    }

    public func links(projectId: String) async throws -> [SlotLinkRecord] {
        linksByDownstreamKey.values
            .filter { $0.projectId == projectId }
            .sorted { ($0.downstreamSlotId, $0.downstreamPort.rawValue) < ($1.downstreamSlotId, $1.downstreamPort.rawValue) }
    }

    public func unlink(downstreamSlotId: String, port: ProjectPort) async throws {
        linksByDownstreamKey.removeValue(forKey: LinkKey(downstreamSlotId: downstreamSlotId, downstreamPort: port))
    }

    public func slotStatuses(
        projectId: String,
        activeCatalogSHA256: String?,
        currentCoreVersion: SemanticVersion
    ) async throws -> [SlotStatus] {
        guard projects[projectId] != nil else {
            throw ProjectStoreError.projectNotFound(projectId)
        }
        let projectSlots = try await slots(projectId: projectId)
        let projectLinks = try await links(projectId: projectId)
        let normalizedActiveSHA = activeCatalogSHA256?.lowercased()

        // First pass: direct reasons per slot
        var reasonsBySlot: [String: [StalenessReason]] = [:]
        var currentRunBySlot: [String: CalculationRunRecord] = [:]

        for slot in projectSlots {
            var direct: [StalenessReason] = []
            let current = runs.values.first { $0.slotId == slot.slotId && $0.isCurrent }
            if let current {
                currentRunBySlot[slot.slotId] = current
            }

            let incomingLinks = projectLinks.filter { $0.downstreamSlotId == slot.slotId }

            guard let run = current else {
                for link in incomingLinks where runs.values.first(where: { $0.slotId == link.upstreamSlotId && $0.isCurrent }) == nil {
                    direct.append(.upstreamMissing(port: link.downstreamPort, upstreamSlotId: link.upstreamSlotId))
                }
                reasonsBySlot[slot.slotId] = direct
                continue
            }

            if run.isLegacyPayload {
                direct.append(.legacyPayload(reason: "Legacy payload requires recalculation."))
            }
            if run.provenance.coreVersion.differsInMajorOrMinor(from: currentCoreVersion) {
                direct.append(.coreVersionChanged(from: run.provenance.coreVersion, to: currentCoreVersion))
            }
            if let runCat = run.provenance.catalog,
               let activeSHA = normalizedActiveSHA,
               runCat.catalogSHA256 != activeSHA
            {
                direct.append(.catalogChanged(fromSHA256: runCat.catalogSHA256, toSHA256: activeSHA))
            }

            for link in incomingLinks {
                guard let upstreamRun = runs.values.first(where: { $0.slotId == link.upstreamSlotId && $0.isCurrent }) else {
                    direct.append(.upstreamMissing(port: link.downstreamPort, upstreamSlotId: link.upstreamSlotId))
                    continue
                }
                if let consumed = run.lineage.first(where: { $0.downstreamPort == link.downstreamPort }) {
                    if consumed.upstreamRunId != upstreamRun.runId || consumed.upstreamResultDigest != upstreamRun.resultDigest {
                        direct.append(.upstreamChanged(port: link.downstreamPort, upstreamSlotId: link.upstreamSlotId))
                    }
                } else {
                    direct.append(.linkNotConsumed(port: link.downstreamPort))
                }
            }

            reasonsBySlot[slot.slotId] = direct
        }

        // Second pass: fixed-point transitive propagation for `.upstreamStale` (draft + final)
        // and `.upstreamCatalogChanged` (final-only)
        var changed = true
        while changed {
            changed = false
            for link in projectLinks {
                let upReasons = reasonsBySlot[link.upstreamSlotId] ?? []
                var downReasons = reasonsBySlot[link.downstreamSlotId] ?? []
                if upReasons.contains(where: \.blocksDraft) {
                    let reason = StalenessReason.upstreamStale(upstreamSlotId: link.upstreamSlotId)
                    if !downReasons.contains(reason) {
                        downReasons.append(reason)
                        reasonsBySlot[link.downstreamSlotId] = downReasons
                        changed = true
                    }
                } else if upReasons.contains(where: \.blocksFinal) {
                    let reason = StalenessReason.upstreamCatalogChanged(upstreamSlotId: link.upstreamSlotId)
                    if !downReasons.contains(reason) {
                        downReasons.append(reason)
                        reasonsBySlot[link.downstreamSlotId] = downReasons
                        changed = true
                    }
                }
            }
        }

        return projectSlots.map { slot in
            SlotStatus(
                slotId: slot.slotId,
                moduleId: slot.moduleId,
                instanceLabel: slot.instanceLabel,
                currentRunId: currentRunBySlot[slot.slotId]?.runId,
                reasons: reasonsBySlot[slot.slotId] ?? []
            )
        }
    }

    // MARK: - CatalogSnapshotRepository, ReportExportRepository, UserEquipmentRepository

    public func recordSnapshotIfNeeded(_ snapshot: CatalogSnapshotRecord) async throws {
        if snapshotsBySHA[snapshot.catalogSHA256] == nil {
            snapshotsBySHA[snapshot.catalogSHA256] = snapshot
        }
    }

    public func snapshot(sha256: String) async throws -> CatalogSnapshotRecord? {
        snapshotsBySHA[sha256.lowercased()]
    }

    public func recordExport(_ export: ReportExportDraft) async throws -> ReportExportRecord {
        if let pid = export.projectId, projects[pid] == nil {
            throw ProjectStoreError.projectNotFound(pid)
        }
        let record = ReportExportRecord(
            exportId: idGenerator.nextIdentifier(),
            projectId: export.projectId,
            reportKind: export.reportKind,
            format: export.format,
            language: export.language,
            documentSHA256: export.documentSHA256,
            runIds: export.runIds,
            createdAt: nowISO()
        )
        exportsById[record.exportId] = record
        return record
    }

    public func exports(projectId: String) async throws -> [ReportExportRecord] {
        exportsById.values
            .filter { $0.projectId == projectId }
            .sorted { ($0.createdAt, $0.exportId) > ($1.createdAt, $1.exportId) }
    }

    public func saveUserEquipment(_ record: UserEquipmentRecord) async throws -> UserEquipmentRecord {
        userEquipmentById[record.recordId] = record
        return record
    }

    public func listUserEquipment(kind: UserEquipmentKind?) async throws -> [UserEquipmentRecord] {
        userEquipmentById.values
            .filter { kind == nil || $0.equipmentKind == kind }
            .sorted { ($0.createdAt, $0.recordId) < ($1.createdAt, $1.recordId) }
    }

    // MARK: - Graph Cycle Helper

    private func findPath(from startSlot: String, to targetSlot: String, inProject projectId: String) -> [String]? {
        var visited: Set<String> = []
        var queue: [(String, [String])] = [(startSlot, [startSlot])]
        let projectLinks = linksByDownstreamKey.values.filter { $0.projectId == projectId }

        while !queue.isEmpty {
            let (current, path) = queue.removeFirst()
            if current == targetSlot {
                return path
            }
            if visited.contains(current) { continue }
            visited.insert(current)

            for link in projectLinks where link.upstreamSlotId == current {
                if !visited.contains(link.downstreamSlotId) {
                    queue.append((link.downstreamSlotId, path + [link.downstreamSlotId]))
                }
            }
        }
        return nil
    }
}
