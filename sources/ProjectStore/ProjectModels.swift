import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation

// MARK: - Versioning & Provenance

public struct SemanticVersion: Sendable, Hashable, Codable, Comparable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public var stringValue: String {
        "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    /// True if major or minor differs (patch-only bumps preserve minor/major compatibility unless flagged).
    public func differsInMajorOrMinor(from other: SemanticVersion) -> Bool {
        major != other.major || minor != other.minor
    }
}

public struct CatalogIdentity: Sendable, Hashable, Codable {
    public let catalogVersion: String
    public let catalogSHA256: String

    public init(catalogVersion: String, catalogSHA256: String) throws {
        guard !catalogVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProjectStoreError.invalidInput("catalogVersion must be non-empty.")
        }
        guard catalogSHA256.count == 64, catalogSHA256.allSatisfy(\.isHexDigit) else {
            throw ProjectStoreError.invalidInput("catalogSHA256 must be 64 hex characters.")
        }
        self.catalogVersion = catalogVersion
        self.catalogSHA256 = catalogSHA256.lowercased()
    }
}

public struct CalculationProvenance: Sendable, Hashable, Codable {
    public let coreVersion: SemanticVersion
    public let appVersion: String
    public let appBuild: String
    public let thermoBackend: String
    public let catalog: CatalogIdentity?

    public init(
        coreVersion: SemanticVersion,
        appVersion: String,
        appBuild: String,
        thermoBackend: String,
        catalog: CatalogIdentity? = nil
    ) {
        self.coreVersion = coreVersion
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.thermoBackend = thermoBackend
        self.catalog = catalog
    }
}

// MARK: - Projects & Slots

public struct ProjectDraft: Sendable, Hashable, Codable {
    public let name: String
    public let siteName: String?
    public let customerName: String?
    public let notes: String?

    public init(
        name: String,
        siteName: String? = nil,
        customerName: String? = nil,
        notes: String? = nil
    ) {
        self.name = name
        self.siteName = siteName
        self.customerName = customerName
        self.notes = notes
    }
}

public struct ProjectMetadataPatch: Sendable, Hashable, Codable {
    public let name: String?
    public let siteName: String?
    public let customerName: String?
    public let notes: String?

    public init(
        name: String? = nil,
        siteName: String? = nil,
        customerName: String? = nil,
        notes: String? = nil
    ) {
        self.name = name
        self.siteName = siteName
        self.customerName = customerName
        self.notes = notes
    }
}

public struct ProjectRecord: Sendable, Hashable, Codable {
    public let projectId: String
    public let name: String
    public let siteName: String?
    public let customerName: String?
    public let notes: String?
    public let normativeProfile: String
    public let createdAt: String
    public let updatedAt: String
    public let isArchived: Bool
    public let revision: Int

    public init(
        projectId: String,
        name: String,
        siteName: String?,
        customerName: String?,
        notes: String?,
        normativeProfile: String = "RU",
        createdAt: String,
        updatedAt: String,
        isArchived: Bool,
        revision: Int
    ) {
        self.projectId = projectId
        self.name = name
        self.siteName = siteName
        self.customerName = customerName
        self.notes = notes
        self.normativeProfile = normativeProfile
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isArchived = isArchived
        self.revision = revision
    }
}

public struct ProjectSummary: Sendable, Hashable, Codable {
    public let projectId: String
    public let name: String
    public let updatedAt: String
    public let isArchived: Bool
    public let slotCount: Int

    public init(projectId: String, name: String, updatedAt: String, isArchived: Bool, slotCount: Int) {
        self.projectId = projectId
        self.name = name
        self.updatedAt = updatedAt
        self.isArchived = isArchived
        self.slotCount = slotCount
    }
}

public struct SlotRecord: Sendable, Hashable, Codable {
    public let slotId: String
    public let projectId: String
    public let moduleId: ModuleID
    public let instanceLabel: String
    public let createdAt: String

    public init(
        slotId: String,
        projectId: String,
        moduleId: ModuleID,
        instanceLabel: String,
        createdAt: String
    ) {
        self.slotId = slotId
        self.projectId = projectId
        self.moduleId = moduleId
        self.instanceLabel = instanceLabel
        self.createdAt = createdAt
    }
}

