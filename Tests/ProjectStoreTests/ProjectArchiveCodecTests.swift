import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import ProjectStore
import XCTest

private final class ArchiveTestClock: ProjectClock, @unchecked Sendable {
    private var step: TimeInterval = 0
    private let lock = NSLock()
    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        step += 1
        return Date(timeIntervalSince1970: 1_766_386_800 + step)
    }
}

private final class ArchiveTestIDGen: IdentifierGenerator, @unchecked Sendable {
    private var counter = 0
    private let lock = NSLock()
    func nextIdentifier() -> String {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        return String(format: "arc-%04d", counter)
    }
}

final class ProjectArchiveCodecTests: XCTestCase {

    private func makeSamplePayload() async throws -> ProjectArchivePayload {
        let store = InMemoryProjectStore(clock: ArchiveTestClock(), idGenerator: ArchiveTestIDGen())
        let project = try await store.createProject(ProjectDraft(name: "Moscow Cold Store", siteName: "MSK-1"))
        let s02 = try await store.addSlot(projectId: project.projectId, moduleId: .m02, instanceLabel: "default")
        let s01 = try await store.addSlot(projectId: project.projectId, moduleId: .m01, instanceLabel: "default")
        let link = try await store.link(
            SlotLinkDraft(
                projectId: project.projectId,
                upstreamSlotId: s02.slotId,
                upstreamPort: .m02RequiredEquipmentCapacity,
                downstreamSlotId: s01.slotId,
                downstreamPort: .m02RequiredEquipmentCapacity
            )
        )

        let catSHA = String(repeating: "a", count: 64)
        let trace = CalculationTrace(moduleId: .m02, mode: .fast)
        let res = CalculationResult(output: "12.5 kW", status: .valid, warnings: [], blockers: [], trace: trace)
        let digest = try CanonicalJSON.digest(res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        let run = try await store.saveInSlot(
            NewCalculationRun(
                moduleId: .m02,
                mode: .fast,
                status: .valid,
                inputJSON: try CanonicalJSON.encode(["room": "MT-1"]),
                resultJSON: try CanonicalJSON.encode(res),
                resultDigest: digest,
                provenance: CalculationProvenance(
                    coreVersion: SemanticVersion(major: 1, minor: 0, patch: 0),
                    appVersion: "1.0.0",
                    appBuild: "1",
                    thermoBackend: "CoolPropTabulated",
                    catalog: try CatalogIdentity(catalogVersion: "1.0.0", catalogSHA256: catSHA)
                )
            ),
            slotId: s02.slotId,
            lineage: []
        )

        let snapshot = CatalogSnapshotRecord(
            catalogSHA256: catSHA,
            catalogVersion: "1.0.0",
            schemaVersion: 1,
            channel: .dev,
            manifestJSON: Data("{\"catalogVersion\":\"1.0.0\"}".utf8),
            firstUsedAt: "2026-12-22T08:00:00.000Z"
        )

        return ProjectArchivePayload(
            project: project,
            slots: [s02, s01],
            runs: [run],
            links: [link],
            catalogSnapshots: [snapshot],
            exportedAtISO: "2026-12-22T08:00:00.000Z",
            appVersion: "1.0.0"
        )
    }

    func testRoundTripPreservesDigestsAndSnapshots() async throws {
        let payload = try await makeSamplePayload()
        let bytes1 = try ProjectArchiveCodec.encode(payload: payload)
        let bytes2 = try ProjectArchiveCodec.encode(payload: payload)
        XCTAssertEqual(bytes1, bytes2, "Deterministic .rtproj encoding must match byte-for-byte")

        let decoded = try ProjectArchiveCodec.decode(data: bytes1)
        XCTAssertEqual(decoded.project.projectId, payload.project.projectId)
        XCTAssertEqual(decoded.slots.count, 2)
        XCTAssertEqual(decoded.links.count, 1)
        XCTAssertEqual(decoded.runs.first?.resultDigest, payload.runs.first?.resultDigest)
        XCTAssertEqual(decoded.catalogSnapshots.first?.catalogSHA256, payload.catalogSnapshots.first?.catalogSHA256)
    }

    func testRejectsTamperedArchiveFutureSchemaAndCycle() async throws {
        let payload = try await makeSamplePayload()
        let validBytes = try ProjectArchiveCodec.encode(payload: payload)
        let validStr = String(decoding: validBytes, as: UTF8.self)

        // 1. Tampered payload byte -> integrityMismatch
        let tampered = Data(validStr.replacingOccurrences(of: "Moscow Cold Store", with: "Tampered Store").utf8)
        XCTAssertThrowsError(try ProjectArchiveCodec.decode(data: tampered)) { error in
            guard case ProjectArchiveError.integrityMismatch = error else {
                return XCTFail("Expected integrityMismatch, got \(error)")
            }
        }

        // 2. Unsupported future schemaVersion -> unsupportedSchemaVersion
        let futureDoc = ProjectArchiveDocument(
            format: ProjectArchiveSchemaVersion.formatIdentifier,
            schemaVersion: 99,
            archiveSHA256: String(repeating: "0", count: 64),
            payload: payload
        )
        let futureBytes = try CanonicalJSON.encode(futureDoc)
        XCTAssertThrowsError(try ProjectArchiveCodec.decode(data: futureBytes)) { error in
            guard case ProjectArchiveError.unsupportedSchemaVersion(99) = error else {
                return XCTFail("Expected unsupportedSchemaVersion(99), got \(error)")
            }
        }

        // 3. Cyclic link graph -> invalidGraph
        let cyclicLink = SlotLinkRecord(
            projectId: payload.project.projectId,
            upstreamSlotId: payload.slots[1].slotId,
            upstreamPort: .m01Refrigerant,
            downstreamSlotId: payload.slots[0].slotId,
            downstreamPort: .m01Refrigerant,
            createdAt: "2026-12-22T08:00:00.000Z"
        )
        let cyclicPayload = ProjectArchivePayload(
            project: payload.project,
            slots: payload.slots,
            runs: payload.runs,
            links: payload.links + [cyclicLink],
            catalogSnapshots: payload.catalogSnapshots,
            exportedAtISO: payload.exportedAtISO,
            appVersion: payload.appVersion
        )
        XCTAssertThrowsError(try ProjectArchiveCodec.encode(payload: cyclicPayload)) { error in
            guard case ProjectArchiveError.invalidGraph = error else {
                return XCTFail("Expected invalidGraph, got \(error)")
            }
        }
    }
}
