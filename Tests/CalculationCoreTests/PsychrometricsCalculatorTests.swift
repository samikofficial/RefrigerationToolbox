import CalculationCore
import CoreUnits
import XCTest

final class PsychrometricsCalculatorTests: XCTestCase {

    func testASHRAEStandardPoint20C50PercentRH() throws {
        let calc = PsychrometricsCalculator()
        let res = calc.calculate(
            input: PsychrometricsInput(
                mode: .detailed,
                dryBulbTemp: try .celsius(20.0),
                relativeHumidity: try Percentage(percent: 50.0),
                atmosphericReference: .standardSeaLevel
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)

        // ASHRAE Handbook — Fundamentals Ch. 1 reference values at 20 °C, 50% RH, 101.325 kPa
        XCTAssertEqual(out.dewPointTemp.value(in: .celsius), 9.27, accuracy: 0.05)
        XCTAssertEqual(out.wetBulbTemp.value(in: .celsius), 13.7, accuracy: 0.15)
        XCTAssertEqual(out.humidityRatio.rawRatio, 0.00728, accuracy: 0.0001)
        XCTAssertEqual(out.specificEnthalpy.value(in: .kilojoulePerKg), 38.6, accuracy: 0.2)
        XCTAssertEqual(out.moistAirDensity.value(in: .kgPerCubicMeter), 1.20, accuracy: 0.02)
        XCTAssertNil(out.condensationRisk)
        XCTAssertNil(out.frostRisk)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-fundamentals-ch1-psychrometrics" })
    }

    func testSubZeroColdRoomAndCondensationFrostRisk() throws {
        let calc = PsychrometricsCalculator()
        let res = calc.calculate(
            input: PsychrometricsInput(
                mode: .fast,
                dryBulbTemp: try .celsius(-20.0),
                relativeHumidity: try Percentage(percent: 85.0),
                atmosphericReference: .standardSeaLevel,
                surfaceTemp: try .celsius(-24.0)
            )
        )
        XCTAssertEqual(res.status, .warning)
        let out = try XCTUnwrap(res.output)
        XCTAssertLessThan(out.dewPointTemp.value(in: .celsius), -20.0)
        XCTAssertGreaterThan(out.dewPointTemp.value(in: .celsius), -23.0)
        XCTAssertEqual(out.condensationRisk, true)
        XCTAssertEqual(out.frostRisk, true)
        XCTAssertFalse(res.trace.assumptions.isEmpty)
        XCTAssertTrue(res.warnings.contains { $0.code == "PSY_FROST_RISK" })
    }

    func testBoundaryValidationAndTypeLevelRHGuard() throws {
        // Type-level guard: RH = 105% rejected by Percentage
        XCTAssertThrowsError(try Percentage(percent: 105.0))

        let calc = PsychrometricsCalculator()

        // RH = 0% blocked (dew point undefined)
        let zeroRH = calc.calculate(
            input: PsychrometricsInput(
                dryBulbTemp: try .celsius(20.0),
                relativeHumidity: try Percentage(percent: 0.0)
            )
        )
        XCTAssertEqual(zeroRH.status, .blocked)
        XCTAssertNil(zeroRH.output)
        XCTAssertTrue(zeroRH.blockers.contains { $0.code == "PSY_RH_OUT_OF_RANGE" })

        // Out-of-range dry-bulb temperature blocked
        let coldOut = calc.calculate(
            input: PsychrometricsInput(
                dryBulbTemp: try .celsius(-60.0),
                relativeHumidity: try Percentage(percent: 50.0)
            )
        )
        XCTAssertEqual(coldOut.status, .blocked)
        XCTAssertNil(coldOut.output)
        XCTAssertTrue(coldOut.blockers.contains { $0.code == "PSY_DRY_BULB_OUT_OF_RANGE" })
    }
}