// MARK: - Typed Project Ports & Graph Links

public enum ProjectPort: String, Sendable, Hashable, Codable, CaseIterable {
    case m02RequiredEquipmentCapacity = "m02.requiredEquipmentCapacity"
    case m01Refrigerant = "m01.refrigerant"
    case m01EvapSaturation = "m01.evapSaturation"
    case m01CondSaturation = "m01.condSaturation"
    case m01MassFlow = "m01.massFlow"
    case m01CondenserHeatRejection = "m01.condenserHeatRejection"
    case m03SelectedCandidate = "m03.selectedCandidate"
    case m04RequiredArea = "m04.requiredArea"
    case m05Lines = "m05.lines"
    case m05Valve = "m05.valve"
    case m06RequiredReceiverVolume = "m06.requiredReceiverVolume"
    case m08TotalCharge = "m08.totalCharge"
    case m09AnnualElectricalEnergy = "m09.annualElectricalEnergy"

    public var sourceModule: ModuleID {
        switch self {
        case .m02RequiredEquipmentCapacity: return .m02
        case .m01Refrigerant, .m01EvapSaturation, .m01CondSaturation, .m01MassFlow, .m01CondenserHeatRejection:
            return .m01
        case .m03SelectedCandidate: return .m03
        case .m04RequiredArea: return .m04
        case .m05Lines, .m05Valve: return .m05
        case .m06RequiredReceiverVolume: return .m06
        case .m08TotalCharge: return .m08
        case .m09AnnualElectricalEnergy: return .m09
        }
    }

    public var allowedConsumerModules: Set<ModuleID> {
        switch self {
        case .m02RequiredEquipmentCapacity:
            return [.m01, .m03, .m04, .m09, .m10]
        case .m01Refrigerant:
            return [.m03, .m04, .m05, .m06, .m08, .m10]
        case .m01EvapSaturation, .m01CondSaturation:
            return [.m04, .m05, .m06, .m10]
        case .m01MassFlow:
            return [.m05, .m06, .m10]
        case .m01CondenserHeatRejection:
            return [.m04, .m10]
        case .m03SelectedCandidate:
            return [.m09, .m10]
        case .m04RequiredArea:
            return [.m10]
        case .m05Lines, .m05Valve:
            return [.m08, .m10]
        case .m06RequiredReceiverVolume:
            return [.m08, .m10]
        case .m08TotalCharge:
            return [.m10]
        case .m09AnnualElectricalEnergy:
            return [.m10]
        }
    }
}

public enum ProjectPortCompatibility {
    public static func isCompatible(
        upstreamModule: ModuleID,
        upstreamPort: ProjectPort,
        downstreamModule: ModuleID,
        downstreamPort: ProjectPort
    ) -> Bool {
        upstreamPort.sourceModule == upstreamModule
            && upstreamPort == downstreamPort
            && upstreamPort.allowedConsumerModules.contains(downstreamModule)
    }
}

public struct SlotLinkDraft: Sendable, Hashable, Codable {
    public let projectId: String
    public let upstreamSlotId: String
    public let upstreamPort: ProjectPort
    public let downstreamSlotId: String
    public let downstreamPort: ProjectPort

    public init(
        projectId: String,
        upstreamSlotId: String,
        upstreamPort: ProjectPort,
        downstreamSlotId: String,
        downstreamPort: ProjectPort
    ) {
        self.projectId = projectId
        self.upstreamSlotId = upstreamSlotId
        self.upstreamPort = upstreamPort
        self.downstreamSlotId = downstreamSlotId
        self.downstreamPort = downstreamPort
    }
}

public struct SlotLinkRecord: Sendable, Hashable, Codable {
    public let projectId: String
    public let upstreamSlotId: String
    public let upstreamPort: ProjectPort
    public let downstreamSlotId: String
    public let downstreamPort: ProjectPort
    public let createdAt: String

    public init(
        projectId: String,
        upstreamSlotId: String,
        upstreamPort: ProjectPort,
        downstreamSlotId: String,
        downstreamPort: ProjectPort,
        createdAt: String
    ) {
        self.projectId = projectId
        self.upstreamSlotId = upstreamSlotId
        self.upstreamPort = upstreamPort
        self.downstreamSlotId = downstreamSlotId
        self.downstreamPort = downstreamPort
        self.createdAt = createdAt
    }
}

