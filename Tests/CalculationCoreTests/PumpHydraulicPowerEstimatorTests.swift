import CalculationCore
import CoreUnits
import XCTest

final class PumpHydraulicPowerEstimatorTests: XCTestCase {

    func testValidPumpPowerChain() throws {
        let estimator = PumpHydraulicPowerEstimator()
        // V_dot = 36 m³/h = 0.01 m³/s, dP = 200 kPa = 200_000 Pa -> P_hyd = 2000 W
        // eta_pump = 0.70 -> P_shaft = 2857.14 W; eta_motor = 0.88 -> P_elec = 3246.75 W
        let res = estimator.estimate(
            input: PumpHydraulicPowerInput(
                volumetricFlowRate: try VolumeFlow(value: 36.0, unit: .cubicMetersPerHour),
                pressureRise: try PressureDelta(value: 200.0, unit: .kilopascal),
                pumpEfficiency: try Percentage(percent: 70.0),
                motorEfficiency: try Percentage(percent: 88.0)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.hydraulicPower.value(in: .watt), 2000.0, accuracy: 1e-4)
        XCTAssertEqual(out.shaftPower.value(in: .watt), 2000.0 / 0.70, accuracy: 1e-2)
        XCTAssertEqual(out.electricalPower.value(in: .watt), 2000.0 / (0.70 * 0.88), accuracy: 1e-2)
        XCTAssertEqual(out.overallEfficiency.percent, 61.6, accuracy: 1e-6)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "iso-9906-pump-hydraulic-power" })
    }

    func testBlockedZeroFlowZeroPressureAndZeroEfficiency() throws {
        let estimator = PumpHydraulicPowerEstimator()
        let bad = estimator.estimate(
            input: PumpHydraulicPowerInput(
                volumetricFlowRate: try VolumeFlow(value: 0.0, unit: .cubicMetersPerHour),
                pressureRise: try PressureDelta(value: 0.0, unit: .kilopascal),
                pumpEfficiency: try Percentage(percent: 0.0),
                motorEfficiency: try Percentage(percent: 0.0)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "PUMP_INVALID_FLOW_RATE" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "PUMP_INVALID_PRESSURE_RISE" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "PUMP_INVALID_EFFICIENCY" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "PUMP_INVALID_MOTOR_EFFICIENCY" })
    }
}
