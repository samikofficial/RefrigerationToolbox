import CanonicalCoding
import CatalogUpdate
import EquipmentDatabase
import Foundation
import XCTest

private struct StubSignatureVerifier: CatalogSignatureVerifier {
    let validSignature: String
    func verifySignature(manifestCanonicalJSON: Data, signatureBase64: String, signingKeyId: String) -> Bool {
        signatureBase64 == validSignature
    }
}

private struct StubSQLiteValidator: CatalogSQLiteValidator {
    let isValid: Bool
    func validateCatalogPayload(_ data: Data, manifest: CatalogBundleManifest) -> Bool {
        isValid
    }
}

final class CatalogUpdateTests: XCTestCase {
    private let bundled = ActiveCatalogPointer(
        catalogVersion: "2026.12.01.1",
        sha256: String(repeating: "0", count: 64),
        relativePath: "BundledCatalog/equipment_catalog.sqlite",
        channel: "bundled",
        schemaVersion: 1
    )

    private func makeBundle(
        version: String = "2026.12.07.1",
        schemaVersion: Int = 1,
        channel: String = "release",
        minAppVersion: String = "1.0.0",
        verificationStatus: VerificationStatus = .verified,
        licenseStatus: String = "permitted",
        revoked: [String] = [],
        signingKeyId: String = "rtc-2026-a",
        payload: Data = Data("SQLite format 3 valid test payload".utf8)
    ) throws -> (CatalogBundleManifest, Data) {
        let sha = CanonicalJSON.sha256Hex(of: payload)
        let manifest = try CatalogBundleManifest(
            catalogVersion: version,
            schemaVersion: schemaVersion,
            channel: channel,
            minAppVersion: minAppVersion,
            createdAt: "2026-12-07T00:00:00.000Z",
            file: try CatalogFileDescriptor(name: "equipment_catalog.sqlite", sizeBytes: payload.count, sha256: sha),
            contentDigest: sha,
            sources: [
                CatalogSourceDigest(
                    sourceId: "bitzer-kp-180",
                    sha256: String(repeating: "1", count: 64),
                    verificationStatus: verificationStatus,
                    licenseStatus: licenseStatus
                )
            ],
            recordCounts: ["compressors": 10],
            revokedCatalogVersions: revoked,
            signingKeyId: signingKeyId
        )
        return (manifest, payload)
    }

    func testTamperedBytesAndBadSignatureLeaveActiveCatalogUntouched_CATT02_T03() async throws {
        let store = InMemoryCatalogPointerStore(initial: bundled)
        let manager = CatalogUpdateManager(
            bundledCatalog: bundled,
            pointerStore: store,
            signatureVerifier: StubSignatureVerifier(validSignature: "VALID_SIG"),
            sqliteValidator: StubSQLiteValidator(isValid: true),
            trustedKeyIds: ["rtc-2026-a"],
            supportedSchemaRange: 1...2,
            currentAppVersion: "1.0.0"
        )

        let (manifest, payload) = try makeBundle()
        var tampered = payload
        tampered[0] ^= 0xFF

        do {
            try await manager.installCatalogUpdate(
                manifest: manifest,
                signatureBase64: "VALID_SIG",
                catalogFileData: tampered,
                targetRelativePath: "versions/2026.12.07.1/equipment_catalog.sqlite"
            )
            XCTFail("Expected sha256Mismatch")
        } catch let err as CatalogUpdateError {
            guard case .sha256Mismatch = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }
        let activeAfterTamper = await manager.currentCatalogPointer()
        XCTAssertEqual(activeAfterTamper, bundled)

        do {
            try await manager.installCatalogUpdate(
                manifest: manifest,
                signatureBase64: "BAD_SIG",
                catalogFileData: payload,
                targetRelativePath: "versions/2026.12.07.1/equipment_catalog.sqlite"
            )
            XCTFail("Expected invalidSignature")
        } catch let err as CatalogUpdateError {
            XCTAssertEqual(err, .invalidSignature)
        }
        let activeAfterBadSig = await manager.currentCatalogPointer()
        XCTAssertEqual(activeAfterBadSig, bundled)
    }

