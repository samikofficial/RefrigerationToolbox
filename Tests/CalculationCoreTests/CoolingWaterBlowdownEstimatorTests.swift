import CalculationCore
import CoreUnits
import XCTest

final class CoolingWaterBlowdownEstimatorTests: XCTestCase {

    func testWaterMassBalanceCalculation() throws {
        // Q = 2400 kW, h_fg = 2400 kJ/kg -> m_evap = 1.0 kg/s
        // COC = 5.0 -> m_bd = 1.0 / (5 - 1) = 0.25 kg/s
        // drift = 0.05 kg/s -> m_mu = 1.30 kg/s
        let res = CoolingWaterBlowdownEstimator().estimate(
            input: CoolingWaterBlowdownInput(
                mode: .detailed,
                heatRejection: try ThermalPower.kW(2400.0),
                latentHeatOfVaporization: try Enthalpy(value: 2400.0, unit: .kilojoulePerKg),
                cyclesOfConcentration: try DimensionlessRatio(rawRatio: 5.0),
                driftLossRate: try MassFlow(value: 0.05, unit: .kgPerSecond)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.evaporationRate.value(in: .kgPerSecond), 1.0, accuracy: 1e-9)
        XCTAssertEqual(out.blowdownRate.value(in: .kgPerSecond), 0.25, accuracy: 1e-9)
        XCTAssertEqual(out.driftLossRate.value(in: .kgPerSecond), 0.05, accuracy: 1e-9)
        XCTAssertEqual(out.makeupWaterRate.value(in: .kgPerSecond), 1.30, accuracy: 1e-9)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-cooling-tower-water-balance" })
    }

    func testBlocksInvalidCOCAndNonPositiveInputs() throws {
        let estimator = CoolingWaterBlowdownEstimator()

        let badCOC = estimator.estimate(
            input: CoolingWaterBlowdownInput(
                heatRejection: try ThermalPower.kW(1000.0),
                latentHeatOfVaporization: try Enthalpy(value: 2400.0, unit: .kilojoulePerKg),
                cyclesOfConcentration: try DimensionlessRatio(rawRatio: 1.0),
                driftLossRate: try MassFlow(value: 0.0, unit: .kgPerSecond)
            )
        )
        XCTAssertEqual(badCOC.status, .blocked)
        XCTAssertNil(badCOC.output)
        XCTAssertTrue(badCOC.blockers.contains { $0.code == "CW_INVALID_COC" })

        let zeroQ = estimator.estimate(
            input: CoolingWaterBlowdownInput(
                heatRejection: try ThermalPower.kW(0.0),
                latentHeatOfVaporization: try Enthalpy(value: 2400.0, unit: .kilojoulePerKg),
                cyclesOfConcentration: try DimensionlessRatio(rawRatio: 4.0),
                driftLossRate: try MassFlow(value: 0.0, unit: .kgPerSecond)
            )
        )
        XCTAssertEqual(zeroQ.status, .blocked)
        XCTAssertTrue(zeroQ.blockers.contains { $0.code == "CW_NON_POSITIVE_HEAT" })

        let zeroHfg = estimator.estimate(
            input: CoolingWaterBlowdownInput(
                heatRejection: try ThermalPower.kW(1000.0),
                latentHeatOfVaporization: try Enthalpy(value: 0.0, unit: .kilojoulePerKg),
                cyclesOfConcentration: try DimensionlessRatio(rawRatio: 4.0),
                driftLossRate: try MassFlow(value: 0.0, unit: .kgPerSecond)
            )
        )
        XCTAssertEqual(zeroHfg.status, .blocked)
        XCTAssertTrue(zeroHfg.blockers.contains { $0.code == "CW_NON_POSITIVE_HFG" })
    }
}
