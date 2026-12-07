import CalculationCore
import Foundation

// MARK: - Deterministic Clock & ID Generation

public protocol ProjectClock: Sendable {
    func now() -> Date
}

public struct SystemProjectClock: ProjectClock {
    public init() {}
    public func now() -> Date { Date() }
}

public protocol IdentifierGenerator: Sendable {
    func nextIdentifier() -> String
}

public struct UUIDIdentifierGenerator: IdentifierGenerator {
    public init() {}
    public func nextIdentifier() -> String {
        UUID().uuidString.lowercased()
    }
}

// MARK: - Repository Protocols (Sendable, async)

public protocol ProjectRepository: Sendable {
    func createProject(_ draft: ProjectDraft) async throws -> ProjectRecord
    func project(id: String) async throws -> ProjectRecord?
    func listProjects(includeArchived: Bool) async throws -> [ProjectSummary]
    func updateMetadata(id: String, expectedRevision: Int, patch: ProjectMetadataPatch) async throws -> ProjectRecord
    func setArchived(id: String, archived: Bool) async throws -> ProjectRecord
    func deleteProject(id: String) async throws
}

public protocol CalculationRunRepository: Sendable {
    func saveStandalone(_ run: NewCalculationRun) async throws -> CalculationRunRecord
    func saveInSlot(_ run: NewCalculationRun, slotId: String, lineage: [LineageEntry]) async throws -> CalculationRunRecord
    func run(id: String) async throws -> CalculationRunRecord?
    func currentRun(slotId: String) async throws -> CalculationRunRecord?
    func history(slotId: String) async throws -> [CalculationRunRecord]
    func standaloneRuns(module: ModuleID?, limit: Int) async throws -> [CalculationRunSummary]
}

public protocol ProjectGraphRepository: Sendable {
    func addSlot(projectId: String, moduleId: ModuleID, instanceLabel: String) async throws -> SlotRecord
    func slots(projectId: String) async throws -> [SlotRecord]
    func link(_ link: SlotLinkDraft) async throws -> SlotLinkRecord
    func links(projectId: String) async throws -> [SlotLinkRecord]
    func unlink(downstreamSlotId: String, port: ProjectPort) async throws
    func slotStatuses(
        projectId: String,
        activeCatalogSHA256: String?,
        currentCoreVersion: SemanticVersion
    ) async throws -> [SlotStatus]
}

public protocol CatalogSnapshotRepository: Sendable {
    func recordSnapshotIfNeeded(_ snapshot: CatalogSnapshotRecord) async throws
    func snapshot(sha256: String) async throws -> CatalogSnapshotRecord?
}

public protocol ReportExportRepository: Sendable {
    func recordExport(_ export: ReportExportDraft) async throws -> ReportExportRecord
    func exports(projectId: String) async throws -> [ReportExportRecord]
}

public protocol UserEquipmentRepository: Sendable {
    func saveUserEquipment(_ record: UserEquipmentRecord) async throws -> UserEquipmentRecord
    func listUserEquipment(kind: UserEquipmentKind?) async throws -> [UserEquipmentRecord]
}
