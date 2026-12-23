import CalculationCore
import CoreUnits
import XCTest

final class SubcoolerEffectivenessEstimatorTests: XCTestCase {

    func testValidSubcoolerEffectivenessAndDuty() throws {
        let estimator = SubcoolerEffectivenessEstimator()
        // T_h_in = 40 °C, T_h_out = 25 °C, T_c_in = 10 °C -> eps = 15/30 = 50%
        // Q_sub = 0.2 * 1.35 * 15 = 4.05 kW
        let res = estimator.estimate(
            input: SubcoolerEffectivenessInput(
                hotLiquidInletTemp: try .celsius(40.0),
                hotLiquidOutletTemp: try .celsius(25.0),
                coldStreamInletTemp: try .celsius(10.0),
                hotLiquidMassFlow: try MassFlow(value: 0.2, unit: .kgPerSecond),
                hotLiquidSpecificHeat: try SpecificHeatCapacity(value: 1.35, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.effectiveness.percent, 50.0, accuracy: 1e-6)
        XCTAssertEqual(out.subcoolingDuty.value(in: .kilowatt), 4.05, accuracy: 1e-6)
        XCTAssertEqual(out.hotTempDrop.value(in: .kelvinDelta), 15.0, accuracy: 1e-6)
        XCTAssertEqual(out.coldEndApproach.value(in: .kelvinDelta), 15.0, accuracy: 1e-6)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-slhx-effectiveness" })
    }

    func testBlockedSecondLawViolationsAndZeroFlow() throws {
        let estimator = SubcoolerEffectivenessEstimator()
        let bad = estimator.estimate(
            input: SubcoolerEffectivenessInput(
                hotLiquidInletTemp: try .celsius(30.0),
                hotLiquidOutletTemp: try .celsius(5.0),
                coldStreamInletTemp: try .celsius(10.0),
                hotLiquidMassFlow: try MassFlow(value: 0.0, unit: .kgPerSecond),
                hotLiquidSpecificHeat: try SpecificHeatCapacity(value: 1.35, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "SC_OUTLET_BELOW_COLD_INLET" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "SC_INVALID_MASS_FLOW" })

        let reversed = estimator.estimate(
            input: SubcoolerEffectivenessInput(
                hotLiquidInletTemp: try .celsius(20.0),
                hotLiquidOutletTemp: try .celsius(25.0),
                coldStreamInletTemp: try .celsius(25.0),
                hotLiquidMassFlow: try MassFlow(value: 0.2, unit: .kgPerSecond),
                hotLiquidSpecificHeat: try SpecificHeatCapacity(value: 1.35, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(reversed.status, .blocked)
        XCTAssertNil(reversed.output)
        XCTAssertTrue(reversed.blockers.contains { $0.code == "SC_INVALID_TEMP_SPAN" })
        XCTAssertTrue(reversed.blockers.contains { $0.code == "SC_OUTLET_ABOVE_HOT_INLET" })
    }
}
