import CalculationCore
import CoreUnits
import XCTest

final class ColdRoomPullDownTimeEstimatorTests: XCTestCase {

    func testValidSensiblePullDownDuration() throws {
        let estimator = ColdRoomPullDownTimeEstimator()
        // m = 1000 kg, cp = 3.6 kJ/(kg·K), dT = 20 K -> E = 72_000 kJ
        // Q_evap = 12 kW, Q_base = 2 kW -> Q_net = 10 kW -> t = 7200 s = 2.0 h
        let res = estimator.estimate(
            input: ColdRoomPullDownInput(
                productMass: try Mass.kg(1000.0),
                productSpecificHeat: try SpecificHeatCapacity(value: 3.6, unit: .kilojoulePerKgK),
                initialTemp: try .celsius(20.0),
                targetTemp: try .celsius(0.0),
                evaporatorCapacity: try ThermalPower.kW(12.0),
                baseHeatLoad: try ThermalPower.kW(2.0)
            )
        )
        XCTAssertEqual(res.status, .valid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.netCoolingPower.value(in: .kilowatt), 10.0, accuracy: 1e-6)
        XCTAssertEqual(out.specificSensibleEnergy.value(in: .kilojoulePerKg), 72.0, accuracy: 1e-6)
        XCTAssertEqual(out.temperatureDrop.value(in: .kelvinDelta), 20.0, accuracy: 1e-6)
        XCTAssertEqual(out.pullDownDuration.value(in: .hour), 2.0, accuracy: 1e-6)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-refrigeration-ch24-pulldown" })
    }

    func testBlockedInsufficientCapacityAndInvalidTempDrop() throws {
        let estimator = ColdRoomPullDownTimeEstimator()
        let bad = estimator.estimate(
            input: ColdRoomPullDownInput(
                productMass: try Mass.kg(500.0),
                productSpecificHeat: try SpecificHeatCapacity(value: 3.5, unit: .kilojoulePerKgK),
                initialTemp: try .celsius(0.0),
                targetTemp: try .celsius(5.0),
                evaporatorCapacity: try ThermalPower.kW(3.0),
                baseHeatLoad: try ThermalPower.kW(3.5)
            )
        )
        XCTAssertEqual(bad.status, .blocked)
        XCTAssertNil(bad.output)
        XCTAssertTrue(bad.blockers.contains { $0.code == "PD_INVALID_TEMP_DROP" })
        XCTAssertTrue(bad.blockers.contains { $0.code == "PD_INSUFFICIENT_COOLING_CAPACITY" })
    }
}
