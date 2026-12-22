import CanonicalCoding
import Foundation

public enum ProjectArchiveSchemaVersion {
    public static let formatIdentifier = "rtproj"
    public static let current = 1
}

public enum ProjectArchiveError: Error, Sendable, Equatable, LocalizedError {
    case invalidJSON(String)
    case invalidFormat(String)
    case unsupportedSchemaVersion(Int)
    case integrityMismatch(expected: String, actual: String)
    case invalidGraph(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidJSON(detail):
            return "Invalid .rtproj archive JSON: \(detail)"
        case let .invalidFormat(actual):
            return "Unsupported archive format '\(actual)'; expected '\(ProjectArchiveSchemaVersion.formatIdentifier)'."
        case let .unsupportedSchemaVersion(version):
            return "Unsupported .rtproj schemaVersion \(version) (max supported: \(ProjectArchiveSchemaVersion.current))."
        case let .integrityMismatch(expected, actual):
            return "Archive SHA-256 mismatch (expected \(expected), computed \(actual))."
        case let .invalidGraph(detail):
            return "Invalid project DAG in .rtproj archive: \(detail)"
        }
    }
}

/// Complete portable project payload sealed inside a `.rtproj` archive.
public struct ProjectArchivePayload: Sendable, Hashable, Codable {
    public let project: ProjectRecord
    public let slots: [SlotRecord]
    public let runs: [CalculationRunRecord]
    public let links: [SlotLinkRecord]
    public let catalogSnapshots: [CatalogSnapshotRecord]
    public let exportedAtISO: String
    public let appVersion: String

    public init(
        project: ProjectRecord,
        slots: [SlotRecord],
        runs: [CalculationRunRecord],
        links: [SlotLinkRecord],
        catalogSnapshots: [CatalogSnapshotRecord],
        exportedAtISO: String,
        appVersion: String
    ) {
        self.project = project
        self.slots = slots
        self.runs = runs
        self.links = links
        self.catalogSnapshots = catalogSnapshots
        self.exportedAtISO = exportedAtISO
        self.appVersion = appVersion
    }
}

/// Top-level `.rtproj` JSON envelope protected by a canonical SHA-256 integrity seal.
public struct ProjectArchiveDocument: Sendable, Hashable, Codable {
    public let format: String
    public let schemaVersion: Int
    public let archiveSHA256: String
    public let payload: ProjectArchivePayload

    public init(
        format: String = ProjectArchiveSchemaVersion.formatIdentifier,
        schemaVersion: Int = ProjectArchiveSchemaVersion.current,
        archiveSHA256: String,
        payload: ProjectArchivePayload
    ) {
        self.format = format
        self.schemaVersion = schemaVersion
        self.archiveSHA256 = archiveSHA256
        self.payload = payload
    }
}

/// Deterministic `.rtproj` exporter/importer with fail-closed SHA-256, schema, and DAG acyclicity checks.
public enum ProjectArchiveCodec {

    public static func encode(payload: ProjectArchivePayload) throws -> Data {
        try validateGraph(payload: payload)
        let canonicalPayloadBytes = try CanonicalJSON.encode(payload)
        let digest = PureSHA256.hex(of: canonicalPayloadBytes)
        let doc = ProjectArchiveDocument(
            format: ProjectArchiveSchemaVersion.formatIdentifier,
            schemaVersion: ProjectArchiveSchemaVersion.current,
            archiveSHA256: digest,
            payload: payload
        )
        return try CanonicalJSON.encode(doc)
    }

    public static func decode(data: Data) throws -> ProjectArchivePayload {
        let doc: ProjectArchiveDocument
        do {
            doc = try JSONDecoder().decode(ProjectArchiveDocument.self, from: data)
        } catch {
            throw ProjectArchiveError.invalidJSON(error.localizedDescription)
        }

        guard doc.format == ProjectArchiveSchemaVersion.formatIdentifier else {
            throw ProjectArchiveError.invalidFormat(doc.format)
        }
        guard doc.schemaVersion >= 1 && doc.schemaVersion <= ProjectArchiveSchemaVersion.current else {
            throw ProjectArchiveError.unsupportedSchemaVersion(doc.schemaVersion)
        }

        let canonicalPayloadBytes = try CanonicalJSON.encode(doc.payload)
        let computedDigest = PureSHA256.hex(of: canonicalPayloadBytes)
        guard computedDigest == doc.archiveSHA256.lowercased() else {
            throw ProjectArchiveError.integrityMismatch(expected: doc.archiveSHA256, actual: computedDigest)
        }

        try validateGraph(payload: doc.payload)
        return doc.payload
    }

    private static func validateGraph(payload: ProjectArchivePayload) throws {
        let projectId = payload.project.projectId
        var slotIds: Set<String> = []
        for slot in payload.slots {
            guard slot.projectId == projectId else {
                throw ProjectArchiveError.invalidGraph("Slot '\(slot.slotId)' belongs to project '\(slot.projectId)', expected '\(projectId)'.")
            }
            guard slotIds.insert(slot.slotId).inserted else {
                throw ProjectArchiveError.invalidGraph("Duplicate slotId '\(slot.slotId)'.")
            }
        }

        var adjacency: [String: [String]] = [:]
        var inDegree: [String: Int] = Dictionary(uniqueKeysWithValues: slotIds.map { ($0, 0) })

        for link in payload.links {
            guard link.projectId == projectId else {
                throw ProjectArchiveError.invalidGraph("Link references foreign project '\(link.projectId)'.")
            }
            guard slotIds.contains(link.upstreamSlotId), slotIds.contains(link.downstreamSlotId) else {
                throw ProjectArchiveError.invalidGraph("Link references missing slot (\(link.upstreamSlotId) -> \(link.downstreamSlotId)).")
            }
            if link.upstreamSlotId == link.downstreamSlotId {
                throw ProjectArchiveError.invalidGraph("Self-loop detected on slot '\(link.upstreamSlotId)'.")
            }
            adjacency[link.upstreamSlotId, default: []].append(link.downstreamSlotId)
            inDegree[link.downstreamSlotId, default: 0] += 1
        }

        // Kahn's topological sort for strict DAG acyclicity
        var queue = inDegree.filter { $0.value == 0 }.map(\.key)
        var visited = 0
        while let current = queue.popLast() {
            visited += 1
            for next in adjacency[current] ?? [] {
                let updated = (inDegree[next] ?? 1) - 1
                inDegree[next] = updated
                if updated == 0 {
                    queue.append(next)
                }
            }
        }

        guard visited == slotIds.count else {
            throw ProjectArchiveError.invalidGraph("Cyclic dependency detected in project slot links.")
        }
    }
}
