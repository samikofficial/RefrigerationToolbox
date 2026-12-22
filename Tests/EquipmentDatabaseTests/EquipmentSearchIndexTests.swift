import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class EquipmentSearchIndexTests: XCTestCase {

    private func verifiedDir() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadFullIndex() throws -> EquipmentSearchIndex {
        let dir = verifiedDir()
        let bundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: dir)
        let fluids = try SecondaryFluidCatalogLoader(
            jsonData: try Data(contentsOf: dir.appendingPathComponent("secondary_fluids_coolprop_v1.json"))
        )
        let climate = try NormativeReferenceLoaders.loadRFClimateStations(
            from: dir.appendingPathComponent("rf_sp131_climate_stations_v1.json")
        )
        let foods = try NormativeReferenceLoaders.loadFoodThermalProperties(
            from: dir.appendingPathComponent("food_thermal_properties_v1.json")
        )
        let cables = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: dir.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        return EquipmentSearchIndex(
            compressors: bundle.ecolineV1Compressors + bundle.screwV1Compressors,
            secondaryFluids: fluids.tables,
            climateStations: climate,
            foodProducts: foods,
            pue7Cables: cables
        )
    }

    func testLoadsAllVerifiedDatasetsAndSearchesRUENUnder50ms() throws {
        let index = try loadFullIndex()
        XCTAssertEqual(index.count(in: .compressor), 226)
        XCTAssertEqual(index.count(in: .secondaryFluid), 9)
        XCTAssertEqual(index.count(in: .climateStation), 10)
        XCTAssertEqual(index.count(in: .foodProduct), 8)
        XCTAssertEqual(index.count(in: .copperCable), 12)

        let start = Date()
        let bitzerHits = index.search(query: "4FDC", categories: [.compressor])
        let krasnodarHits = index.search(query: "Краснодар", categories: [.climateStation])
        let megHits = index.search(query: "MEG", categories: [.secondaryFluid])
        let beefHits = index.search(query: "beef", categories: [.foodProduct])
        let cableHits = index.search(query: "16", categories: [.copperCable])
        let elapsedMs = Date().timeIntervalSince(start) * 1000.0

        XCTAssertFalse(bitzerHits.isEmpty)
        XCTAssertEqual(bitzerHits.first?.sourceId, "bitzer-kp-101-rus")
        XCTAssertEqual(krasnodarHits.count, 1)
        XCTAssertEqual(krasnodarHits.first?.verificationStatus, "pending_pdf_verification")
        XCTAssertEqual(megHits.count, 4)
        XCTAssertEqual(megHits.first?.sourceId, "coolprop-8.1.0-incomp")
        XCTAssertEqual(beefHits.count, 1)
        XCTAssertEqual(beefHits.first?.id, "beef_lean")
        XCTAssertFalse(cableHits.isEmpty)
        XCTAssertTrue(cableHits.contains { $0.title.contains("16 mm²") })
        XCTAssertLessThan(elapsedMs, 50.0, "Search exceeded 50 ms budget: \(elapsedMs) ms")
    }

    func testDeterministicOrderingAndLimit() throws {
        let index = try loadFullIndex()
        let a = index.search(query: "R", limit: 10)
        let b = index.search(query: "R", limit: 10)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.count, 10)
    }
}
