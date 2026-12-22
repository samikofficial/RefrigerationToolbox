import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class SecondaryFluidCatalogLoaderTests: XCTestCase {

    private func secondaryFluidsURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // EquipmentDatabaseTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified/secondary_fluids_coolprop_v1.json")
    }

    func testLoadsAllNineFluidsAndTotal105Points() throws {
        let loader = try SecondaryFluidCatalogLoader(fileURL: secondaryFluidsURL())
        XCTAssertEqual(loader.coolpropVersion, "8.1.0")
        XCTAssertEqual(loader.backend, "INCOMP")
        XCTAssertEqual(loader.tables.count, 9)
        XCTAssertEqual(loader.tables.reduce(0) { $0 + $1.points.count }, 105)
    }

    func testExactNodeRecoveryAndLinearInterpolationWithMonotonicViscosity() throws {
        let loader = try SecondaryFluidCatalogLoader(fileURL: secondaryFluidsURL())

        // Exact node recovery for Water (first point 275.16 K)
        let waterPt = try loader.evaluate(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            temperature: try Temperature.kelvin(275.16)
        )
        XCTAssertEqual(waterPt.density.value(in: .kgPerCubicMeter), 999.9433, accuracy: 1e-3)
        XCTAssertEqual(waterPt.specificHeatCapacity.value(in: .joulePerKgK), 4212.9949, accuracy: 1e-2)
        XCTAssertEqual(waterPt.provenance.sourceId, "coolprop-8.1.0-incomp")

        // Interior interpolation for MEG 30% between 0 °C and +10 °C: viscosity decreases with temperature
        let megCold = try loader.evaluate(
            fluidKind: .meg,
            concentration: try Percentage(percent: 30.0),
            temperature: try Temperature.celsius(-5.0)
        )
        let megMid = try loader.evaluate(
            fluidKind: .meg,
            concentration: try Percentage(percent: 30.0),
            temperature: try Temperature.celsius(0.0)
        )
        let megWarm = try loader.evaluate(
            fluidKind: .meg,
            concentration: try Percentage(percent: 30.0),
            temperature: try Temperature.celsius(5.0)
        )
        XCTAssertGreaterThan(megCold.dynamicViscosity.value(in: .pascalSecond), megMid.dynamicViscosity.value(in: .pascalSecond))
        XCTAssertGreaterThan(megMid.dynamicViscosity.value(in: .pascalSecond), megWarm.dynamicViscosity.value(in: .pascalSecond))

        // MEG != MPG at identical concentration & temperature (zero substitution)
        let mpgMid = try loader.evaluate(
            fluidKind: .mpg,
            concentration: try Percentage(percent: 30.0),
            temperature: try Temperature.celsius(0.0)
        )
        XCTAssertNotEqual(
            megMid.dynamicViscosity.value(in: .pascalSecond),
            mpgMid.dynamicViscosity.value(in: .pascalSecond)
        )
        XCTAssertLessThan(megMid.freezeTemp.value(in: .celsius), mpgMid.freezeTemp.value(in: .celsius))
    }

    func testRejectsUnknownConcentrationAndOutOfRangeTemperature() throws {
        let loader = try SecondaryFluidCatalogLoader(fileURL: secondaryFluidsURL())

        // Unknown concentration (MEG 25% is not in the verified grid)
        XCTAssertThrowsError(
            try loader.evaluate(
                fluidKind: .meg,
                concentration: try Percentage(percent: 25.0),
                temperature: try Temperature.celsius(0.0)
            )
        ) { error in
            guard case EquipmentDatabaseError.envelopeMismatch = error else {
                return XCTFail("Expected envelopeMismatch, got \(error)")
            }
        }

        // Water below min grid temperature (275.16 K / ~2.01 °C)
        XCTAssertThrowsError(
            try loader.evaluate(
                fluidKind: .water,
                concentration: try Percentage(percent: 0.0),
                temperature: try Temperature.celsius(-1.0)
            )
        ) { error in
            guard case EquipmentDatabaseError.invalidRecord = error else {
                return XCTFail("Expected invalidRecord out-of-range error, got \(error)")
            }
        }

        // MEG 50% above max grid temperature (313.15 K / 40 °C)
        XCTAssertThrowsError(
            try loader.evaluate(
                fluidKind: .meg,
                concentration: try Percentage(percent: 50.0),
                temperature: try Temperature.celsius(50.0)
            )
        ) { error in
            guard case EquipmentDatabaseError.invalidRecord = error else {
                return XCTFail("Expected invalidRecord out-of-range error, got \(error)")
            }
        }
    }
}
