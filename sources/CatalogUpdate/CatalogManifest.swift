import CanonicalCoding
import EquipmentDatabase
import Foundation

// MARK: - Signed Catalog Manifest Types

public struct CatalogFileDescriptor: Sendable, Hashable, Codable {
    public let name: String
    public let sizeBytes: Int
    public let sha256: String

    public init(name: String, sizeBytes: Int, sha256: String) throws {
        guard !name.isEmpty, sizeBytes >= 0, sha256.count == 64, sha256.allSatisfy(\.isHexDigit) else {
            throw CatalogUpdateError.invalidManifest("Invalid file descriptor in manifest.")
        }
        self.name = name
        self.sizeBytes = sizeBytes
        self.sha256 = sha256.lowercased()
    }
}

public struct CatalogSourceDigest: Sendable, Hashable, Codable {
    public let sourceId: String
    public let sha256: String
    public let verificationStatus: VerificationStatus
    public let licenseStatus: String

    public init(
        sourceId: String,
        sha256: String,
        verificationStatus: VerificationStatus,
        licenseStatus: String
    ) {
        self.sourceId = sourceId
        self.sha256 = sha256.lowercased()
        self.verificationStatus = verificationStatus
        self.licenseStatus = licenseStatus
    }
}

public struct CatalogBundleManifest: Sendable, Hashable, Codable {
    public let manifestVersion: Int
    public let catalogVersion: String
    public let schemaVersion: Int
    public let channel: String
    public let minAppVersion: String
    public let createdAt: String
    public let file: CatalogFileDescriptor
    public let contentDigest: String
    public let sources: [CatalogSourceDigest]
    public let recordCounts: [String: Int]
    public let revokedCatalogVersions: [String]
    public let signingKeyId: String

    public init(
        manifestVersion: Int = 1,
        catalogVersion: String,
        schemaVersion: Int,
        channel: String,
        minAppVersion: String,
        createdAt: String,
        file: CatalogFileDescriptor,
        contentDigest: String,
        sources: [CatalogSourceDigest],
        recordCounts: [String: Int],
        revokedCatalogVersions: [String] = [],
        signingKeyId: String
    ) throws {
        guard contentDigest.count == 64, contentDigest.allSatisfy(\.isHexDigit) else {
            throw CatalogUpdateError.invalidManifest("contentDigest must be 64 hex characters.")
        }
        guard !catalogVersion.isEmpty, !signingKeyId.isEmpty else {
            throw CatalogUpdateError.invalidManifest("catalogVersion and signingKeyId must be non-empty.")
        }
        guard DottedVersion(catalogVersion) != nil else {
            throw CatalogUpdateError.invalidManifest("catalogVersion '\(catalogVersion)' must be a dotted numeric version.")
        }
        guard DottedVersion(minAppVersion) != nil else {
            throw CatalogUpdateError.invalidManifest("minAppVersion '\(minAppVersion)' must be a dotted numeric version.")
        }
        self.manifestVersion = manifestVersion
        self.catalogVersion = catalogVersion
        self.schemaVersion = schemaVersion
        self.channel = channel
        self.minAppVersion = minAppVersion
        self.createdAt = createdAt
        self.file = file
        self.contentDigest = contentDigest.lowercased()
        self.sources = sources
        self.recordCounts = recordCounts
        self.revokedCatalogVersions = revokedCatalogVersions
        self.signingKeyId = signingKeyId
    }
}

// MARK: - Version Parsing & Verification Contracts

public struct DottedVersion: Sendable, Hashable, Comparable {
    public let components: [Int]

    public init?(_ raw: String) {
        let parts = raw.split(separator: ".")
        guard !parts.isEmpty else { return nil }
        var nums: [Int] = []
        for p in parts {
            guard let n = Int(p), n >= 0 else { return nil }
            nums.append(n)
        }
        self.components = nums
    }

