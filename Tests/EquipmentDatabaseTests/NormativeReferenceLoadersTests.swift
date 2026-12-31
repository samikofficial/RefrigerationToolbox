import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class NormativeReferenceLoadersTests: XCTestCase {

    private var verifiedDirURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // EquipmentDatabaseTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    func testLoadsPUE7CopperCables() throws {
        let ds = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: verifiedDirURL.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        XCTAssertEqual(ds.cables.count, 12)
        XCTAssertEqual(ds.header.verificationStatus, "pending_pdf_verification")
        XCTAssertEqual(ds.copperResistivity20C.value(in: .ohmSquareMillimeterPerMeter), 0.017241, accuracy: 1e-6)
        let first = try XCTUnwrap(ds.cables.first)
        XCTAssertEqual(first.crossSection.value(in: .squareMillimeter), 1.5, accuracy: 1e-6)
        XCTAssertEqual(first.maxContinuousCurrent.value(in: .ampere), 19.0, accuracy: 1e-6)
    }

    func testLoadsRFClimateStations() throws {
        let ds = try NormativeReferenceLoaders.loadRFClimateStations(
            from: verifiedDirURL.appendingPathComponent("rf_sp131_climate_stations_v1.json")
        )
        XCTAssertEqual(ds.stations.count, 10)
        XCTAssertEqual(ds.header.verificationStatus, "pending_pdf_verification")
        let msk = try XCTUnwrap(ds.stations.first { $0.cityEN == "Moscow" })
        XCTAssertEqual(msk.tExt098.value(in: .celsius), 26.0, accuracy: 1e-6)
        XCTAssertEqual(msk.tHottestMonthMeanMax.value(in: .celsius), 24.5, accuracy: 1e-6)
    }

    func testLoadsFoodThermalProperties() throws {
        let ds = try NormativeReferenceLoaders.loadFoodThermalProperties(
            from: verifiedDirURL.appendingPathComponent("food_thermal_properties_v1.json")
        )
        XCTAssertEqual(ds.products.count, 7)
        XCTAssertNil(ds.products.first { $0.productId.localizedCaseInsensitiveContains("pork") })
        XCTAssertEqual(ds.header.verificationStatus, "pending_pdf_verification")
        let beef = try XCTUnwrap(ds.products.first { $0.productId == "beef_lean" })
        XCTAssertEqual(beef.cryoscopicTemp.value(in: .celsius), -1.7, accuracy: 1e-6)
        XCTAssertEqual(beef.cpAboveFreezing.value(in: .kilojoulePerKgK), 3.23, accuracy: 1e-6)
        XCTAssertEqual(beef.latentHeat.value(in: .kilojoulePerKg), 248.0, accuracy: 1e-6)
        XCTAssertEqual(beef.waterFraction.percent, 74.5, accuracy: 1e-6)
    }

    func testLoadsRMRSMarineLimits() throws {
        let ds = try NormativeReferenceLoaders.loadRMRSMarineLimits(
            from: verifiedDirURL.appendingPathComponent("rmrs_marine_limits_v1.json")
        )
        XCTAssertEqual(ds.header.verificationStatus, "pending_pdf_verification")
        XCTAssertEqual(ds.rollStatic.value(in: .degree), 15.0, accuracy: 1e-6)
        XCTAssertEqual(ds.rollDynamic.value(in: .degree), 22.5, accuracy: 1e-6)
        XCTAssertEqual(ds.trimStatic.value(in: .degree), 5.0, accuracy: 1e-6)
        XCTAssertEqual(ds.trimDynamic.value(in: .degree), 7.5, accuracy: 1e-6)
        XCTAssertEqual(ds.seawaterStandardTemp.value(in: .celsius), 32.0, accuracy: 1e-6)
        XCTAssertEqual(ds.seawaterTropicalTemp.value(in: .celsius), 35.0, accuracy: 1e-6)
        XCTAssertEqual(ds.minStandbyCompressors, 1)
    }
}
