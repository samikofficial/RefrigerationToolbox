import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class LiquidLineFlashGasCheckerTests: XCTestCase {

    private var saturationTableURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    func testR448ASubcooledOKAndFlashGasDetection() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        let checker = LiquidLineFlashGasChecker()

        let sat40Res = M11RefrigerantPTCalculator().calculate(
            input: M11Input(
                mode: .fast,
                refrigerant: .R448A,
                operation: .pressureFromTemperature(
                    temperature: try Temperature.celsius(40.0),
                    reference: .bubblePoint,
                    atmosphericReference: .standardSeaLevel
                )
            ),
            thermo: thermo
        )
        let sat40P = try XCTUnwrap(sat40Res.output?.saturationPoint?.pressureAbs)

        // Subcooled 5 K below bubble point, small drop & rise -> no flash gas
        let okRes = checker.check(
            input: LiquidLineFlashGasInput(
                mode: .detailed,
                refrigerant: .R448A,
                condenserOutletPressure: sat40P,
                liquidTempAtValve: try Temperature.celsius(35.0),
                liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                frictionPressureDrop: try PressureDelta(value: 20.0, unit: .kilopascal),
                verticalRise: try Length(value: 3.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertTrue(okRes.isValid)
        let okOut = try XCTUnwrap(okRes.output)
        XCTAssertFalse(okOut.hasFlashGas)
        XCTAssertGreaterThan(okOut.subcoolingMarginAtValve.value(in: .kelvinDelta), 2.0)
        XCTAssertTrue(okRes.trace.sources.contains { $0.sourceId == "ashrae-liquid-line-flash-gas" })

        // Large vertical rise + friction loss with minimal subcooling -> flash gas detected
        let flashRes = checker.check(
            input: LiquidLineFlashGasInput(
                refrigerant: .R448A,
                condenserOutletPressure: sat40P,
                liquidTempAtValve: try Temperature.celsius(39.0),
                liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                frictionPressureDrop: try PressureDelta(value: 120.0, unit: .kilopascal),
                verticalRise: try Length(value: 15.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertTrue(flashRes.isValid)
        let flashOut = try XCTUnwrap(flashRes.output)
        XCTAssertTrue(flashOut.hasFlashGas)
        XCTAssertLessThanOrEqual(flashOut.subcoolingMarginAtValve.value(in: .kelvinDelta), 0.0)
        XCTAssertTrue(flashRes.warnings.contains { $0.code == "FLASH_GAS_DETECTED" })
    }

    func testBlocksNonPositiveValvePressureAndInvalidInputs() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        let checker = LiquidLineFlashGasChecker()

        let blocked = checker.check(
            input: LiquidLineFlashGasInput(
                refrigerant: .R134a,
                condenserOutletPressure: try AbsolutePressure(value: 10.0, unit: .bar),
                liquidTempAtValve: try Temperature.celsius(30.0),
                liquidDensity: try Density(value: 1100.0, unit: .kgPerCubicMeter),
                frictionPressureDrop: try PressureDelta(value: 12.0, unit: .bar),
                verticalRise: try Length(value: 5.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertEqual(blocked.status, .blocked)
        XCTAssertNil(blocked.output)
        XCTAssertTrue(blocked.blockers.contains { $0.code == "FLASH_VALVE_PRESSURE_NON_POSITIVE" })
    }
}
