import CalculationCore
import CoreUnits
import XCTest

final class DefrostEnergyEstimatorTests: XCTestCase {

    func testElectricAndHotGasDefrostCalculations() throws {
        let estimator = DefrostEnergyEstimator()

        // 4 cycles * 30 min = 2.0 h/day, 6.0 kW, drainLoss = 0.20
        // E_daily = 12.0 kWh/day, Q_room = 12 * 3600 * 0.8 = 34560 kJ/day, Q_avg = 9.6 / 24 = 0.4 kW
        let elecRes = estimator.estimate(
            input: DefrostEnergyInput(
                mode: .detailed,
                method: .electric,
                defrostPower: try ElectricalPower.kW(6.0),
                cyclesPerDay: 4,
                cycleDuration: try TimeDuration(value: 30.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.20)
            )
        )
        XCTAssertTrue(elecRes.isValid)
        let elecOut = try XCTUnwrap(elecRes.output)
        XCTAssertEqual(elecOut.totalDailyDuration.value(in: .hour), 2.0, accuracy: 1e-9)
        XCTAssertEqual(elecOut.dailyElectricalEnergy.value(in: .kilowattHour), 12.0, accuracy: 1e-9)
        XCTAssertEqual(elecOut.dailyHeatAddedToRoom.value(in: .kilojoule), 34_560.0, accuracy: 1e-6)
        XCTAssertEqual(elecOut.equivalentAverageCoolingLoad.value(in: .kilowatt), 0.4, accuracy: 1e-9)
        XCTAssertTrue(elecRes.trace.sources.contains { $0.sourceId == "ashrae-defrost-load-method" })

        // Hot-gas with zero drain loss
        let hgRes = estimator.estimate(
            input: DefrostEnergyInput(
                method: .hotGas,
                defrostPower: try ElectricalPower.kW(8.0),
                cyclesPerDay: 3,
                cycleDuration: try TimeDuration(value: 20.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.0)
            )
        )
        XCTAssertTrue(hgRes.isValid)
        let hgOut = try XCTUnwrap(hgRes.output)
        XCTAssertEqual(hgOut.totalDailyDuration.value(in: .hour), 1.0, accuracy: 1e-9)
        XCTAssertEqual(hgOut.equivalentAverageCoolingLoad.value(in: .kilowatt), 8.0 / 24.0, accuracy: 1e-9)
    }

    func testBlocksInvalidDurationDrainLossPowerAndCycles() throws {
        let estimator = DefrostEnergyEstimator()

        let tooLong = estimator.estimate(
            input: DefrostEnergyInput(
                method: .electric,
                defrostPower: try ElectricalPower.kW(3.0),
                cyclesPerDay: 24,
                cycleDuration: try TimeDuration(value: 60.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.1)
            )
        )
        XCTAssertEqual(tooLong.status, .blocked)
        XCTAssertTrue(tooLong.blockers.contains { $0.code == "DEFROST_DURATION_EXCEEDS_DAY" })

        let badDrain = estimator.estimate(
            input: DefrostEnergyInput(
                method: .electric,
                defrostPower: try ElectricalPower.kW(3.0),
                cyclesPerDay: 4,
                cycleDuration: try TimeDuration(value: 20.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 1.0)
            )
        )
        XCTAssertEqual(badDrain.status, .blocked)
        XCTAssertTrue(badDrain.blockers.contains { $0.code == "DEFROST_INVALID_DRAIN_LOSS" })

        let zeroPower = estimator.estimate(
            input: DefrostEnergyInput(
                method: .offCycle,
                defrostPower: try ElectricalPower.kW(0.0),
                cyclesPerDay: 4,
                cycleDuration: try TimeDuration(value: 20.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.1)
            )
        )
        XCTAssertEqual(zeroPower.status, .blocked)
        XCTAssertTrue(zeroPower.blockers.contains { $0.code == "DEFROST_NON_POSITIVE_POWER" })

        let zeroCycles = estimator.estimate(
            input: DefrostEnergyInput(
                method: .electric,
                defrostPower: try ElectricalPower.kW(3.0),
                cyclesPerDay: 0,
                cycleDuration: try TimeDuration(value: 20.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.1)
            )
        )
        XCTAssertEqual(zeroCycles.status, .blocked)
        XCTAssertTrue(zeroCycles.blockers.contains { $0.code == "DEFROST_NON_POSITIVE_CYCLES" })
    }
}