// MARK: - Calculation Runs & Lineage

public struct LineageEntry: Sendable, Hashable, Codable {
    public let downstreamPort: ProjectPort
    public let upstreamRunId: String
    public let upstreamPort: ProjectPort
    public let upstreamResultDigest: String
    public let portValueJSON: Data

    public init(
        downstreamPort: ProjectPort,
        upstreamRunId: String,
        upstreamPort: ProjectPort,
        upstreamResultDigest: String,
        portValueJSON: Data
    ) {
        self.downstreamPort = downstreamPort
        self.upstreamRunId = upstreamRunId
        self.upstreamPort = upstreamPort
        self.upstreamResultDigest = upstreamResultDigest
        self.portValueJSON = portValueJSON
    }
}

public struct NewCalculationRun: Sendable, Hashable, Codable {
    public let moduleId: ModuleID
    public let mode: CalculationMode
    public let status: CalculationStatus
    public let inputPayloadVersion: Int
    public let outputPayloadVersion: Int
    public let inputJSON: Data
    public let resultJSON: Data
    public let resultDigest: String
    public let provenance: CalculationProvenance
    public let isLegacyPayload: Bool

    public init(
        moduleId: ModuleID,
        mode: CalculationMode,
        status: CalculationStatus,
        inputPayloadVersion: Int = 1,
        outputPayloadVersion: Int = 1,
        inputJSON: Data,
        resultJSON: Data,
        resultDigest: String,
        provenance: CalculationProvenance,
        isLegacyPayload: Bool = false
    ) {
        self.moduleId = moduleId
        self.mode = mode
        self.status = status
        self.inputPayloadVersion = inputPayloadVersion
        self.outputPayloadVersion = outputPayloadVersion
        self.inputJSON = inputJSON
        self.resultJSON = resultJSON
        self.resultDigest = resultDigest
        self.provenance = provenance
        self.isLegacyPayload = isLegacyPayload
    }

    /// Convenience factory computing `CanonicalJSON` bytes and `ResultDigestPolicy.v1` digest directly from typed inputs/outputs.
    public static func fromTyped<Input: Encodable, Output: Sendable & Hashable & Codable>(
        moduleId: ModuleID,
        input: Input,
        result: CalculationResult<Output>,
        provenance: CalculationProvenance,
        inputPayloadVersion: Int = 1,
        outputPayloadVersion: Int = 1
    ) throws -> NewCalculationRun {
        let inputBytes = try CanonicalJSON.encode(input)
        let resultBytes = try CanonicalJSON.encode(result)
        let digest = try CanonicalJSON.digest(result, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        return NewCalculationRun(
            moduleId: moduleId,
            mode: result.trace.mode,
            status: result.status,
            inputPayloadVersion: inputPayloadVersion,
            outputPayloadVersion: outputPayloadVersion,
            inputJSON: inputBytes,
            resultJSON: resultBytes,
            resultDigest: digest,
            provenance: provenance
        )
    }
}

public struct CalculationRunRecord: Sendable, Hashable, Codable {
    public let runId: String
    public let slotId: String?
    public let moduleId: ModuleID
    public let mode: CalculationMode
    public let status: CalculationStatus
    public let inputPayloadVersion: Int
    public let outputPayloadVersion: Int
    public let inputJSON: Data
    public let inputSHA256: String
    public let resultJSON: Data
    public let resultDigest: String
    public let resultDigestPolicy: String
    public let provenance: CalculationProvenance
    public let computedAt: String
    public let supersededByRunId: String?
    public let isCurrent: Bool
    public let isLegacyPayload: Bool
    public let lineage: [LineageEntry]

