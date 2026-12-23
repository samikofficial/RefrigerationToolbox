import CalculationCore
import CoreUnits
import XCTest

final class VentilationCoolingLoadEstimatorTests: XCTestCase {

    func testWarmOutdoorAirIntoColdRoomSplitsSensibleAndLatent() throws {
        let estimator = VentilationCoolingLoadEstimator()
        let res = estimator.estimate(
            input: VentilationCoolingLoadInput(
                volumetricFlowRate: try VolumeFlow(value: 360.0, unit: .cubicMetersPerHour),
                outdoorDryBulbTemp: try .celsius(30.0),
                outdoorRelativeHumidity: try Percentage(percent: 60.0),
                roomDryBulbTemp: try .celsius(2.0),
                roomRelativeHumidity: try Percentage(percent: 85.0)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertGreaterThan(out.totalLoad.value(in: .kilowatt), 0.0)
        XCTAssertGreaterThan(out.sensibleLoad.value(in: .kilowatt), 0.0)
        XCTAssertGreaterThan(out.latentLoad.value(in: .kilowatt), 0.0)
        XCTAssertEqual(
            out.totalLoad.value(in: .kilowatt),
            out.sensibleLoad.value(in: .kilowatt) + out.latentLoad.value(in: .kilowatt),
            accuracy: 1e-6
        )
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-fundamentals-ch18-ventilation-load" })
    }

    func testBlockedZeroFlowAndPsychrometricFailure() throws {
        let estimator = VentilationCoolingLoadEstimator()
        let blockedFlow = estimator.estimate(
            input: VentilationCoolingLoadInput(
                volumetricFlowRate: try VolumeFlow(value: 0.0, unit: .cubicMetersPerHour),
                outdoorDryBulbTemp: try .celsius(30.0),
                outdoorRelativeHumidity: try Percentage(percent: 60.0),
                roomDryBulbTemp: try .celsius(2.0),
                roomRelativeHumidity: try Percentage(percent: 85.0)
            )
        )
        XCTAssertEqual(blockedFlow.status, .blocked)
        XCTAssertNil(blockedFlow.output)
        XCTAssertTrue(blockedFlow.blockers.contains { $0.code == "VENT_INVALID_FLOW_RATE" })

        let blockedPsy = estimator.estimate(
            input: VentilationCoolingLoadInput(
                volumetricFlowRate: try VolumeFlow(value: 100.0, unit: .cubicMetersPerHour),
                outdoorDryBulbTemp: try .celsius(30.0),
                outdoorRelativeHumidity: try Percentage(percent: 0.0),
                roomDryBulbTemp: try .celsius(2.0),
                roomRelativeHumidity: try Percentage(percent: 85.0)
            )
        )
        XCTAssertEqual(blockedPsy.status, .blocked)
        XCTAssertNil(blockedPsy.output)
        XCTAssertFalse(blockedPsy.blockers.isEmpty)
    }
}