    public static func < (lhs: DottedVersion, rhs: DottedVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for i in 0..<count {
            let l = i < lhs.components.count ? lhs.components[i] : 0
            let r = i < rhs.components.count ? rhs.components[i] : 0
            if l != r { return l < r }
        }
        return false
    }
}

public protocol CatalogSignatureVerifier: Sendable {
    func verifySignature(
        manifestCanonicalJSON: Data,
        signatureBase64: String,
        signingKeyId: String
    ) -> Bool
}

public protocol CatalogSQLiteValidator: Sendable {
    func validateCatalogPayload(_ data: Data, manifest: CatalogBundleManifest) -> Bool
}

public protocol CatalogPointerStore: Sendable {
    func readActivePointer() async throws -> ActiveCatalogPointer?
    func writeActivePointerAtomic(_ pointer: ActiveCatalogPointer) async throws
}

public struct ActiveCatalogPointer: Sendable, Hashable, Codable {
    public let catalogVersion: String
    public let sha256: String
    public let relativePath: String
    public let channel: String
    public let schemaVersion: Int

    public init(
        catalogVersion: String,
        sha256: String,
        relativePath: String,
        channel: String,
        schemaVersion: Int
    ) {
        self.catalogVersion = catalogVersion
        self.sha256 = sha256.lowercased()
        self.relativePath = relativePath
        self.channel = channel
        self.schemaVersion = schemaVersion
    }
}

public actor InMemoryCatalogPointerStore: CatalogPointerStore {
    private var pointer: ActiveCatalogPointer?

    public init(initial: ActiveCatalogPointer? = nil) {
        self.pointer = initial
    }

    public func readActivePointer() async throws -> ActiveCatalogPointer? {
        pointer
    }

    public func writeActivePointerAtomic(_ pointer: ActiveCatalogPointer) async throws {
        self.pointer = pointer
    }
}

// MARK: - OTA State Machine

public enum CatalogUpdateState: Sendable, Equatable {
    case idle
    case checking
    case downloading
    case verifying
    case validating
    case staged(version: String)
    case activating
    case active(version: String)
    case rolledBack(version: String)
    case failed(CatalogUpdateError)
}

public enum CatalogUpdateError: Error, Sendable, Equatable, LocalizedError {
    case invalidManifest(String)
    case untrustedSigningKey(String)
    case invalidSignature
    case fileSizeMismatch(expected: Int, actual: Int)
    case sha256Mismatch(expected: String, actual: String)
    case unsupportedSchemaVersion(Int)
    case minAppVersionNotMet(required: String, current: String)
    case revokedVersion(String)
    case rollbackRejected(active: String, candidate: String)
    case sqliteValidationFailed
    case releaseChannelViolation(String)
    case activeCalculationSessionInProgress

    public var errorDescription: String? {
        switch self {
        case .invalidManifest(let msg): return msg
        case .untrustedSigningKey(let keyId): return "Untrusted catalog signing key '\(keyId)'."
        case .invalidSignature: return "Ed25519 manifest signature verification failed."
        case .fileSizeMismatch(let exp, let act): return "Catalog size mismatch: expected \(exp) bytes, got \(act)."
        case .sha256Mismatch(let exp, let act): return "Catalog SHA-256 mismatch: expected \(exp), got \(act)."
        case .unsupportedSchemaVersion(let v): return "Catalog schema_version \(v) is outside supported range."
        case .minAppVersionNotMet(let req, let cur): return "Catalog requires app version >= \(req) (current \(cur))."
        case .revokedVersion(let v): return "Catalog version \(v) has been revoked."
        case .rollbackRejected(let act, let cand): return "Silent downgrade blocked: \(cand) < active \(act)."
        case .sqliteValidationFailed: return "Catalog SQLite integrity/foreign-key/smoke validation failed."
        case .releaseChannelViolation(let msg): return msg
        case .activeCalculationSessionInProgress: return "Staged update deferred until active calculation session finishes."
        }
    }
}