    func testSchemaRangeReleaseChannelSessionDeferralAndRollback_CATT04_T05() async throws {
        let store = InMemoryCatalogPointerStore(initial: bundled)
        let manager = CatalogUpdateManager(
            bundledCatalog: bundled,
            pointerStore: store,
            signatureVerifier: StubSignatureVerifier(validSignature: "VALID_SIG"),
            sqliteValidator: StubSQLiteValidator(isValid: true),
            trustedKeyIds: ["rtc-2026-a"],
            supportedSchemaRange: 1...1,
            currentAppVersion: "1.0.0"
        )

        // Unsupported schema rejected
        let (badSchemaManifest, payload) = try makeBundle(schemaVersion: 99)
        do {
            try await manager.installCatalogUpdate(
                manifest: badSchemaManifest,
                signatureBase64: "VALID_SIG",
                catalogFileData: payload,
                targetRelativePath: "v99"
            )
            XCTFail("Expected unsupportedSchemaVersion")
        } catch let err as CatalogUpdateError {
            XCTAssertEqual(err, .unsupportedSchemaVersion(99))
        }

        // Release channel blocks pending_verification
        let (pendingManifest, pendingData) = try makeBundle(verificationStatus: .pendingVerification)
        do {
            try await manager.installCatalogUpdate(
                manifest: pendingManifest,
                signatureBase64: "VALID_SIG",
                catalogFileData: pendingData,
                targetRelativePath: "v_pending"
            )
            XCTFail("Expected releaseChannelViolation")
        } catch let err as CatalogUpdateError {
            guard case .releaseChannelViolation = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }

        // Session deferral: active session holds pointer at bundled until endCalculationSession()
        let sessionPointer = await manager.beginCalculationSession()
        XCTAssertEqual(sessionPointer, bundled)

        let (validManifest, validData) = try makeBundle(version: "2026.12.07.2")
        let stagedState = try await manager.installCatalogUpdate(
            manifest: validManifest,
            signatureBase64: "VALID_SIG",
            catalogFileData: validData,
            targetRelativePath: "versions/2026.12.07.2/equipment_catalog.sqlite"
        )
        XCTAssertEqual(stagedState, .staged(version: "2026.12.07.2"))
        let duringSession = await manager.currentCatalogPointer()
        XCTAssertEqual(duringSession, bundled)

        try await manager.endCalculationSession()
        let afterSession = await manager.currentCatalogPointer()
        XCTAssertEqual(afterSession.catalogVersion, "2026.12.07.2")

        // Install v3 so previousCatalog becomes v2; then double failure rolls v3 -> v2 -> bundled!
        let (v3Manifest, v3Data) = try makeBundle(version: "2026.12.07.3")
        _ = try await manager.installCatalogUpdate(
            manifest: v3Manifest,
            signatureBase64: "VALID_SIG",
            catalogFileData: v3Data,
            targetRelativePath: "versions/2026.12.07.3/equipment_catalog.sqlite"
        )

        // Anti-rollback blocks v2 when v3 is active
        do {
            try await manager.installCatalogUpdate(
                manifest: validManifest,
                signatureBase64: "VALID_SIG",
                catalogFileData: validData,
                targetRelativePath: "versions/2026.12.07.2/equipment_catalog.sqlite"
            )
            XCTFail("Expected rollbackRejected")
        } catch let err as CatalogUpdateError {
            guard case .rollbackRejected = err else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }

        // First unhealthy check rolls v3 -> v2; second unhealthy check rolls v2 -> bundled!
        let firstFallback = try await manager.verifyActiveHealthOrRollback(isHealthy: false)
        XCTAssertEqual(firstFallback.catalogVersion, "2026.12.07.2")
        let secondFallback = try await manager.verifyActiveHealthOrRollback(isHealthy: false)
        XCTAssertEqual(secondFallback, bundled)

        // Malformed dotted version rejected at manifest init (fail-closed)
        XCTAssertThrowsError(try makeBundle(version: "not-a-dotted-version")) { err in
            guard case .invalidManifest = err as? CatalogUpdateError else {
                XCTFail("Wrong error: \(err)")
                return
            }
        }
    }
}
