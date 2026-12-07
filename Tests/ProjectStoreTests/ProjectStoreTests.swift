import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import ProjectStore
import XCTest

private final class DeterministicClock: ProjectClock, @unchecked Sendable {
    private var step: TimeInterval = 0
    private let lock = NSLock()

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        step += 1
        return Date(timeIntervalSince1970: 1_700_000_000 + step)
    }
}

private final class SequentialIDGenerator: IdentifierGenerator, @unchecked Sendable {
    private var counter = 0
    private let lock = NSLock()

    func nextIdentifier() -> String {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        return String(format: "id-%04d", counter)
    }
}

final class ProjectStoreTests: XCTestCase {
    private let coreV1 = SemanticVersion(major: 1, minor: 0, patch: 0)
    private let coreV1_1 = SemanticVersion(major: 1, minor: 1, patch: 0)
    private let catA = try! CatalogIdentity(
        catalogVersion: "2026.12.07.1",
        catalogSHA256: String(repeating: "a", count: 64)
    )
    private let catB = try! CatalogIdentity(
        catalogVersion: "2026.12.08.1",
        catalogSHA256: String(repeating: "b", count: 64)
    )

    private func makeRun(
        moduleId: ModuleID,
        payloadTag: String,
        coreVersion: SemanticVersion? = nil,
        catalog: CatalogIdentity? = nil,
        isLegacy: Bool = false
    ) throws -> NewCalculationRun {
        let trace = CalculationTrace(moduleId: moduleId, mode: .fast)
        let res = CalculationResult(output: payloadTag, status: .valid, warnings: [], blockers: [], trace: trace)
        let inputBytes = try CanonicalJSON.encode(["tag": payloadTag])
        let resultBytes = try CanonicalJSON.encode(res)
        let digest = try CanonicalJSON.digest(res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        return NewCalculationRun(
            moduleId: moduleId,
            mode: .fast,
            status: .valid,
            inputJSON: inputBytes,
            resultJSON: resultBytes,
            resultDigest: digest,
            provenance: CalculationProvenance(
                coreVersion: coreVersion ?? coreV1,
                appVersion: "1.0.0",
                appBuild: "1",
                thermoBackend: "CoolProp",
                catalog: catalog
            ),
            isLegacyPayload: isLegacy
        )
    }

    func testSchemaDDLContainsCascadeAndNullDeleteRules() {
        let ddl = ProjectStoreSchema.v1InitialDDL
        XCTAssertTrue(ddl.contains("superseded_by_run_id    TEXT REFERENCES calculation_runs(run_id) ON DELETE SET NULL"))
        XCTAssertTrue(ddl.contains("upstream_run_id         TEXT NOT NULL REFERENCES calculation_runs(run_id) ON DELETE CASCADE"))
        XCTAssertTrue(ddl.contains("UNIQUE (project_id, slot_id)"))
        XCTAssertTrue(ddl.contains("FOREIGN KEY (project_id, upstream_slot_id)"))
        XCTAssertTrue(ddl.contains("'M15'"))
    }

    func testProjectCRUDRevisionConflictAndCascadeDelete() async throws {
        let store = InMemoryProjectStore(clock: DeterministicClock(), idGenerator: SequentialIDGenerator())
        let project = try await store.createProject(ProjectDraft(name: "Cold Storage #1", siteName: "Moscow"))
        XCTAssertEqual(project.revision, 1)

        let updated = try await store.updateMetadata(
            id: project.projectId,
            expectedRevision: 1,
            patch: ProjectMetadataPatch(notes: "GOST profile")
        )
        XCTAssertEqual(updated.revision, 2)

        do {
            _ = try await store.updateMetadata(id: project.projectId, expectedRevision: 1, patch: ProjectMetadataPatch(name: "Stale"))
            XCTFail("Expected revision conflict")
        } catch let err as ProjectStoreError {
            XCTAssertEqual(err, .revisionConflict(projectId: project.projectId, expected: 1, actual: 2))
        }

        // Save standalone run + slot run + export
        let standalone = try await store.saveStandalone(try makeRun(moduleId: .m01, payloadTag: "standalone"))
        let slotM02 = try await store.addSlot(projectId: project.projectId, moduleId: .m02, instanceLabel: "default")
        let slotRun = try await store.saveInSlot(try makeRun(moduleId: .m02, payloadTag: "m02-run"), slotId: slotM02.slotId, lineage: [])
        _ = try await store.recordExport(
            ReportExportDraft(
                projectId: project.projectId,
                reportKind: .draft,
                format: .json,
                language: "ru",
                documentSHA256: String(repeating: "c", count: 64),
                runIds: [slotRun.runId]
            )
        )

        try await store.deleteProject(id: project.projectId)
        let deletedProject = try await store.project(id: project.projectId)
        XCTAssertNil(deletedProject)
        let remainingStandalone = try await store.run(id: standalone.runId)
        XCTAssertNotNil(remainingStandalone)
        let deletedSlotRun = try await store.run(id: slotRun.runId)
        XCTAssertNil(deletedSlotRun)
    }

    func testPortCompatibilityCycleDetectionAndTransitiveStaleness() async throws {
        let store = InMemoryProjectStore(clock: DeterministicClock(), idGenerator: SequentialIDGenerator())
        let p1 = try await store.createProject(ProjectDraft(name: "Plant A"))
        let p2 = try await store.createProject(ProjectDraft(name: "Plant B"))

        let s02 = try await store.addSlot(projectId: p1.projectId, moduleId: .m02, instanceLabel: "default")
        let s01 = try await store.addSlot(projectId: p1.projectId, moduleId: .m01, instanceLabel: "default")
        let s05 = try await store.addSlot(projectId: p1.projectId, moduleId: .m05, instanceLabel: "default")
        let s01Other = try await store.addSlot(projectId: p2.projectId, moduleId: .m01, instanceLabel: "default")

        // Cross-project link rejected
        do {
            _ = try await store.link(
                SlotLinkDraft(
                    projectId: p1.projectId,
                    upstreamSlotId: s02.slotId,
                    upstreamPort: .m02RequiredEquipmentCapacity,
                    downstreamSlotId: s01Other.slotId,
                    downstreamPort: .m02RequiredEquipmentCapacity
                )
            )
            XCTFail("Expected crossProjectLink error")
        } catch let err as ProjectStoreError {
            guard case .crossProjectLink = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }

        // Incompatible port rejected (M02 cannot connect to M05 via m02.requiredEquipmentCapacity)
        do {
            _ = try await store.link(
                SlotLinkDraft(
                    projectId: p1.projectId,
                    upstreamSlotId: s02.slotId,
                    upstreamPort: .m02RequiredEquipmentCapacity,
                    downstreamSlotId: s05.slotId,
                    downstreamPort: .m02RequiredEquipmentCapacity
                )
            )
            XCTFail("Expected incompatiblePortLink error")
        } catch let err as ProjectStoreError {
            guard case .incompatiblePortLink = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }

        // Valid chain: M02 -> M01 -> M05
        _ = try await store.link(
            SlotLinkDraft(
                projectId: p1.projectId,
                upstreamSlotId: s02.slotId,
                upstreamPort: .m02RequiredEquipmentCapacity,
                downstreamSlotId: s01.slotId,
                downstreamPort: .m02RequiredEquipmentCapacity
            )
        )
        _ = try await store.link(
            SlotLinkDraft(
                projectId: p1.projectId,
                upstreamSlotId: s01.slotId,
                upstreamPort: .m01MassFlow,
                downstreamSlotId: s05.slotId,
                downstreamPort: .m01MassFlow
            )
        )

        let r02v1 = try await store.saveInSlot(try makeRun(moduleId: .m02, payloadTag: "10kW"), slotId: s02.slotId, lineage: [])
        let portBytes = try CanonicalJSON.encode(["q_kw": 10.0])
        let r01 = try await store.saveInSlot(
            try makeRun(moduleId: .m01, payloadTag: "cycle-v1", catalog: catA),
            slotId: s01.slotId,
            lineage: [
                LineageEntry(
                    downstreamPort: .m02RequiredEquipmentCapacity,
                    upstreamRunId: r02v1.runId,
                    upstreamPort: .m02RequiredEquipmentCapacity,
                    upstreamResultDigest: r02v1.resultDigest,
                    portValueJSON: portBytes
                )
            ]
        )
        _ = try await store.saveInSlot(
            try makeRun(moduleId: .m05, payloadTag: "pipes-v1"),
            slotId: s05.slotId,
            lineage: [
                LineageEntry(
                    downstreamPort: .m01MassFlow,
                    upstreamRunId: r01.runId,
                    upstreamPort: .m01MassFlow,
                    upstreamResultDigest: r01.resultDigest,
                    portValueJSON: portBytes
                )
            ]
        )

        // With catA active, all slots clean
        let cleanStatuses = try await store.slotStatuses(
            projectId: p1.projectId,
            activeCatalogSHA256: catA.catalogSHA256,
            currentCoreVersion: coreV1
        )
        XCTAssertTrue(cleanStatuses.allSatisfy { !$0.isStaleForDraft && !$0.isStaleForFinal })

        // With catB active, M01 warns/blocks final ONLY (`isStaleForDraft == false, isStaleForFinal == true`)
        // and transitive downstream M05 also gets `isStaleForFinal == true` via `.upstreamCatalogChanged`!
        let catBStatuses = try await store.slotStatuses(
            projectId: p1.projectId,
            activeCatalogSHA256: catB.catalogSHA256,
            currentCoreVersion: coreV1
        )
        let s01CatStatus = try XCTUnwrap(catBStatuses.first(where: { $0.slotId == s01.slotId }))
        let s05CatStatus = try XCTUnwrap(catBStatuses.first(where: { $0.slotId == s05.slotId }))
        XCTAssertFalse(s01CatStatus.isStaleForDraft)
        XCTAssertTrue(s01CatStatus.isStaleForFinal)
        XCTAssertFalse(s05CatStatus.isStaleForDraft)
        XCTAssertTrue(s05CatStatus.isStaleForFinal)
        XCTAssertTrue(s05CatStatus.reasons.contains(.upstreamCatalogChanged(upstreamSlotId: s01.slotId)))

        // Update M02 -> triggers `upstreamChanged` on M01 AND transitive `upstreamStale` on M05!
        let r02v2 = try await store.saveInSlot(try makeRun(moduleId: .m02, payloadTag: "15kW"), slotId: s02.slotId, lineage: [])
        let history02 = try await store.history(slotId: s02.slotId)
        XCTAssertEqual(history02.count, 2)
        XCTAssertEqual(history02.last?.supersededByRunId, r02v2.runId)

        let staleStatuses = try await store.slotStatuses(
            projectId: p1.projectId,
            activeCatalogSHA256: catA.catalogSHA256,
            currentCoreVersion: coreV1
        )
        let s01Stale = try XCTUnwrap(staleStatuses.first(where: { $0.slotId == s01.slotId }))
        let s05Stale = try XCTUnwrap(staleStatuses.first(where: { $0.slotId == s05.slotId }))
        XCTAssertTrue(s01Stale.isStaleForDraft)
        XCTAssertTrue(s01Stale.reasons.contains(.upstreamChanged(port: .m02RequiredEquipmentCapacity, upstreamSlotId: s02.slotId)))
        XCTAssertTrue(s05Stale.isStaleForDraft)
        XCTAssertTrue(s05Stale.reasons.contains(.upstreamStale(upstreamSlotId: s01.slotId)))

        // Minor core version bump marks all slots stale
        let coreChangedStatuses = try await store.slotStatuses(
            projectId: p1.projectId,
            activeCatalogSHA256: catA.catalogSHA256,
            currentCoreVersion: coreV1_1
        )
        XCTAssertTrue(coreChangedStatuses.allSatisfy(\.isStaleForDraft))

        // User equipment validation requires non-empty userSourceNote
        XCTAssertThrowsError(
            try UserEquipmentRecord(
                recordId: "u1",
                equipmentKind: .valve,
                payloadJSON: Data("{}".utf8),
                userSourceNote: "   ",
                createdAt: "2026-12-07T00:00:00.000Z"
            )
        )

        // Tampered resultDigest rejected on saveStandalone & saveInSlot
        let validRun = try makeRun(moduleId: .m01, payloadTag: "valid-digest")
        let tamperedRun = NewCalculationRun(
            moduleId: validRun.moduleId,
            mode: validRun.mode,
            status: validRun.status,
            inputJSON: validRun.inputJSON,
            resultJSON: validRun.resultJSON,
            resultDigest: String(repeating: "f", count: 64),
            provenance: validRun.provenance
        )
        do {
            _ = try await store.saveStandalone(tamperedRun)
            XCTFail("Expected invalidInput for tampered resultDigest")
        } catch let err as ProjectStoreError {
            guard case .invalidInput = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }

        // Cycle detection across slots: M01 -> M04 -> M01 (or M05 -> M08 -> M02? Use valid cycle M01 <-> M03? No, M03 -> M09 -> M10 -> ...;
        // self-loop or 2-step cycle if compatible, e.g. M10 cannot feed M01, self-link on s01 triggers `.cycleDetected`!)
        do {
            _ = try await store.link(
                SlotLinkDraft(
                    projectId: p1.projectId,
                    upstreamSlotId: s01.slotId,
                    upstreamPort: .m01Refrigerant,
                    downstreamSlotId: s01.slotId,
                    downstreamPort: .m01Refrigerant
                )
            )
            XCTFail("Expected cycleDetected")
        } catch let err as ProjectStoreError {
            guard case .cycleDetected = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }
    }
}
