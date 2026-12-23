import CalculationCore
import CoreUnits
import XCTest

final class ThermalExpansionVolumeEstimatorTests: XCTestCase {

    func testClosedLoopExpansionVesselSizing() throws {
        let estimator = ThermalExpansionVolumeEstimator()
        // V_sys = 1000 L, rho_cold = 1040, rho_hot = 1020 -> rel = 0.0196078, V_exp = 19.6078 L
        // P_min = 2.0 bar(a), P_max = 4.0 bar(a) -> acceptance = 0.5, V_min = 39.2157 L
        let res = estimator.estimate(
            input: ThermalExpansionInput(
                systemVolume: try Volume(value: 1000.0, unit: .liter),
                densityAtColdTemp: try Density(value: 1040.0, unit: .kgPerCubicMeter),
                densityAtHotTemp: try Density(value: 1020.0, unit: .kgPerCubicMeter),
                minOperatingPressure: try AbsolutePressure(value: 2.0, unit: .bar),
                maxOperatingPressure: try AbsolutePressure(value: 4.0, unit: .bar)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.expansionVolume.value(in: .liter), 1000.0 * (1040.0 / 1020.0 - 1.0), accuracy: 1e-4)
        XCTAssertEqual(out.acceptanceFactor.rawRatio, 0.5, accuracy: 1e-6)
        XCTAssertEqual(out.minimumVesselVolume.value(in: .liter), out.expansionVolume.value(in: .liter) / 0.5, accuracy: 1e-4)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "en-12828-din-4807-expansion-vessel" })
    }

    func testBlockedInvalidPressureAndDensityOrder() throws {
        let estimator = ThermalExpansionVolumeEstimator()
        let bad = estimator.estimate(
            input: ThermalExpansionInput(
                systemVolume: try Volume(value: 500.0, unit: .liter),
                densityAtColdTemp: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                densityAtHotTemp: try Density(value: 1020.0, unit: .kgPerCubicMeter),
                minOperatingPressure: try AbsolutePressure(value: 4.0, unit: .bar),
                maxOperatingPressure: try AbsolutePressure(value: 3.0, unit: .bar)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "TE_INVALID_DENSITY_ORDER" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "TE_INVALID_PRESSURE_RANGE" })
    }
}
