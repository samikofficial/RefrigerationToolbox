import CalculationCore
import CoreUnits
import XCTest

final class CoolingTowerApproachEstimatorTests: XCTestCase {

    func testStandardTowerAndTightApproachWarning() throws {
        let estimator = CoolingTowerApproachEstimator()

        // 30 °C DB, 50% RH -> T_wb ≈ 22.0 °C
        let ok = estimator.estimate(
            input: CoolingTowerInput(
                ambientDryBulbTemp: try .celsius(30.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                waterInletTemp: try .celsius(35.0),
                waterOutletTemp: try .celsius(29.0),
                waterMassFlow: try MassFlow(value: 2.0, unit: .kgPerSecond),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(ok.status, .valid)
        let out = try XCTUnwrap(ok.output)
        XCTAssertEqual(out.coolingRange.value(in: .kelvinDelta), 6.0, accuracy: 1e-6)
        XCTAssertEqual(out.heatRejection.value(in: .kilowatt), 2.0 * 4.186 * 6.0, accuracy: 1e-5)
        XCTAssertGreaterThan(out.approach.value(in: .kelvinDelta), 3.0)
        XCTAssertTrue(ok.trace.sources.contains { $0.sourceId == "ashrae-cooling-tower-ch40" })

        // T_out = 24.0 °C -> approach ~2.0 ΔK (< 3.0 ΔK) warning
        let tight = estimator.estimate(
            input: CoolingTowerInput(
                ambientDryBulbTemp: try .celsius(30.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                waterInletTemp: try .celsius(30.0),
                waterOutletTemp: try .celsius(24.0),
                waterMassFlow: try MassFlow(value: 2.0, unit: .kgPerSecond),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(tight.status, .warning)
        XCTAssertTrue(tight.warnings.contains { $0.code == "CT_TIGHT_APPROACH" })
    }

    func testBlockedOutletBelowWetBulbAndInvalidRange() throws {
        let estimator = CoolingTowerApproachEstimator()

        let belowWB = estimator.estimate(
            input: CoolingTowerInput(
                ambientDryBulbTemp: try .celsius(30.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                waterInletTemp: try .celsius(25.0),
                waterOutletTemp: try .celsius(20.0),
                waterMassFlow: try MassFlow(value: 2.0, unit: .kgPerSecond),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(belowWB.status, .blocked)
        XCTAssertNil(belowWB.output)
        XCTAssertTrue(belowWB.blockers.contains { $0.code == "CT_OUTLET_BELOW_WET_BULB" })

        let badRange = estimator.estimate(
            input: CoolingTowerInput(
                ambientDryBulbTemp: try .celsius(30.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                waterInletTemp: try .celsius(28.0),
                waterOutletTemp: try .celsius(32.0),
                waterMassFlow: try MassFlow(value: 0.0, unit: .kgPerSecond),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(badRange.status, .blocked)
        XCTAssertNil(badRange.output)
        XCTAssertTrue(badRange.blockers.contains { $0.code == "CT_INVALID_RANGE" })
        XCTAssertTrue(badRange.blockers.contains { $0.code == "CT_INVALID_MASS_FLOW" })
    }
}
