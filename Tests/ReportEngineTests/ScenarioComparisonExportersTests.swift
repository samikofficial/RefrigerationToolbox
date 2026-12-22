import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

final class ScenarioComparisonExportersTests: XCTestCase {

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    private func makeSnapshot(
        id: String,
        name: String,
        refrigerant: Refrigerant,
        thermo: ThermoProvider,
        capexRUB: Double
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
        let annualKWh = pEl.value(in: .kilowatt) * 5000.0
        return PlantScenarioSnapshot(
            id: id,
            name: name,
            refrigerant: refrigerant,
            coolingCapacity: try ThermalPower.kW(20.0),
            electricalPower: pEl,
            cop: copEff,
            annualEnergy: try ElectricalEnergy(value: annualKWh, unit: .kilowattHour),
            annualOperatingCost: try CurrencyAmount(amount: annualKWh * 7.0, currency: .rub),
            capex: try CurrencyAmount(amount: capexRUB, currency: .rub),
            sources: res.trace.sources
        )
    }

    func testRealCoolPropHTMLAndCSVExportDeterminism() throws {
        let thermo = try loadRealCoolProp()
        let base = try makeSnapshot(id: "r404a", name: "R404A Baseline", refrigerant: .R404A, thermo: thermo, capexRUB: 1_000_000)
        let alt448 = try makeSnapshot(id: "r448a", name: "R448A Retrofit", refrigerant: .R448A, thermo: thermo, capexRUB: 1_150_000)
        let alt290 = try makeSnapshot(id: "r290", name: "R290 Hydrocarbon", refrigerant: .R290, thermo: thermo, capexRUB: 1_350_000)

        let res = PlantScenarioComparator().compare(baseline: base, alternatives: [alt448, alt290])
        XCTAssertTrue(res.isValid)

        let html1 = ScenarioComparisonHTMLExporter.export(res, language: .ru)
        let html2 = ScenarioComparisonHTMLExporter.export(res, language: .ru)
        XCTAssertEqual(html1, html2)
        let htmlText = String(decoding: html1, as: UTF8.self)
        XCTAssertTrue(htmlText.contains("R448A"))
        XCTAssertTrue(htmlText.contains("R290"))
        XCTAssertTrue(htmlText.contains("Источники данных"))

        let csvRU = String(decoding: ScenarioComparisonCSVExporter.export(res, dialect: .excelRU), as: UTF8.self)
        XCTAssertTrue(csvRU.hasPrefix("\u{FEFF}"))
        XCTAssertTrue(csvRU.contains(";"))
        XCTAssertTrue(csvRU.contains("r290"))
        XCTAssertTrue(csvRU.contains("r448a"))

        let csvRFC = String(decoding: ScenarioComparisonCSVExporter.export(res, dialect: .rfc4180), as: UTF8.self)
        XCTAssertFalse(csvRFC.hasPrefix("\u{FEFF}"))
        XCTAssertTrue(csvRFC.contains(","))
    }

    func testHTMLXSSEscapingAndBlockedCurrencyMismatchGuard() throws {
        let xssBase = PlantScenarioSnapshot(
            id: "base",
            name: "<script>alert(1)</script>",
            refrigerant: .R404A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 5.0, unit: .kilowatt),
            cop: try COP(rawValue: 2.0),
            annualOperatingCost: try CurrencyAmount(amount: 100_000, currency: .rub)
        )
        let xssAlt = PlantScenarioSnapshot(
            id: "alt",
            name: "<img src=x onerror=alert(2)>",
            refrigerant: .R448A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 4.5, unit: .kilowatt),
            cop: try COP(rawValue: 2.2),
            annualOperatingCost: try CurrencyAmount(amount: 90_000, currency: .rub)
        )
        let okRes = PlantScenarioComparator().compare(baseline: xssBase, alternatives: [xssAlt])
        let xssHTML = String(decoding: ScenarioComparisonHTMLExporter.export(okRes, language: .en), as: UTF8.self)
        XCTAssertFalse(xssHTML.contains("<script>"))
        XCTAssertFalse(xssHTML.contains("<img src=x"))
        XCTAssertTrue(xssHTML.contains("&lt;script&gt;"))

        // Blocked currency mismatch => zero numeric table rows in HTML & header-only CSV
        let usdAlt = PlantScenarioSnapshot(
            id: "usd",
            name: "USD Alt",
            refrigerant: .R448A,
            coolingCapacity: try ThermalPower.kW(10.0),
            electricalPower: try ElectricalPower(value: 4.5, unit: .kilowatt),
            cop: try COP(rawValue: 2.2),
            annualOperatingCost: try CurrencyAmount(amount: 1_000, currency: .usd)
        )
        let blockedRes = PlantScenarioComparator().compare(baseline: xssBase, alternatives: [usdAlt])
        XCTAssertEqual(blockedRes.status, .blocked)
        let blockedHTML = String(decoding: ScenarioComparisonHTMLExporter.export(blockedRes, language: .en), as: UTF8.self)
        XCTAssertTrue(blockedHTML.contains("CALCULATION BLOCKED"))
        XCTAssertTrue(blockedHTML.contains("SCENARIO_CURRENCY_MISMATCH"))
        XCTAssertFalse(blockedHTML.contains("<table>"))

        let blockedCSV = String(decoding: ScenarioComparisonCSVExporter.export(blockedRes, dialect: .rfc4180), as: UTF8.self)
        let lines = blockedCSV.split(whereSeparator: \.isNewline)
        XCTAssertEqual(lines.count, 1)
    }
}
