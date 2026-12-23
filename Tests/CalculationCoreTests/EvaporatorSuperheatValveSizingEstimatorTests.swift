import CalculationCore
import CoreUnits
import XCTest

final class EvaporatorSuperheatValveSizingEstimatorTests: XCTestCase {

    func testIEC60534LiquidKvSizing() throws {
        let estimator = EvaporatorSuperheatValveSizingEstimator()
        // m_dot = 0.1 kg/s, rho = 1000 kg/m³ -> Q = 0.36 m³/h
        // dP = 16 - 7 = 9 bar -> sqrt(1 / 9) = 1/3 -> Kv = 0.12 m³/h
        let res = estimator.estimate(
            input: EvaporatorValveSizingInput(
                massFlow: try MassFlow(value: 0.1, unit: .kgPerSecond),
                liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                inletPressure: try AbsolutePressure(value: 16.0, unit: .bar),
                outletPressure: try AbsolutePressure(value: 7.0, unit: .bar)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.pressureDrop.value(in: .bar), 9.0, accuracy: 1e-6)
        XCTAssertEqual(out.volumetricFlow.value(in: .cubicMetersPerHour), 0.36, accuracy: 1e-6)
        XCTAssertEqual(out.kv.rawValue, 0.12, accuracy: 1e-6)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "iec-60534-2-1-kv-liquid" })
    }

    func testBlockedZeroFlowAndReversedPressureDrop() throws {
        let estimator = EvaporatorSuperheatValveSizingEstimator()
        let bad = estimator.estimate(
            input: EvaporatorValveSizingInput(
                massFlow: try MassFlow(value: 0.0, unit: .kgPerSecond),
                liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                inletPressure: try AbsolutePressure(value: 6.0, unit: .bar),
                outletPressure: try AbsolutePressure(value: 8.0, unit: .bar)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "TXV_INVALID_MASS_FLOW" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "TXV_INVALID_PRESSURE_DROP" })
    }
}
