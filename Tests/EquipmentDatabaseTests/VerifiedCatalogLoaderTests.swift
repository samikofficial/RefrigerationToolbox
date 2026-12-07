import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class VerifiedCatalogLoaderTests: XCTestCase {

    private func verifiedDirectoryURL() throws -> URL {
        // #filePath is .../Tests/EquipmentDatabaseTests/VerifiedCatalogLoaderTests.swift
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let verifiedDir = repoRoot.appendingPathComponent("data/verified", isDirectory: true)
        XCTAssertTrue(FileManager.default.fileExists(atPath: verifiedDir.path), "data/verified directory not found at \(verifiedDir.path)")
        return verifiedDir
    }

    func testLoadRealVerifiedBitzerBundleCountsAndSpotChecks() throws {
        let dir = try verifiedDirectoryURL()
        let loader = VerifiedCatalogJSONLoader()
        let bundle = try loader.loadBundle(fromVerifiedDirectory: dir)

        // Exact v1 counts & strict exclusion of out-of-scope R744 / R515B
        XCTAssertEqual(bundle.ecolineV1Compressors.count, 136)
        XCTAssertEqual(bundle.ecolineOutOfScopeExcluded, 120)
        XCTAssertEqual(bundle.screwV1Compressors.count, 90)
        XCTAssertEqual(bundle.screwOutOfScopeExcluded, 0)
        XCTAssertEqual(bundle.r410aRatingGrid.count, 256)

        // Verify zero out-of-scope series leaked into v1 bundle
        XCTAssertFalse(bundle.ecolineV1Compressors.contains { $0.series.contains("CO2") || $0.series == "ECOLINE_H_HEAT_PUMP" && $0.model.contains("R515B") })

        // Spot-check 2KES-05Y (ECOLINE_HFC_HFO)
        let kes = try XCTUnwrap(bundle.ecolineV1Compressors.first { $0.model == "2KES-05Y" })
        XCTAssertEqual(kes.displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0, 4.06, accuracy: 1e-6)
        XCTAssertEqual(kes.weight?.value(in: .kilogram) ?? 0.0, 46.0, accuracy: 1e-6)
        XCTAssertEqual(kes.maxOperatingCurrent?.value(in: .ampere) ?? 0.0, 2.8, accuracy: 1e-6)
        XCTAssertEqual(kes.sourceId, "bitzer-kp-180")

        // Spot-check NH3 open-type compressor W2TA-K
        let nh3 = try XCTUnwrap(bundle.ecolineV1Compressors.first { $0.model == "W2TA-K" })
        XCTAssertEqual(nh3.compressorType, .reciprocatingOpen)

        // Spot-check Screw HSK5343-30
        let hsk = try XCTUnwrap(bundle.screwV1Compressors.first { $0.model == "HSK5343-30" })
        XCTAssertEqual(hsk.displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0, 84.0, accuracy: 1e-6)
        XCTAssertEqual(hsk.compressorType, .screwSemihermetic)

        // Spot-check R410A rating point 4FDC-5Y at tc=30 C, to=12.5 C
        let r410Pt = try XCTUnwrap(bundle.r410aRatingGrid.first {
            $0.model == "4FDC-5Y"
                && abs($0.condensingTemp.value(in: .celsius) - 30.0) < 1e-6
                && abs($0.evaporatingTemp.value(in: .celsius) - 12.5) < 1e-6
        })
        XCTAssertEqual(r410Pt.coolingCapacity.value(in: .watt), 23_400.0, accuracy: 1e-3)
        XCTAssertEqual(r410Pt.powerInput.value(in: .kilowatt), 3.02, accuracy: 1e-6)
        XCTAssertEqual(r410Pt.refrigerant, .r410A)
    }

    func testGeneratedSQLiteAndCatalogManifestExistWithMatchingSize() throws {
        let dir = try verifiedDirectoryURL()
        let sqliteURL = dir.appendingPathComponent("equipment_catalog_v1.sqlite")
        let manifestURL = dir.appendingPathComponent("catalog_manifest_v1.json")

        XCTAssertTrue(FileManager.default.fileExists(atPath: sqliteURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: manifestURL.path))

        let manifestData = try Data(contentsOf: manifestURL)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: manifestData) as? [String: Any])
        let fileObj = try XCTUnwrap(json["file"] as? [String: Any])
        let expectedSize = try XCTUnwrap(fileObj["sizeBytes"] as? Int)
        let expectedSHA = try XCTUnwrap(fileObj["sha256"] as? String)
        XCTAssertEqual(expectedSHA.count, 64)

        let attrs = try FileManager.default.attributesOfItem(atPath: sqliteURL.path)
        let actualSize = try XCTUnwrap(attrs[.size] as? Int)
        XCTAssertEqual(actualSize, expectedSize)

        let counts = try XCTUnwrap(json["recordCounts"] as? [String: Int])
        XCTAssertEqual(counts["ecoline_v1_models"], 136)
        XCTAssertEqual(counts["screw_v1_models"], 90)
        XCTAssertEqual(counts["rating_grid_points"], 256)
    }

    func testInvalidSHA256InJSONThrows() throws {
        let badJSON = Data("""
        {
          "schemaVersion": "1.0",
          "status": "verified",
          "records": [
            {
              "series": "ECOLINE_HFC_HFO",
              "v1_refrigerant_scope": true,
              "model": "2KES-05Y",
              "motor_version": 1,
              "source_id": "bitzer-kp-180",
              "source_sha256": "short"
            }
          ]
        }
        """.utf8)
        let loader = VerifiedCatalogJSONLoader()
        XCTAssertThrowsError(try loader.loadCompressors(from: badJSON))
    }
}
