#if canImport(GRDB)
import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import GRDB
import ProjectStore

/// Concrete iOS/macOS `GRDB.swift` actor implementing all `ProjectStore` repository protocols
/// against `ProjectStoreSchema.v1InitialDDL` with `PRAGMA foreign_keys = ON`.
public actor GRDBProjectStore:
    ProjectRepository,
    CalculationRunRepository,
    ProjectGraphRepository,
    CatalogSnapshotRepository,
    ReportExportRepository,
    UserEquipmentRepository
{
    private let dbQueue: DatabaseQueue
    private let clock: ProjectClock
    private let idGenerator: IdentifierGenerator

    public init(
        databaseURL: URL,
        clock: ProjectClock = SystemProjectClock(),
        idGenerator: IdentifierGenerator = UUIDIdentifierGenerator()
    ) throws {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA foreign_keys = ON;")
        }
        let queue = try DatabaseQueue(path: databaseURL.path, configuration: config)
        try queue.write { db in
            try db.execute(sql: ProjectStoreSchema.v1InitialDDL)
        }
        self.dbQueue = queue
        self.clock = clock
        self.idGenerator = idGenerator
    }

    private func timestampNow() -> String {
        CanonicalTimestamp.format(clock.now())
    }

    // MARK: - ProjectRepository

    public func createProject(_ draft: ProjectDraft) async throws -> ProjectRecord {
        let now = timestampNow()
        let record = ProjectRecord(
            projectId: idGenerator.nextIdentifier(),
            name: draft.name,
            siteName: draft.siteName,
            customerName: draft.customerName,
            notes: draft.notes,
            normativeProfile: "RU",
            createdAt: now,
            updatedAt: now,
            isArchived: false,
            revision: 1
        )
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO projects (
                    project_id, name, site_name, customer_name, notes,
                    normative_profile, created_at, updated_at, is_archived, revision
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    record.projectId, record.name, record.siteName, record.customerName, record.notes,
                    record.normativeProfile, record.createdAt, record.updatedAt, record.isArchived ? 1 : 0, record.revision
                ]
            )
        }
        return record
    }

    public func project(id: String) async throws -> ProjectRecord? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM projects WHERE project_id = ?", arguments: [id]) else {
                return nil
            }
            return Self.mapProject(row)
        }
    }

    public func listProjects(includeArchived: Bool) async throws -> [ProjectSummary] {
        try await dbQueue.read { db in
            let sql = includeArchived
                ? "SELECT p.*, (SELECT COUNT(*) FROM project_slots s WHERE s.project_id = p.project_id) AS slot_count FROM projects p ORDER BY p.updated_at DESC"
                : "SELECT p.*, (SELECT COUNT(*) FROM project_slots s WHERE s.project_id = p.project_id) AS slot_count FROM projects p WHERE p.is_archived = 0 ORDER BY p.updated_at DESC"
            return try Row.fetchAll(db, sql: sql).map { row in
                ProjectSummary(
                    projectId: row["project_id"],
                    name: row["name"],
                    updatedAt: row["updated_at"],
                    isArchived: (row["is_archived"] as Int) != 0,
                    slotCount: row["slot_count"]
                )
            }
        }
    }

    public func updateMetadata(id: String, expectedRevision: Int, patch: ProjectMetadataPatch) async throws -> ProjectRecord {
        let now = timestampNow()
        return try await dbQueue.write { db in
            guard let existing = try Row.fetchOne(db, sql: "SELECT * FROM projects WHERE project_id = ?", arguments: [id]) else {
                throw ProjectStoreError.projectNotFound(id)
            }
            let actualRev: Int = existing["revision"]
            guard actualRev == expectedRevision else {
                throw ProjectStoreError.revisionConflict(projectId: id, expected: expectedRevision, actual: actualRev)
            }
            let updated = ProjectRecord(
                projectId: id,
                name: patch.name ?? existing["name"],
                siteName: patch.siteName ?? existing["site_name"],
                customerName: patch.customerName ?? existing["customer_name"],
                notes: patch.notes ?? existing["notes"],
                normativeProfile: existing["normative_profile"],
                createdAt: existing["created_at"],
                updatedAt: now,
                isArchived: (existing["is_archived"] as Int) != 0,
                revision: actualRev + 1
            )
            try db.execute(
                sql: """
                UPDATE projects
                SET name = ?, site_name = ?, customer_name = ?, notes = ?, updated_at = ?, revision = ?
                WHERE project_id = ? AND revision = ?
                """,
                arguments: [
                    updated.name, updated.siteName, updated.customerName, updated.notes,
                    updated.updatedAt, updated.revision, id, expectedRevision
                ]
            )
            return updated
        }
    }

    public func setArchived(id: String, archived: Bool) async throws -> ProjectRecord {
        let now = timestampNow()
        return try await dbQueue.write { db in
            guard let existing = try Row.fetchOne(db, sql: "SELECT * FROM projects WHERE project_id = ?", arguments: [id]) else {
                throw ProjectStoreError.projectNotFound(id)
            }
            let newRev = (existing["revision"] as Int) + 1
            try db.execute(
                sql: "UPDATE projects SET is_archived = ?, updated_at = ?, revision = ? WHERE project_id = ?",
                arguments: [archived ? 1 : 0, now, newRev, id]
            )
            let row = try Row.fetchOne(db, sql: "SELECT * FROM projects WHERE project_id = ?", arguments: [id])!
            return Self.mapProject(row)
        }
    }

    public func deleteProject(id: String) async throws {
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM projects WHERE project_id = ?", arguments: [id])
        }
    }

    // MARK: - CalculationRunRepository

    public func saveStandalone(_ run: NewCalculationRun) async throws -> CalculationRunRecord {
        try await insertRun(run, slotId: nil, lineage: [])
    }

    public func saveInSlot(_ run: NewCalculationRun, slotId: String, lineage: [LineageEntry]) async throws -> CalculationRunRecord {
        try await insertRun(run, slotId: slotId, lineage: lineage)
    }

    private func insertRun(_ run: NewCalculationRun, slotId: String?, lineage: [LineageEntry]) async throws -> CalculationRunRecord {
        let runId = idGenerator.nextIdentifier()
        let now = timestampNow()
        let inputSHA = PureSHA256.hex(of: run.inputJSON)
        let record = CalculationRunRecord(
            runId: runId,
            slotId: slotId,
            moduleId: run.moduleId,
            mode: run.mode,
            status: run.status,
            inputPayloadVersion: 1,
            outputPayloadVersion: 1,
            inputJSON: run.inputJSON,
            inputSHA256: inputSHA,
            resultJSON: run.resultJSON,
            resultDigest: run.resultDigest,
            resultDigestPolicy: ResultDigestPolicy.v1Identifier,
            provenance: run.provenance,
            createdAt: now,
            supersededByRunId: nil,
            isLegacyPayload: run.isLegacyPayload
        )
        try await dbQueue.write { db in
            if let sid = slotId {
                try db.execute(
                    sql: "UPDATE calculation_runs SET superseded_by_run_id = ? WHERE slot_id = ? AND superseded_by_run_id IS NULL",
                    arguments: [runId, sid]
                )
            }
            try db.execute(
                sql: """
                INSERT INTO calculation_runs (
                    run_id, slot_id, module_id, mode, status,
                    input_payload_version, output_payload_version,
                    input_json, input_sha256, result_json, result_digest, result_digest_policy,
                    core_version, app_version, app_build, thermo_backend,
                    catalog_version, catalog_sha256, created_at, superseded_by_run_id, is_legacy_payload
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    record.runId, record.slotId, record.moduleId.rawValue, record.mode.rawValue, record.status.rawValue,
                    record.inputPayloadVersion, record.outputPayloadVersion,
                    record.inputJSON, record.inputSHA256, record.resultJSON, record.resultDigest, record.resultDigestPolicy,
                    record.provenance.coreVersion.stringValue, record.provenance.appVersion, record.provenance.appBuild,
                    record.provenance.thermoBackend, record.provenance.catalog?.catalogVersion, record.provenance.catalog?.catalogSHA256,
                    record.createdAt, record.supersededByRunId, record.isLegacyPayload ? 1 : 0
                ]
            )
            for entry in lineage {
                try db.execute(
                    sql: """
                    INSERT INTO run_lineage (downstream_run_id, downstream_port, upstream_run_id, upstream_result_digest)
                    VALUES (?, ?, ?, ?)
                    """,
                    arguments: [runId, entry.downstreamPort.rawValue, entry.upstreamRunId, entry.upstreamResultDigest]
                )
            }
        }
        return record
    }

    public func run(id: String) async throws -> CalculationRunRecord? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM calculation_runs WHERE run_id = ?", arguments: [id]) else {
                return nil
            }
            return try Self.mapRun(row)
        }
    }

    public func currentRun(slotId: String) async throws -> CalculationRunRecord? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: "SELECT * FROM calculation_runs WHERE slot_id = ? AND superseded_by_run_id IS NULL ORDER BY created_at DESC LIMIT 1",
                arguments: [slotId]
            ) else {
                return nil
            }
            return try Self.mapRun(row)
        }
    }

    public func history(slotId: String) async throws -> [CalculationRunRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(
                db,
                sql: "SELECT * FROM calculation_runs WHERE slot_id = ? ORDER BY created_at DESC",
                arguments: [slotId]
            ).map { try Self.mapRun($0) }
        }
    }

    public func standaloneRuns(module: ModuleID?, limit: Int) async throws -> [CalculationRunSummary] {
        try await dbQueue.read { db in
            let rows: [Row]
            if let mod = module {
                rows = try Row.fetchAll(
                    db,
                    sql: "SELECT * FROM calculation_runs WHERE slot_id IS NULL AND module_id = ? ORDER BY created_at DESC LIMIT ?",
                    arguments: [mod.rawValue, limit]
                )
            } else {
                rows = try Row.fetchAll(
                    db,
                    sql: "SELECT * FROM calculation_runs WHERE slot_id IS NULL ORDER BY created_at DESC LIMIT ?",
                    arguments: [limit]
                )
            }
            return rows.compactMap { row in
                guard let m = ModuleID(rawValue: row["module_id"]),
                      let mode = CalculationMode(rawValue: row["mode"]),
                      let status = CalculationStatus(rawValue: row["status"]) else { return nil }
                return CalculationRunSummary(
                    runId: row["run_id"],
                    moduleId: m,
                    mode: mode,
                    status: status,
                    resultDigest: row["result_digest"],
                    createdAt: row["created_at"]
                )
            }
        }
    }

    // MARK: - ProjectGraphRepository

    public func addSlot(projectId: String, moduleId: ModuleID, instanceLabel: String) async throws -> SlotRecord {
        let now = timestampNow()
        let record = SlotRecord(
            slotId: idGenerator.nextIdentifier(),
            projectId: projectId,
            moduleId: moduleId,
            instanceLabel: instanceLabel,
            createdAt: now
        )
        try await dbQueue.write { db in
            try db.execute(
                sql: "INSERT INTO project_slots (slot_id, project_id, module_id, instance_label, created_at) VALUES (?, ?, ?, ?, ?)",
                arguments: [record.slotId, record.projectId, record.moduleId.rawValue, record.instanceLabel, record.createdAt]
            )
        }
        return record
    }

    public func slots(projectId: String) async throws -> [SlotRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(
                db,
                sql: "SELECT * FROM project_slots WHERE project_id = ? ORDER BY created_at ASC",
                arguments: [projectId]
            ).compactMap { row in
                guard let mod = ModuleID(rawValue: row["module_id"]) else { return nil }
                return SlotRecord(
                    slotId: row["slot_id"],
                    projectId: row["project_id"],
                    moduleId: mod,
                    instanceLabel: row["instance_label"],
                    createdAt: row["created_at"]
                )
            }
        }
    }

    public func link(_ link: SlotLinkDraft) async throws -> SlotLinkRecord {
        let now = timestampNow()
        let record = SlotLinkRecord(
            projectId: link.projectId,
            upstreamSlotId: link.upstreamSlotId,
            upstreamPort: link.upstreamPort,
            downstreamSlotId: link.downstreamSlotId,
            downstreamPort: link.downstreamPort,
            createdAt: now
        )
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO slot_links (project_id, upstream_slot_id, upstream_port, downstream_slot_id, downstream_port, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    record.projectId, record.upstreamSlotId, record.upstreamPort.rawValue,
                    record.downstreamSlotId, record.downstreamPort.rawValue, record.createdAt
                ]
            )
        }
        return record
    }

    public func links(projectId: String) async throws -> [SlotLinkRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(
                db,
                sql: "SELECT * FROM slot_links WHERE project_id = ?",
                arguments: [projectId]
            ).compactMap { row in
                guard let up = ProjectPort(rawValue: row["upstream_port"]),
                      let dn = ProjectPort(rawValue: row["downstream_port"]) else { return nil }
                return SlotLinkRecord(
                    projectId: row["project_id"],
                    upstreamSlotId: row["upstream_slot_id"],
                    upstreamPort: up,
                    downstreamSlotId: row["downstream_slot_id"],
                    downstreamPort: dn,
                    createdAt: row["created_at"]
                )
            }
        }
    }

    public func unlink(downstreamSlotId: String, port: ProjectPort) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM slot_links WHERE downstream_slot_id = ? AND downstream_port = ?",
                arguments: [downstreamSlotId, port.rawValue]
            )
        }
    }

    public func slotStatuses(
        projectId: String,
        activeCatalogSHA256: String?,
        currentCoreVersion: SemanticVersion
    ) async throws -> [SlotStatus] {
        let projectSlots = try await slots(projectId: projectId)
        var statuses: [SlotStatus] = []
        for slot in projectSlots {
            let run = try await currentRun(slotId: slot.slotId)
            var reasons: [StaleReason] = []
            if let r = run {
                if let activeSHA = activeCatalogSHA256,
                   let runSHA = r.provenance.catalog?.catalogSHA256,
                   runSHA.lowercased() != activeSHA.lowercased()
                {
                    reasons.append(.catalogChanged(recordedSHA: runSHA, activeSHA: activeSHA))
                }
                if r.provenance.coreVersion.differsInMajorOrMinor(from: currentCoreVersion) {
                    reasons.append(.coreVersionChanged(recorded: r.provenance.coreVersion, current: currentCoreVersion))
                }
            }
            statuses.append(SlotStatus(slotId: slot.slotId, currentRunId: run?.runId, staleReasons: reasons))
        }
        return statuses
    }

    // MARK: - CatalogSnapshotRepository

    public func recordSnapshotIfNeeded(_ snapshot: CatalogSnapshotRecord) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT OR IGNORE INTO catalog_snapshots (
                    catalog_sha256, catalog_version, schema_version, channel, manifest_json, first_used_at
                ) VALUES (?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    snapshot.catalogSHA256.lowercased(), snapshot.catalogVersion, snapshot.schemaVersion,
                    snapshot.channel.rawValue, snapshot.manifestJSON, snapshot.firstUsedAt
                ]
            )
        }
    }

    public func snapshot(sha256: String) async throws -> CatalogSnapshotRecord? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: "SELECT * FROM catalog_snapshots WHERE catalog_sha256 = ?",
                arguments: [sha256.lowercased()]
            ),
            let ch = CatalogChannel(rawValue: row["channel"]) else { return nil }
            return CatalogSnapshotRecord(
                catalogSHA256: row["catalog_sha256"],
                catalogVersion: row["catalog_version"],
                schemaVersion: row["schema_version"],
                channel: ch,
                manifestJSON: row["manifest_json"],
                firstUsedAt: row["first_used_at"]
            )
        }
    }

    // MARK: - ReportExportRepository

    public func recordExport(_ export: ReportExportDraft) async throws -> ReportExportRecord {
        let now = timestampNow()
        let record = ReportExportRecord(
            exportId: idGenerator.nextIdentifier(),
            projectId: export.projectId,
            reportKind: export.reportKind,
            format: export.format,
            language: export.language,
            documentSHA256: export.documentSHA256,
            runIds: export.runIds,
            exportedAt: now
        )
        let runIdsJSON = try CanonicalJSON.encode(record.runIds)
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO report_exports (
                    export_id, project_id, report_kind, format, language, document_sha256, run_ids_json, exported_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    record.exportId, record.projectId, record.reportKind.rawValue, record.format.rawValue,
                    record.language, record.documentSHA256, runIdsJSON, record.exportedAt
                ]
            )
        }
        return record
    }

    public func exports(projectId: String) async throws -> [ReportExportRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(
                db,
                sql: "SELECT * FROM report_exports WHERE project_id = ? ORDER BY exported_at DESC",
                arguments: [projectId]
            ).compactMap { row in
                guard let kind = ReportExportKind(rawValue: row["report_kind"]),
                      let fmt = ReportExportFormat(rawValue: row["format"]) else { return nil }
                let ids = (try? JSONDecoder().decode([String].self, from: row["run_ids_json"] as Data)) ?? []
                return ReportExportRecord(
                    exportId: row["export_id"],
                    projectId: row["project_id"],
                    reportKind: kind,
                    format: fmt,
                    language: row["language"],
                    documentSHA256: row["document_sha256"],
                    runIds: ids,
                    exportedAt: row["exported_at"]
                )
            }
        }
    }

    // MARK: - UserEquipmentRepository

    public func saveUserEquipment(_ record: UserEquipmentRecord) async throws -> UserEquipmentRecord {
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT OR REPLACE INTO user_equipment (equipment_id, kind, manufacturer, model, payload_json, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    record.equipmentId, record.kind.rawValue, record.manufacturer,
                    record.model, record.payloadJSON, record.createdAt
                ]
            )
        }
        return record
    }

    public func listUserEquipment(kind: UserEquipmentKind?) async throws -> [UserEquipmentRecord] {
        try await dbQueue.read { db in
            let rows: [Row]
            if let k = kind {
                rows = try Row.fetchAll(db, sql: "SELECT * FROM user_equipment WHERE kind = ? ORDER BY created_at DESC", arguments: [k.rawValue])
            } else {
                rows = try Row.fetchAll(db, sql: "SELECT * FROM user_equipment ORDER BY created_at DESC")
            }
            return rows.compactMap { row in
                guard let k = UserEquipmentKind(rawValue: row["kind"]) else { return nil }
                return UserEquipmentRecord(
                    equipmentId: row["equipment_id"],
                    kind: k,
                    manufacturer: row["manufacturer"],
                    model: row["model"],
                    payloadJSON: row["payload_json"],
                    createdAt: row["created_at"]
                )
            }
        }
    }

    // MARK: - Row Mappers

    private static func mapProject(_ row: Row) -> ProjectRecord {
        ProjectRecord(
            projectId: row["project_id"],
            name: row["name"],
            siteName: row["site_name"],
            customerName: row["customer_name"],
            notes: row["notes"],
            normativeProfile: row["normative_profile"],
            createdAt: row["created_at"],
            updatedAt: row["updated_at"],
            isArchived: (row["is_archived"] as Int) != 0,
            revision: row["revision"]
        )
    }

    private static func mapRun(_ row: Row) throws -> CalculationRunRecord {
        guard let mod = ModuleID(rawValue: row["module_id"]),
              let mode = CalculationMode(rawValue: row["mode"]),
              let status = CalculationStatus(rawValue: row["status"]) else {
            throw ProjectStoreError.invalidInput("Corrupt module/mode/status in calculation_runs.")
        }
        let verParts = (row["core_version"] as String).split(separator: ".").compactMap { Int($0) }
        let coreVer = SemanticVersion(
            major: verParts.count > 0 ? verParts[0] : 1,
            minor: verParts.count > 1 ? verParts[1] : 0,
            patch: verParts.count > 2 ? verParts[2] : 0
        )
        var cat: CatalogIdentity?
        if let cv = row["catalog_version"] as String?, let csha = row["catalog_sha256"] as String? {
            cat = try CatalogIdentity(catalogVersion: cv, catalogSHA256: csha)
        }
        return CalculationRunRecord(
            runId: row["run_id"],
            slotId: row["slot_id"],
            moduleId: mod,
            mode: mode,
            status: status,
            inputPayloadVersion: row["input_payload_version"],
            outputPayloadVersion: row["output_payload_version"],
            inputJSON: row["input_json"],
            inputSHA256: row["input_sha256"],
            resultJSON: row["result_json"],
            resultDigest: row["result_digest"],
            resultDigestPolicy: row["result_digest_policy"],
            provenance: CalculationProvenance(
                coreVersion: coreVer,
                appVersion: row["app_version"],
                appBuild: row["app_build"],
                thermoBackend: row["thermo_backend"],
                catalog: cat
            ),
            createdAt: row["created_at"],
            supersededByRunId: row["superseded_by_run_id"],
            isLegacyPayload: (row["is_legacy_payload"] as Int) != 0
        )
    }
}
#endif
