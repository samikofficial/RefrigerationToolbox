import CanonicalCoding
import CatalogUpdate
import Foundation
import XCTest

private struct LiveTestSignatureVerifier: CatalogSignatureVerifier {
    let acceptedKeyId: String
    let acceptedSig: String

    func verifySignature(manifestCanonicalJSON: Data, signatureBase64: String, signingKeyId: String) -> Bool {
        signingKeyId == acceptedKeyId && signatureBase64 == acceptedSig
    }
}

private struct LiveSQLiteHeaderValidator: CatalogSQLiteValidator {
    func validateCatalogPayload(_ data: Data, manifest: CatalogBundleManifest) -> Bool {
        // Check real SQLite 3 magic header ("SQLite format 3\0")
        let magic = Data("SQLite format 3\0".utf8)
        return data.count >= magic.count && data.prefix(magic.count) == magic
    }
}

/// Validates our REAL `data/verified/catalog_manifest_v1.json` and `data/verified/equipment_catalog_v1.sqlite`
/// directly through `CatalogUpdateManager`.
final class CatalogManifestLiveValidationTests: XCTestCase {

    private var verifiedDirURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CatalogUpdateTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadRealManifestAndSQLite() throws -> (CatalogBundleManifest, Data) {
        let manifestData = try Data(contentsOf: verifiedDirURL.appendingPathComponent("catalog_manifest_v1.json"))
        let manifest = try JSONDecoder().decode(CatalogBundleManifest.self, from: manifestData)
        let sqliteData = try Data(contentsOf: verifiedDirURL.appendingPathComponent("equipment_catalog_v1.sqlite"))
        return (manifest, sqliteData)
    }

    func testRealDevCatalogManifestInstallsAndVerifiesSHA256() async throws {
        let (manifest, sqliteData) = try loadRealManifestAndSQLite()
        XCTAssertEqual(manifest.channel, "dev")
        XCTAssertEqual(manifest.schemaVersion, 1)
        XCTAssertEqual(manifest.file.sizeBytes, sqliteData.count)
        XCTAssertEqual(manifest.file.sha256, CanonicalJSON.sha256Hex(of: sqliteData))

        let bundled = ActiveCatalogPointer(
            catalogVersion: "0.9.0",
            sha256: String(repeating: "0", count: 64),
            relativePath: "Bundled/equipment_catalog_v0.sqlite",
            channel: "bundled",
            schemaVersion: 1
        )
        let store = InMemoryCatalogPointerStore(initial: bundled)
        let manager = CatalogUpdateManager(
            bundledCatalog: bundled,
            pointerStore: store,
            signatureVerifier: LiveTestSignatureVerifier(acceptedKeyId: manifest.signingKeyId, acceptedSig: "DEV_SIG"),
            sqliteValidator: LiveSQLiteHeaderValidator(),
            trustedKeyIds: [manifest.signingKeyId],
            supportedSchemaRange: 1...2,
            currentAppVersion: "1.0.0"
        )

        let state = try await manager.installCatalogUpdate(
            manifest: manifest,
            signatureBase64: "DEV_SIG",
            catalogFileData: sqliteData,
            targetRelativePath: "Installed/equipment_catalog_v1.sqlite"
        )
        XCTAssertEqual(state, .active(version: manifest.catalogVersion))
        let pointer = await manager.currentCatalogPointer()
        XCTAssertEqual(pointer.sha256, manifest.file.sha256)
    }

    func testTamperedRealSQLiteBytesAndReleaseChannelViolationRejected() async throws {
        let (manifest, sqliteData) = try loadRealManifestAndSQLite()
        let bundled = ActiveCatalogPointer(
            catalogVersion: "0.9.0",
            sha256: String(repeating: "0", count: 64),
            relativePath: "Bundled/equipment_catalog_v0.sqlite",
            channel: "bundled",
            schemaVersion: 1
        )
        let store = InMemoryCatalogPointerStore(initial: bundled)
        let manager = CatalogUpdateManager(
            bundledCatalog: bundled,
            pointerStore: store,
            signatureVerifier: LiveTestSignatureVerifier(acceptedKeyId: manifest.signingKeyId, acceptedSig: "DEV_SIG"),
            sqliteValidator: LiveSQLiteHeaderValidator(),
            trustedKeyIds: [manifest.signingKeyId],
            supportedSchemaRange: 1...2,
            currentAppVersion: "1.0.0"
        )

        // 1. Flip 1 byte in real SQLite payload -> rejected
        var tampered = sqliteData
        tampered[tampered.count / 2] ^= 0xFF
        do {
            _ = try await manager.installCatalogUpdate(
                manifest: manifest,
                signatureBase64: "DEV_SIG",
                catalogFileData: tampered,
                targetRelativePath: "Installed/equipment_catalog_v1.sqlite"
            )
            XCTFail("Expected tampered SQLite rejection")
        } catch let error as CatalogUpdateError {
            XCTAssertEqual(error, .sha256Mismatch(expected: manifest.file.sha256, actual: CanonicalJSON.sha256Hex(of: tampered)))
        }

        // 2. Relabel dev manifest with pending_verification sources as "release" -> releaseChannelViolation
        let releaseManifest = try CatalogBundleManifest(
            catalogVersion: manifest.catalogVersion,
            schemaVersion: manifest.schemaVersion,
            channel: "release",
            minAppVersion: manifest.minAppVersion,
            createdAt: manifest.createdAt,
            file: manifest.file,
            contentDigest: manifest.contentDigest,
            sources: manifest.sources,
            recordCounts: manifest.recordCounts,
            revokedCatalogVersions: manifest.revokedCatalogVersions,
            signingKeyId: manifest.signingKeyId
        )
        do {
            _ = try await manager.installCatalogUpdate(
                manifest: releaseManifest,
                signatureBase64: "DEV_SIG",
                catalogFileData: sqliteData,
                targetRelativePath: "Installed/equipment_catalog_v1.sqlite"
            )
            XCTFail("Expected releaseChannelViolation for pending_verification/manufacturer_public_catalog sources")
        } catch let error as CatalogUpdateError {
            guard case .releaseChannelViolation = error else {
                return XCTFail("Expected releaseChannelViolation, got \(error)")
            }
        }
    }
}
