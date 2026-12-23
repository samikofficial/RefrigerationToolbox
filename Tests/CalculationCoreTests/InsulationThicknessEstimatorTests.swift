import CalculationCore
import CoreUnits
import XCTest

final class InsulationThicknessEstimatorTests: XCTestCase {

    func testAntiCondensationThicknessAndNoInsulationCase() throws {
        let estimator = InsulationThicknessEstimator()

        // Ambient 25 °C, 75 % RH (T_dew ~ 20.26 °C), cold surface -10 °C, PIR k=0.025 W/mK, h_out=8 W/m²K
        let res = estimator.estimate(
            input: InsulationThicknessInput(
                mode: .detailed,
                ambientTemp: try Temperature.celsius(25.0),
                ambientRelativeHumidity: try Percentage(percent: 75.0),
                coldSurfaceTemp: try Temperature.celsius(-10.0),
                thermalConductivity: try ThermalConductivity(value: 0.025, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(8.0)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertGreaterThan(out.dewPointTemp.value(in: .celsius), 19.5)
        XCTAssertLessThan(out.dewPointTemp.value(in: .celsius), 21.0)
        // L_min = (0.025 / 8.0) * (20.26 - (-10)) / (25 - 20.26) ~ 0.020 m (20 mm)
        let mm = out.minimumThickness.value(in: .millimeter)
        XCTAssertGreaterThan(mm, 18.0)
        XCTAssertLessThan(mm, 22.0)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "iso-12241-anti-condensation" })

        // Cold surface warmer than dew point -> L_min = 0 mm
        let warmRes = estimator.estimate(
            input: InsulationThicknessInput(
                ambientTemp: try Temperature.celsius(25.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                coldSurfaceTemp: try Temperature.celsius(18.0),
                thermalConductivity: try ThermalConductivity(value: 0.025, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(8.0)
            )
        )
        XCTAssertTrue(warmRes.isValid)
        XCTAssertEqual(warmRes.output?.minimumThickness.value(in: .millimeter) ?? -1.0, 0.0, accuracy: 1e-9)
    }

    func testBlocksSaturated100PctRHAndInvalidInputs() throws {
        let estimator = InsulationThicknessEstimator()

        let sat = estimator.estimate(
            input: InsulationThicknessInput(
                ambientTemp: try Temperature.celsius(25.0),
                ambientRelativeHumidity: try Percentage(percent: 100.0),
                coldSurfaceTemp: try Temperature.celsius(2.0),
                thermalConductivity: try ThermalConductivity(value: 0.025, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(8.0)
            )
        )
        XCTAssertEqual(sat.status, .blocked)
        XCTAssertNil(sat.output)
        XCTAssertTrue(sat.blockers.contains { $0.code == "INSUL_NO_FINITE_THICKNESS" })

        let badK = estimator.estimate(
            input: InsulationThicknessInput(
                ambientTemp: try Temperature.celsius(25.0),
                ambientRelativeHumidity: try Percentage(percent: 60.0),
                coldSurfaceTemp: try Temperature.celsius(2.0),
                thermalConductivity: try ThermalConductivity(value: 0.0, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(8.0)
            )
        )
        XCTAssertEqual(badK.status, .blocked)
        XCTAssertTrue(badK.blockers.contains { $0.code == "INSUL_NON_POSITIVE_K" })
    }
}