    public init(
        runId: String,
        slotId: String?,
        moduleId: ModuleID,
        mode: CalculationMode,
        status: CalculationStatus,
        inputPayloadVersion: Int,
        outputPayloadVersion: Int,
        inputJSON: Data,
        inputSHA256: String,
        resultJSON: Data,
        resultDigest: String,
        resultDigestPolicy: String,
        provenance: CalculationProvenance,
        computedAt: String,
        supersededByRunId: String?,
        isCurrent: Bool,
        isLegacyPayload: Bool,
        lineage: [LineageEntry]
    ) {
        self.runId = runId
        self.slotId = slotId
        self.moduleId = moduleId
        self.mode = mode
        self.status = status
        self.inputPayloadVersion = inputPayloadVersion
        self.outputPayloadVersion = outputPayloadVersion
        self.inputJSON = inputJSON
        self.inputSHA256 = inputSHA256
        self.resultJSON = resultJSON
        self.resultDigest = resultDigest
        self.resultDigestPolicy = resultDigestPolicy
        self.provenance = provenance
        self.computedAt = computedAt
        self.supersededByRunId = supersededByRunId
        self.isCurrent = isCurrent
        self.isLegacyPayload = isLegacyPayload
        self.lineage = lineage
    }
}

public struct CalculationRunSummary: Sendable, Hashable, Codable {
    public let runId: String
    public let moduleId: ModuleID
    public let mode: CalculationMode
    public let status: CalculationStatus
    public let resultDigest: String
    public let computedAt: String
    public let isCurrent: Bool

    public init(
        runId: String,
        moduleId: ModuleID,
        mode: CalculationMode,
        status: CalculationStatus,
        resultDigest: String,
        computedAt: String,
        isCurrent: Bool
    ) {
        self.runId = runId
        self.moduleId = moduleId
        self.mode = mode
        self.status = status
        self.resultDigest = resultDigest
        self.computedAt = computedAt
        self.isCurrent = isCurrent
    }
}

// MARK: - Computed Staleness

public enum StalenessReason: Sendable, Hashable, Codable {
    case upstreamChanged(port: ProjectPort, upstreamSlotId: String)
    case upstreamMissing(port: ProjectPort, upstreamSlotId: String)
    case linkNotConsumed(port: ProjectPort)
    case upstreamStale(upstreamSlotId: String)
    case upstreamCatalogChanged(upstreamSlotId: String)
    case catalogChanged(fromSHA256: String?, toSHA256: String?)
    case coreVersionChanged(from: SemanticVersion, to: SemanticVersion)
    case legacyPayload(reason: String)

    public var blocksDraft: Bool {
        switch self {
        case .catalogChanged, .upstreamCatalogChanged:
            return false
        case .upstreamChanged, .upstreamMissing, .linkNotConsumed, .upstreamStale, .coreVersionChanged, .legacyPayload:
            return true
        }
    }

    public var blocksFinal: Bool {
        true
    }
}

public struct SlotStatus: Sendable, Hashable, Codable {
    public let slotId: String
    public let moduleId: ModuleID
    public let instanceLabel: String
    public let currentRunId: String?
    public let reasons: [StalenessReason]

    public var isStaleForDraft: Bool {
        reasons.contains(where: \.blocksDraft)
    }

    public var isStaleForFinal: Bool {
        reasons.contains(where: \.blocksFinal)
    }

    public init(
        slotId: String,
        moduleId: ModuleID,
        instanceLabel: String,
        currentRunId: String?,
        reasons: [StalenessReason]
    ) {
        self.slotId = slotId
        self.moduleId = moduleId
        self.instanceLabel = instanceLabel
        self.currentRunId = currentRunId
        self.reasons = reasons
    }
}

// MARK: - Catalog Snapshots, Report Exports & User Equipment

public enum CatalogChannel: String, Sendable, Hashable, Codable, CaseIterable {
    case bundled
    case release
    case beta
    case dev
}

public struct CatalogSnapshotRecord: Sendable, Hashable, Codable {
    public let catalogSHA256: String
    public let catalogVersion: String
    public let schemaVersion: Int
    public let channel: CatalogChannel
    public let manifestJSON: Data
    public let firstUsedAt: String

