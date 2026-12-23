import CalculationCore
import CoreUnits
import XCTest

final class OilReturnVelocityCheckerTests: XCTestCase {

    func testCompliantAndBelowMinimumOilReturnVelocity() throws {
        let checker = OilReturnVelocityChecker()

        // Vertical riser: d = 26 mm, A = 5.3093e-4 m², m_dot = 0.08 kg/s, rho = 16 kg/m³ -> v ≈ 9.42 m/s
        let ok = checker.check(
            input: OilReturnVelocityInput(
                orientation: .verticalRiser,
                massFlow: try MassFlow(value: 0.08, unit: .kgPerSecond),
                vaporDensity: try Density(value: 16.0, unit: .kgPerCubicMeter),
                innerDiameter: try Length(value: 26.0, unit: .millimeter),
                minRequiredVelocity: try Velocity(value: 8.0, unit: .metersPerSecond),
                maxRecommendedVelocity: try Velocity(value: 15.0, unit: .metersPerSecond)
            )
        )
        XCTAssertEqual(ok.status, .valid)
        let out = try XCTUnwrap(ok.output)
        XCTAssertEqual(out.vaporVelocity.value(in: .metersPerSecond), 9.417, accuracy: 0.02)
        XCTAssertTrue(out.meetsOilReturnCriterion)
        XCTAssertEqual(out.exceedsMaxVelocity, false)
        XCTAssertTrue(ok.trace.sources.contains { $0.sourceId == "ashrae-refrigeration-ch2-oil-return" })

        // Oversized riser -> velocity below minimum -> warning
        let slow = checker.check(
            input: OilReturnVelocityInput(
                orientation: .verticalRiser,
                massFlow: try MassFlow(value: 0.08, unit: .kgPerSecond),
                vaporDensity: try Density(value: 16.0, unit: .kgPerCubicMeter),
                innerDiameter: try Length(value: 40.0, unit: .millimeter),
                minRequiredVelocity: try Velocity(value: 8.0, unit: .metersPerSecond)
            )
        )
        XCTAssertEqual(slow.status, .warning)
        XCTAssertEqual(slow.output?.meetsOilReturnCriterion, false)
        XCTAssertTrue(slow.warnings.contains { $0.code == "OR_VELOCITY_BELOW_MIN" })
    }

    func testBlockedNonPositiveInputsAndInvalidMaxVelocity() throws {
        // Type-level guard: Density rejects non-positive values
        XCTAssertThrowsError(try Density(value: 0.0, unit: .kgPerCubicMeter))

        let checker = OilReturnVelocityChecker()
        let bad = checker.check(
            input: OilReturnVelocityInput(
                orientation: .horizontal,
                massFlow: try MassFlow(value: 0.0, unit: .kgPerSecond),
                vaporDensity: try Density(value: 16.0, unit: .kgPerCubicMeter),
                innerDiameter: try Length(value: 20.0, unit: .millimeter),
                minRequiredVelocity: try Velocity(value: 8.0, unit: .metersPerSecond),
                maxRecommendedVelocity: try Velocity(value: 6.0, unit: .metersPerSecond)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "OR_INVALID_MASS_FLOW" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "OR_INVALID_MAX_VELOCITY" })
    }
}
