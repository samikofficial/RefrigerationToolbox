import CalculationCore
import CoreUnits
import XCTest

final class MoistureCondensationCheckerTests: XCTestCase {

    func testSafeLowMarginAndCondensingStates() throws {
        let checker = MoistureCondensationChecker()

        // At 20 °C, 50% RH, T_dew ≈ 9.27 °C
        let safe = checker.check(
            input: MoistureCondensationInput(
                ambientDryBulbTemp: try .celsius(20.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                surfaceTemp: try .celsius(15.0)
            )
        )
        XCTAssertEqual(safe.status, .valid)
        XCTAssertEqual(safe.output?.isCondensing, false)
        XCTAssertEqual(safe.output?.isFrosting, false)
        XCTAssertGreaterThan(try XCTUnwrap(safe.output?.marginAboveDewPoint.value(in: .kelvinDelta)), 5.0)
        XCTAssertTrue(safe.trace.sources.contains { $0.sourceId == "ashrae-condensation-margin-ch1" })

        // Margin ~1.23 ΔK (< 2 ΔK) -> warning, not condensing
        let lowMargin = checker.check(
            input: MoistureCondensationInput(
                ambientDryBulbTemp: try .celsius(20.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                surfaceTemp: try .celsius(10.5)
            )
        )
        XCTAssertEqual(lowMargin.status, .warning)
        XCTAssertEqual(lowMargin.output?.isCondensing, false)
        XCTAssertTrue(lowMargin.warnings.contains { $0.code == "COND_LOW_MARGIN" })

        // Surface <= dew point & <= 0 °C -> condensing + frosting
        let frost = checker.check(
            input: MoistureCondensationInput(
                ambientDryBulbTemp: try .celsius(20.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                surfaceTemp: try .celsius(-2.0)
            )
        )
        XCTAssertEqual(frost.status, .warning)
        XCTAssertEqual(frost.output?.isCondensing, true)
        XCTAssertEqual(frost.output?.isFrosting, true)
    }

    func testPropagatesBlockedResultFromPsychrometrics() throws {
        let checker = MoistureCondensationChecker()
        let blocked = checker.check(
            input: MoistureCondensationInput(
                ambientDryBulbTemp: try .celsius(20.0),
                ambientRelativeHumidity: try Percentage(percent: 0.0),
                surfaceTemp: try .celsius(10.0)
            )
        )
        XCTAssertEqual(blocked.status, .blocked)
        XCTAssertNil(blocked.output)
        XCTAssertFalse(blocked.blockers.isEmpty)
    }
}