    public init(
        catalogSHA256: String,
        catalogVersion: String,
        schemaVersion: Int,
        channel: CatalogChannel,
        manifestJSON: Data,
        firstUsedAt: String
    ) {
        self.catalogSHA256 = catalogSHA256.lowercased()
        self.catalogVersion = catalogVersion
        self.schemaVersion = schemaVersion
        self.channel = channel
        self.manifestJSON = manifestJSON
        self.firstUsedAt = firstUsedAt
    }
}

public enum ReportKind: String, Sendable, Hashable, Codable {
    case draft
    case final
}

public enum ReportExportFormat: String, Sendable, Hashable, Codable, CaseIterable {
    case json
    case csv
    case html
    case pdf
    case txt
}

public struct ReportExportDraft: Sendable, Hashable, Codable {
    public let projectId: String?
    public let reportKind: ReportKind
    public let format: ReportExportFormat
    public let language: String
    public let documentSHA256: String
    public let runIds: [String]

    public init(
        projectId: String?,
        reportKind: ReportKind,
        format: ReportExportFormat,
        language: String,
        documentSHA256: String,
        runIds: [String]
    ) {
        self.projectId = projectId
        self.reportKind = reportKind
        self.format = format
        self.language = language
        self.documentSHA256 = documentSHA256
        self.runIds = runIds.sorted()
    }
}

public struct ReportExportRecord: Sendable, Hashable, Codable {
    public let exportId: String
    public let projectId: String?
    public let reportKind: ReportKind
    public let format: ReportExportFormat
    public let language: String
    public let documentSHA256: String
    public let runIds: [String]
    public let createdAt: String

    public init(
        exportId: String,
        projectId: String?,
        reportKind: ReportKind,
        format: ReportExportFormat,
        language: String,
        documentSHA256: String,
        runIds: [String],
        createdAt: String
    ) {
        self.exportId = exportId
        self.projectId = projectId
        self.reportKind = reportKind
        self.format = format
        self.language = language
        self.documentSHA256 = documentSHA256
        self.runIds = runIds
        self.createdAt = createdAt
    }
}

public enum UserEquipmentKind: String, Sendable, Hashable, Codable, CaseIterable {
    case compressorPolynomial = "compressor_polynomial"
    case heatExchanger = "heat_exchanger"
    case valve
}

public struct UserEquipmentRecord: Sendable, Hashable, Codable {
    public let recordId: String
    public let equipmentKind: UserEquipmentKind
    public let payloadJSON: Data
    public let userSourceNote: String
    public let createdAt: String

    public init(
        recordId: String,
        equipmentKind: UserEquipmentKind,
        payloadJSON: Data,
        userSourceNote: String,
        createdAt: String
    ) throws {
        guard !userSourceNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProjectStoreError.invalidInput("User equipment record requires a non-empty userSourceNote.")
        }
        self.recordId = recordId
        self.equipmentKind = equipmentKind
        self.payloadJSON = payloadJSON
        self.userSourceNote = userSourceNote
        self.createdAt = createdAt
    }
}

// MARK: - Errors

public enum ProjectStoreError: Error, Sendable, Equatable, LocalizedError {
    case invalidInput(String)
    case projectNotFound(String)
    case slotNotFound(String)
    case runNotFound(String)
    case duplicateSlot(moduleId: ModuleID, instanceLabel: String)
    case revisionConflict(projectId: String, expected: Int, actual: Int)
    case incompatiblePortLink(String)
    case crossProjectLink(upstreamProject: String, downstreamProject: String)
    case cycleDetected(path: [String])
    case invalidLineage(String)

    public var errorDescription: String? {
        switch self {
        case .invalidInput(let msg): return msg
        case .projectNotFound(let id): return "Project '\(id)' not found."
        case .slotNotFound(let id): return "Slot '\(id)' not found."
        case .runNotFound(let id): return "Calculation run '\(id)' not found."
        case .duplicateSlot(let m, let l): return "Slot (\(m.rawValue), '\(l)') already exists in project."
        case .revisionConflict(let id, let exp, let act):
            return "Revision conflict on project '\(id)': expected \(exp), actual \(act)."
        case .incompatiblePortLink(let msg): return msg
        case .crossProjectLink(let up, let down):
            return "Cross-project link prohibited: '\(up)' -> '\(down)'."
        case .cycleDetected(let path):
            return "Cycle detected in project graph: \(path.joined(separator: " -> "))."
        case .invalidLineage(let msg): return msg
        }
    }
}
