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
        XCTAssertEqual(json["channel"] as? String, "dev")
        let fileObj = try XCTUnwrap(json["file"] as? [String: Any])
        let expectedSize = try XCTUnwrap(fileObj["sizeBytes"] as? Int)
        let expectedSHA = try XCTUnwrap(fileObj["sha256"] as? String)
        let contentDigest = try XCTUnwrap(json["contentDigest"] as? String)
        XCTAssertEqual(expectedSHA.count, 64)
        XCTAssertEqual(contentDigest, expectedSHA)

        let sqliteData = try Data(contentsOf: sqliteURL)
        XCTAssertEqual(sqliteData.count, expectedSize)
        XCTAssertEqual(sha256Hex(sqliteData), expectedSHA)

        let counts = try XCTUnwrap(json["recordCounts"] as? [String: Int])
        XCTAssertEqual(counts["ecoline_v1_models"], 136)
        XCTAssertEqual(counts["screw_v1_models"], 90)
        XCTAssertEqual(counts["copeland_v1_models"], 1)
        XCTAssertEqual(counts["dorin_v1_models"], 32)
        XCTAssertEqual(counts["frascold_v1_models"], 2)
        XCTAssertEqual(counts["rating_grid_points"], 364)
    }

    func testLoadVerifiedMultiBrandJSONCatalogsAndApprovals() throws {
        let dir = try verifiedDirectoryURL()
        let loader = VerifiedCatalogJSONLoader()
        let bitzerBundle = try loader.loadBundle(fromVerifiedDirectory: dir)

        let copelandData = try Data(contentsOf: dir.appendingPathComponent("copeland_stream_verified_v1.json"))
        let dorinData = try Data(contentsOf: dir.appendingPathComponent("dorin_h_series_verified_v1.json"))
        let frascoldData = try Data(contentsOf: dir.appendingPathComponent("frascold_recip_verified_v1.json"))

        let copelandRecords = try loader.loadVerifiedBrandCatalog(from: copelandData)
        let dorinRecords = try loader.loadVerifiedBrandCatalog(from: dorinData)
        let frascoldRecords = try loader.loadVerifiedBrandCatalog(from: frascoldData)

        XCTAssertEqual(copelandRecords.count, 1)
        XCTAssertEqual(copelandRecords[0].model, "4MK-35")
        XCTAssertEqual(copelandRecords[0].manufacturer, .copeland)
        XCTAssertEqual(copelandRecords[0].displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0, 99.4, accuracy: 1e-6)
        XCTAssertEqual(copelandRecords[0].maxOperatingCurrent?.value(in: .ampere) ?? 0.0, 61.1, accuracy: 1e-6)

        XCTAssertEqual(dorinRecords.count, 32)
        let h101 = try XCTUnwrap(dorinRecords.first { $0.model == "H101CC" })
        XCTAssertEqual(h101.manufacturer, .dorin)
        XCTAssertEqual(h101.displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0, 5.37, accuracy: 1e-6)

        XCTAssertEqual(frascoldRecords.count, 2)
        let q4 = try XCTUnwrap(frascoldRecords.first { $0.model == "Q4-25.1Y" })
        XCTAssertEqual(q4.manufacturer, .frascold)
        XCTAssertEqual(q4.displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0, 24.7, accuracy: 1e-6)

        let allRecords = bitzerBundle.ecolineV1Compressors + bitzerBundle.screwV1Compressors + copelandRecords + dorinRecords + frascoldRecords
        let service = CompressorCatalogQueryService(
            records: allRecords,
            excludedOutOfScopeCount: bitzerBundle.ecolineOutOfScopeExcluded + bitzerBundle.screwOutOfScopeExcluded
        )
        XCTAssertEqual(service.records.count, 261)
        XCTAssertEqual(service.query(CompressorCatalogFilter(manufacturers: [.dorin])).count, 32)
        XCTAssertEqual(service.query(CompressorCatalogFilter(manufacturers: [.frascold])).count, 2)
        XCTAssertEqual(service.query(CompressorCatalogFilter(manufacturers: [.copeland])).count, 1)

        let approvalsURL = dir.appendingPathComponent("compressor_series_approvals_v1.json")
        let approvals = try CompressorSeriesApprovalsLoader(fileURL: approvalsURL)
        let tEvap = try Temperature.celsius(-10.0)
        let tCond = try Temperature.celsius(40.0)

        if case .approvedEnvelopeUnverified = approvals.check(manufacturer: .dorin, series: "H_SERIES", refrigerantCode: "R449A", tEvap: tEvap, tCond: tCond) {
            // Expected
        } else {
            XCTFail("Expected Dorin H_SERIES to be approved (unverified envelope) for R449A")
        }
        if case .unsupportedRefrigerant = approvals.check(manufacturer: .dorin, series: "H_SERIES", refrigerantCode: "R717", tEvap: tEvap, tCond: tCond) {
            // Expected
        } else {
            XCTFail("Expected Dorin H_SERIES to reject R717")
        }
        if case .approvedEnvelopeUnverified = approvals.check(manufacturer: .frascold, series: "Q_STANDARD", refrigerantCode: "R404A", tEvap: tEvap, tCond: tCond) {
            // Expected
        } else {
            XCTFail("Expected Frascold Q_STANDARD to be approved (unverified envelope) for R404A")
        }
        if case .approvedVerifiedBounds = approvals.check(manufacturer: .copeland, series: "STREAM_4M", refrigerantCode: "R134a", tEvap: tEvap, tCond: tCond) {
            // Expected
        } else {
            XCTFail("Expected Copeland STREAM_4M to be approved with verified bounds for R134a at -10/+40 C")
        }
    }

    private func sha256Hex(_ data: Data) -> String {
        let k: [UInt32] = [
            0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
            0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
            0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
            0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
            0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
            0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
            0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
            0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
        ]
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var bytes = [UInt8](data)
        let bitLen = UInt64(bytes.count) * 8
        bytes.append(0x80)
        while bytes.count % 64 != 56 { bytes.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) {
            bytes.append(UInt8((bitLen >> shift) & 0xff))
        }
        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
        for chunkStart in stride(from: 0, to: bytes.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 64)
            for i in 0..<16 {
                let j = chunkStart + i * 4
                w[i] = (UInt32(bytes[j]) << 24) | (UInt32(bytes[j + 1]) << 16) | (UInt32(bytes[j + 2]) << 8) | UInt32(bytes[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var (a, b, c, d, e, f, g, hh) = (h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7])
            for i in 0..<64 {
                let S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ ((~e) & g)
                let temp1 = hh &+ S1 &+ ch &+ k[i] &+ w[i]
                let S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let temp2 = S0 &+ maj
                hh = g; g = f; f = e; e = d &+ temp1
                d = c; c = b; b = a; a = temp1 &+ temp2
            }
            h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d
            h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= hh
        }
        return h.map { String(format: "%08x", $0) }.joined()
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
