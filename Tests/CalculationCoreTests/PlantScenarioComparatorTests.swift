import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class PlantScenarioComparatorTests: XCTestCase {

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    private func snapshotFromM01(
        id: String,
        name: String,
        refrigerant: Refrigerant,
        thermo: ThermoProvider,
        capexRUB: Double,
        hoursPerYear: Double = 5000.0,
        tariffRUBPerKWh: Double = 7.0,
        safetyStatus: CalculationStatus = .valid
    ) throws -> PlantScenarioSnapshot {
        let res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .detailed,
                refrigerant: refrigerant,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                suctionLineSuperheat: try TemperatureDelta.kelvinDelta(0.0),
                subcooling: try TemperatureDelta.kelvinDelta(2.0),
                targetCoolingCapacity: try ThermalPower.kW(20.0),
                isentropicEfficiency: try Percentage(percent: 70.0),
                electromechanicalEfficiency: try Percentage(percent: 88.0),
                suctionPressureDrop: .zero,
                dischargePressureDrop: .zero
            ),
            thermo: thermo
        )
        let out = try XCTUnwrap(res.output)
        let pEl = try XCTUnwrap(out.electricalPowerInput)
        let copEff = try XCTUnwrap(out.copEffective)
        let annualKWh = pEl.value(in: .kilowatt) * hoursPerYear
        let annualCost = annualKWh * tariffRUBPerKWh

        return PlantScenarioSnapshot(
            id: id,
            name: name,
            refrigerant: refrigerant,
            coolingCapacity: try ThermalPower.kW(20.0),
            electricalPower: pEl,
            cop: copEff,
            annualEnergy: try ElectricalEnergy(value: annualKWh, unit: .kilowattHour),
            annualOperatingCost: try CurrencyAmount(amount: annualCost, currency: .rub),
            capex: try CurrencyAmount(amount: capexRUB, currency: .rub),
            en378SafetyStatus: safetyStatus,
            sources: res.trace.sources
        )
    }

    func testRealCoolPropR404AvsR448AvsR290ComparisonAndPayback() throws {
        let thermo = try loadRealCoolProp()
        let base = try snapshotFromM01(id: "r404a", name: "R404A Baseline", refrigerant: .R404A, thermo: thermo, capexRUB: 1_000_000)
        let alt448 = try snapshotFromM01(id: "r448a", name: "R448A Retrofit", refrigerant: .R448A, thermo: thermo, capexRUB: 1_150_000)
        let alt290 = try snapshotFromM01(id: "r290", name: "R290 Hydrocarbon", refrigerant: .R290, thermo: thermo, capexRUB: 1_400_000, safetyStatus: .warning)

        let comparator = PlantScenarioComparator()
        let res = comparator.compare(baseline: base, alternatives: [alt448, alt290])
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.rankedAlternatives.count, 2)
        XCTAssertEqual(out.rankedAlternatives[0].rank, 1)
        XCTAssertEqual(out.rankedAlternatives[1].rank, 2)

        // Verify exact simple payback formula for every alternative with positive savings & CAPEX delta
        for delta in out.rankedAlternatives {
            if let dCapex = delta.capexDelta, let savings = delta.annualCostSavings, dCapex.amount > 0, savings.amount > 0 {
                let pb = try XCTUnwrap(delta.simplePaybackDuration)
                let expectedYears = dCapex.amount / savings.amount
                let actualYears = pb.value(in: .second) / (365.25 * 24.0 * 3600.0)
                XCTAssertEqual(actualYears, expectedYears, accuracy: 1e-6)
            }
        }
    }

    func testCurrencyMismatchBlockerAndNonRecoverablePaybackWarning() throws {
        let comparator = PlantScenarioComparator()
        let base = PlantScenarioSnapshot(
            id: "base",
            name: "Base",
            refrigerant: .R404A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 5.0, unit: .kilowatt),
            cop: try COP(rawValue: 2.0),
            annualOperatingCost: try CurrencyAmount(amount: 100_000, currency: .rub),
            capex: try CurrencyAmount(amount: 500_000, currency: .rub)
        )

        // Currency mismatch => Blocker
        let badCurrency = PlantScenarioSnapshot(
            id: "usd",
            name: "USD Alt",
            refrigerant: .R448A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 4.5, unit: .kilowatt),
            cop: try COP(rawValue: 2.2),
            annualOperatingCost: try CurrencyAmount(amount: 1_200, currency: .usd),
            capex: try CurrencyAmount(amount: 600_000, currency: .rub)
        )
        let resCurr = comparator.compare(baseline: base, alternatives: [badCurrency])
        XCTAssertEqual(resCurr.status, .blocked)
        XCTAssertTrue(resCurr.blockers.contains { $0.code == "SCENARIO_CURRENCY_MISMATCH" })

        // Higher CAPEX + higher operating cost => Warning (non-recoverable payback, nil duration)
        let worse = PlantScenarioSnapshot(
            id: "worse",
            name: "Worse Alt",
            refrigerant: .R404A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 5.5, unit: .kilowatt),
            cop: try COP(rawValue: 1.8),
            annualOperatingCost: try CurrencyAmount(amount: 120_000, currency: .rub),
            capex: try CurrencyAmount(amount: 600_000, currency: .rub)
        )
        let resWorse = comparator.compare(baseline: base, alternatives: [worse])
        XCTAssertEqual(resWorse.status, .warning)
        XCTAssertTrue(resWorse.warnings.contains { $0.code == "SCENARIO_NON_RECOVERABLE_PAYBACK" })
        XCTAssertNil(resWorse.output?.rankedAlternatives.first?.simplePaybackDuration)

        // Cross-field currency mismatch: CAPEX in USD vs OPEX in RUB => Blocker
        let baseUSDcapex = PlantScenarioSnapshot(
            id: "base-usd",
            name: "Base USD CAPEX",
            refrigerant: .R404A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 5.0, unit: .kilowatt),
            cop: try COP(rawValue: 2.0),
            annualOperatingCost: try CurrencyAmount(amount: 100_000, currency: .rub),
            capex: try CurrencyAmount(amount: 5_000, currency: .usd)
        )
        let altUSDcapex = PlantScenarioSnapshot(
            id: "alt-usd",
            name: "Alt USD CAPEX",
            refrigerant: .R448A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 4.5, unit: .kilowatt),
            cop: try COP(rawValue: 2.2),
            annualOperatingCost: try CurrencyAmount(amount: 80_000, currency: .rub),
            capex: try CurrencyAmount(amount: 6_000, currency: .usd)
        )
        let resCrossCurr = comparator.compare(baseline: baseUSDcapex, alternatives: [altUSDcapex])
        XCTAssertEqual(resCrossCurr.status, .blocked)
        XCTAssertTrue(resCrossCurr.blockers.contains { $0.code == "SCENARIO_CURRENCY_MISMATCH" })
    }
}
