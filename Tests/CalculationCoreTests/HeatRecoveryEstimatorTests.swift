import CalculationCore
import CoreUnits
import XCTest

final class HeatRecoveryEstimatorTests: XCTestCase {

    func testValidDesuperheaterHeatRecoveryAndDHWFlow() throws {
        let estimator = HeatRecoveryEstimator()
        let res = estimator.estimate(
            input: HeatRecoveryInput(
                refrigerantMassFlow: try MassFlow(value: 0.25, unit: .kgPerSecond),
                refrigerantInletEnthalpy: try Enthalpy(value: 460.0, unit: .kilojoulePerKg),
                refrigerantOutletEnthalpy: try Enthalpy(value: 410.0, unit: .kilojoulePerKg),
                refrigerantInletTemp: try .celsius(85.0),
                recoveryEfficiency: try Percentage(percent: 80.0),
                waterInletTemp: try .celsius(15.0),
                waterOutletTemp: try .celsius(55.0),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        // Q_avail = 0.25 * 50 = 12.5 kW; Q_rec = 12.5 * 0.8 = 10.0 kW
        XCTAssertEqual(out.availableRefrigerantHeat.value(in: .kilowatt), 12.5, accuracy: 1e-6)
        XCTAssertEqual(out.recoveredThermalPower.value(in: .kilowatt), 10.0, accuracy: 1e-6)
        // m_dot_w = 10.0 / (4.186 * 40.0) = 0.05972 kg/s
        XCTAssertEqual(out.waterMassFlow.value(in: .kgPerSecond), 10.0 / (4.186 * 40.0), accuracy: 1e-5)
        XCTAssertEqual(out.hotEndApproach.value(in: .kelvinDelta), 30.0, accuracy: 1e-6)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-hvac-systems-heat-recovery" })
    }

    func testBlockedEfficiencyEnthalpyAndApproachViolation() throws {
        let estimator = HeatRecoveryEstimator()

        // Zero efficiency blocked
        let zeroEta = estimator.estimate(
            input: HeatRecoveryInput(
                refrigerantMassFlow: try MassFlow(value: 0.2, unit: .kgPerSecond),
                refrigerantInletEnthalpy: try Enthalpy(value: 460.0, unit: .kilojoulePerKg),
                refrigerantOutletEnthalpy: try Enthalpy(value: 420.0, unit: .kilojoulePerKg),
                refrigerantInletTemp: try .celsius(80.0),
                recoveryEfficiency: try Percentage(percent: 0.0),
                waterInletTemp: try .celsius(15.0),
                waterOutletTemp: try .celsius(55.0),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(zeroEta.status, .blocked)
        XCTAssertNil(zeroEta.output)
        XCTAssertTrue(zeroEta.blockers.contains { $0.code == "HR_INVALID_EFFICIENCY" })

        // h_in <= h_out & water_out >= ref_in blocked
        let bad = estimator.estimate(
            input: HeatRecoveryInput(
                refrigerantMassFlow: try MassFlow(value: 0.2, unit: .kgPerSecond),
                refrigerantInletEnthalpy: try Enthalpy(value: 400.0, unit: .kilojoulePerKg),
                refrigerantOutletEnthalpy: try Enthalpy(value: 420.0, unit: .kilojoulePerKg),
                refrigerantInletTemp: try .celsius(55.0),
                recoveryEfficiency: try Percentage(percent: 80.0),
                waterInletTemp: try .celsius(15.0),
                waterOutletTemp: try .celsius(60.0),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "HR_INVALID_ENTHALPY_DROP" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "HR_WATER_OUT_EXCEEDS_REF_IN" })
    }
}