/// Manages signed OTA catalog verification, staging, atomic activation, and offline fallback.
public actor CatalogUpdateManager {
    private let bundledCatalog: ActiveCatalogPointer
    private var activeCatalog: ActiveCatalogPointer
    private var previousCatalog: ActiveCatalogPointer?
    private let pointerStore: any CatalogPointerStore
    private let signatureVerifier: any CatalogSignatureVerifier
    private let sqliteValidator: any CatalogSQLiteValidator
    private let trustedKeyIds: Set<String>
    private let supportedSchemaRange: ClosedRange<Int>
    private let currentAppVersion: String

    private var activeSessionCount: Int = 0
    private var stagedUpdate: (pointer: ActiveCatalogPointer, data: Data)?
    public private(set) var state: CatalogUpdateState = .idle

    public init(
        bundledCatalog: ActiveCatalogPointer,
        pointerStore: any CatalogPointerStore,
        signatureVerifier: any CatalogSignatureVerifier,
        sqliteValidator: any CatalogSQLiteValidator,
        trustedKeyIds: Set<String>,
        supportedSchemaRange: ClosedRange<Int>,
        currentAppVersion: String
    ) {
        self.bundledCatalog = bundledCatalog
        self.activeCatalog = bundledCatalog
        self.pointerStore = pointerStore
        self.signatureVerifier = signatureVerifier
        self.sqliteValidator = sqliteValidator
        self.trustedKeyIds = trustedKeyIds
        self.supportedSchemaRange = supportedSchemaRange
        self.currentAppVersion = currentAppVersion
    }

    public func currentCatalogPointer() -> ActiveCatalogPointer {
        activeCatalog
    }

    public func beginCalculationSession() -> ActiveCatalogPointer {
        activeSessionCount += 1
        return activeCatalog
    }

    public func endCalculationSession() async throws {
        activeSessionCount = max(0, activeSessionCount - 1)
        if activeSessionCount == 0, let pending = stagedUpdate {
            try await activatePointer(pending.pointer)
            stagedUpdate = nil
        }
    }

    /// Verifies, validates, and atomically activates (or stages if a calculation session is running) a signed catalog bundle.
    /// Any verification failure leaves `activeCatalog` untouched (`03` §5.5).
    @discardableResult
    public func installCatalogUpdate(
        manifest: CatalogBundleManifest,
        signatureBase64: String,
        catalogFileData: Data,
        targetRelativePath: String,
        allowExplicitRollback: Bool = false
    ) async throws -> CatalogUpdateState {
        state = .verifying

        guard trustedKeyIds.contains(manifest.signingKeyId) else {
            let err = CatalogUpdateError.untrustedSigningKey(manifest.signingKeyId)
            state = .failed(err)
            throw err
        }

        let canonicalManifestData = try CanonicalJSON.encode(manifest)
        guard signatureVerifier.verifySignature(
            manifestCanonicalJSON: canonicalManifestData,
            signatureBase64: signatureBase64,
            signingKeyId: manifest.signingKeyId
        ) else {
            let err = CatalogUpdateError.invalidSignature
            state = .failed(err)
            throw err
        }

        guard catalogFileData.count == manifest.file.sizeBytes else {
            let err = CatalogUpdateError.fileSizeMismatch(expected: manifest.file.sizeBytes, actual: catalogFileData.count)
            state = .failed(err)
            throw err
        }

        let actualSHA = CanonicalJSON.sha256Hex(of: catalogFileData)
        guard actualSHA == manifest.file.sha256 else {
            let err = CatalogUpdateError.sha256Mismatch(expected: manifest.file.sha256, actual: actualSHA)
            state = .failed(err)
            throw err
        }

        guard supportedSchemaRange.contains(manifest.schemaVersion) else {
            let err = CatalogUpdateError.unsupportedSchemaVersion(manifest.schemaVersion)
            state = .failed(err)
            throw err
        }

        guard let minV = DottedVersion(manifest.minAppVersion),
              let curV = DottedVersion(currentAppVersion)
        else {
            let err = CatalogUpdateError.invalidManifest(
                "Invalid dotted version format: minAppVersion='\(manifest.minAppVersion)', currentAppVersion='\(currentAppVersion)'."
            )
            state = .failed(err)
            throw err
        }
        if curV < minV {
            let err = CatalogUpdateError.minAppVersionNotMet(required: manifest.minAppVersion, current: currentAppVersion)
            state = .failed(err)
            throw err
        }

        if manifest.revokedCatalogVersions.contains(manifest.catalogVersion) {
            let err = CatalogUpdateError.revokedVersion(manifest.catalogVersion)
            state = .failed(err)
            throw err
        }

        if manifest.channel == "release" || manifest.channel == "bundled" {
            if manifest.sources.isEmpty {
                let err = CatalogUpdateError.releaseChannelViolation(
                    "Release/bundled catalog manifest must declare at least one verified source citation."
                )
                state = .failed(err)
                throw err
            }
            if let badSource = manifest.sources.first(where: { $0.verificationStatus != .verified || $0.licenseStatus != "permitted" }) {
                let err = CatalogUpdateError.releaseChannelViolation(
                    "Release channel rejects unverified/unlicensed source '\(badSource.sourceId)'."
                )
                state = .failed(err)
                throw err
            }
        }

        guard let activeV = DottedVersion(activeCatalog.catalogVersion),
              let candV = DottedVersion(manifest.catalogVersion)
        else {
            let err = CatalogUpdateError.invalidManifest(
                "Invalid dotted catalog version: active='\(activeCatalog.catalogVersion)', candidate='\(manifest.catalogVersion)'."
            )
            state = .failed(err)
            throw err
        }
        if !allowExplicitRollback && candV < activeV {
            let err = CatalogUpdateError.rollbackRejected(active: activeCatalog.catalogVersion, candidate: manifest.catalogVersion)
            state = .failed(err)
            throw err
        }

        state = .validating
        guard sqliteValidator.validateCatalogPayload(catalogFileData, manifest: manifest) else {
            let err = CatalogUpdateError.sqliteValidationFailed
            state = .failed(err)
            throw err
        }

        let nextPointer = ActiveCatalogPointer(
            catalogVersion: manifest.catalogVersion,
            sha256: actualSHA,
            relativePath: targetRelativePath,
            channel: manifest.channel,
            schemaVersion: manifest.schemaVersion
        )

        if activeSessionCount > 0 {
            stagedUpdate = (nextPointer, catalogFileData)
            state = .staged(version: nextPointer.catalogVersion)
            return state
        }

        try await activatePointer(nextPointer)
        return state
    }

    /// Simulates or executes launch health verification; falls back to `previousCatalog` then `bundledCatalog`.
    @discardableResult
    public func verifyActiveHealthOrRollback(isHealthy: Bool) async throws -> ActiveCatalogPointer {
        if let persisted = try await pointerStore.readActivePointer() {
            activeCatalog = persisted
        }
        if isHealthy {
            state = .active(version: activeCatalog.catalogVersion)
            return activeCatalog
        }
        let fallback: ActiveCatalogPointer
        if let prev = previousCatalog, prev != activeCatalog {
            fallback = prev
            previousCatalog = nil
        } else {
            fallback = bundledCatalog
            previousCatalog = nil
        }
        try await pointerStore.writeActivePointerAtomic(fallback)
        activeCatalog = fallback
        state = .rolledBack(version: fallback.catalogVersion)
        return fallback
    }

    private func activatePointer(_ pointer: ActiveCatalogPointer) async throws {
        state = .activating
        let prior = activeCatalog
        try await pointerStore.writeActivePointerAtomic(pointer)
        previousCatalog = prior
        activeCatalog = pointer
        state = .active(version: pointer.catalogVersion)
    }
}
