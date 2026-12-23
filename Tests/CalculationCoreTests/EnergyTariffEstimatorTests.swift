import CalculationCore
import CoreUnits
import XCTest

final class EnergyTariffEstimatorTests: XCTestCase {

    func testThreeZoneRFTariffCalculation() throws {
        let estimator = EnergyTariffEstimator()
        let zones = [
            TariffZoneSpec(
                kind: .peak,
                label: "Peak",
                hoursPerDay: try TimeDuration(value: 6.0, unit: .hour),
                rate: try EnergyCostRate(perKWh: 9.0, currency: .rub)
            ),
            TariffZoneSpec(
                kind: .halfPeak,
                label: "Half-peak",
                hoursPerDay: try TimeDuration(value: 10.0, unit: .hour),
                rate: try EnergyCostRate(perKWh: 6.5, currency: .rub)
            ),
            TariffZoneSpec(
                kind: .night,
                label: "Night",
                hoursPerDay: try TimeDuration(value: 8.0, unit: .hour),
                rate: try EnergyCostRate(perKWh: 3.0, currency: .rub)
            )
        ]

        let res = estimator.estimate(
            input: EnergyTariffInput(
                mode: .detailed,
                scheme: .threeZonePeakHalfPeakNight,
                averageElectricalPower: try ElectricalPower.kW(10.0),
                dutyCycle: try Percentage(percent: 100.0),
                zones: zones,
                daysPerYear: 365
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.totalDailyEnergy.value(in: .kilowattHour), 240.0, accuracy: 1e-9)
        // Daily cost = 60*9 + 100*6.5 + 80*3 = 540 + 650 + 240 = 1430 RUB
        XCTAssertEqual(out.totalDailyCost.amount, 1430.0, accuracy: 1e-9)
        XCTAssertEqual(out.totalAnnualCost.amount, 1430.0 * 365.0, accuracy: 1e-6)
        XCTAssertEqual(out.effectiveBlendedRate.perKWh, 1430.0 / 240.0, accuracy: 1e-9)
        XCTAssertEqual(out.zoneBreakdowns.count, 3)
    }

    func testBlocksHoursNot24AndCurrencyMismatch() throws {
        let estimator = EnergyTariffEstimator()

        // Sum = 20 h != 24 h
        let badHours = estimator.estimate(
            input: EnergyTariffInput(
                scheme: .twoZoneDayNight,
                averageElectricalPower: try ElectricalPower.kW(5.0),
                zones: [
                    TariffZoneSpec(kind: .day, label: "Day", hoursPerDay: try TimeDuration(value: 12.0, unit: .hour), rate: try EnergyCostRate(perKWh: 7.0, currency: .rub)),
                    TariffZoneSpec(kind: .night, label: "Night", hoursPerDay: try TimeDuration(value: 8.0, unit: .hour), rate: try EnergyCostRate(perKWh: 3.0, currency: .rub))
                ]
            )
        )
        XCTAssertEqual(badHours.status, .blocked)
        XCTAssertTrue(badHours.blockers.contains { $0.code == "TARIFF_HOURS_SUM_NOT_24" })

        // Currency mismatch RUB vs EUR
        let badCurrency = estimator.estimate(
            input: EnergyTariffInput(
                scheme: .twoZoneDayNight,
                averageElectricalPower: try ElectricalPower.kW(5.0),
                zones: [
                    TariffZoneSpec(kind: .day, label: "Day", hoursPerDay: try TimeDuration(value: 16.0, unit: .hour), rate: try EnergyCostRate(perKWh: 7.0, currency: .rub)),
                    TariffZoneSpec(kind: .night, label: "Night", hoursPerDay: try TimeDuration(value: 8.0, unit: .hour), rate: try EnergyCostRate(perKWh: 0.12, currency: .eur))
                ]
            )
        )
        XCTAssertEqual(badCurrency.status, .blocked)
        XCTAssertTrue(badCurrency.blockers.contains { $0.code == "TARIFF_CURRENCY_MISMATCH" })
    }
}
