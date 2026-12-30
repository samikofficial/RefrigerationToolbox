import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

final class DiagnosticsReportAdaptersTests: XCTestCase {

    private var saturationTableURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    func testAdaptsAllFourDiagnosticsWithSourceCitations() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)

        let shSc = SuperheatSubcoolingAdvisor().diagnose(
            input: SuperheatSubcoolingInput(
                mode: .detailed,
                refrigerant: .R448A,
                suctionPressure: try AbsolutePressure(value: 4.0, unit: .bar),
                suctionLineTemp: try Temperature.celsius(0.0),
                liquidPressure: try AbsolutePressure(value: 16.0, unit: .bar),
                liquidLineTemp: try Temperature.celsius(30.0)
            ),
            thermo: thermo
        )
        let secSH = try DiagnosticsReportAdapters.adaptSuperheatSubcooling(shSc, runId: "r-sh")
        XCTAssertNotEqual(secSH.status, .blocked)
        XCTAssertEqual(secSH.typedResults.count, 6)
        XCTAssertTrue(secSH.trace.sources.contains { $0.sourceId == "bitzer-a-501-sh-sc-thresholds" })

        let tariff = EnergyTariffEstimator().estimate(
            input: EnergyTariffInput(
                scheme: .singleZone,
                averageElectricalPower: try ElectricalPower.kW(5.0),
                zones: [
                    TariffZoneSpec(
                        kind: .single,
                        label: "Flat",
                        hoursPerDay: try TimeDuration(value: 24.0, unit: .hour),
                        rate: try EnergyCostRate(perKWh: 6.0, currency: .rub)
                    )
                ]
            )
        )
        let secTariff = try DiagnosticsReportAdapters.adaptEnergyTariff(tariff, runId: "r-tariff")
        XCTAssertEqual(secTariff.status, .valid)
        XCTAssertEqual(secTariff.typedResults.count, 5)
        XCTAssertTrue(secTariff.trace.sources.contains { $0.sourceId == "rf-multi-zone-tariff-method" })

        let charge = RefrigerantChargeEstimator().estimate(
            input: RefrigerantChargeEstimateInput(
                refrigerant: .R448A,
                components: [
                    ChargeComponentInput(
                        kind: .receiver,
                        label: "Receiver",
                        internalVolume: try Volume(value: 8.0, unit: .liter),
                        refrigerantDensity: try Density(value: 950.0, unit: .kgPerCubicMeter),
                        fillFraction: try DimensionlessRatio(rawRatio: 0.5)
                    )
                ]
            )
        )
        let secCharge = try DiagnosticsReportAdapters.adaptRefrigerantCharge(charge, runId: "r-charge")
        XCTAssertEqual(secCharge.status, .valid)
        XCTAssertEqual(secCharge.typedResults.count, 3)

        let defrost = DefrostEnergyEstimator().estimate(
            input: DefrostEnergyInput(
                method: .electric,
                defrostPower: try ElectricalPower.kW(4.0),
                cyclesPerDay: 4,
                cycleDuration: try TimeDuration(value: 30.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.2)
            )
        )
        let secDefrost = try DiagnosticsReportAdapters.adaptDefrostEnergy(defrost, runId: "r-defrost")
        XCTAssertEqual(secDefrost.status, .valid)
        XCTAssertEqual(secDefrost.typedResults.count, 5)
    }

    func testBlockedResultsProduceZeroRows() throws {
        let blockedTariff = EnergyTariffEstimator().estimate(
            input: EnergyTariffInput(
                scheme: .singleZone,
                averageElectricalPower: try ElectricalPower.kW(5.0),
                zones: [
                    TariffZoneSpec(
                        kind: .single,
                        label: "Bad",
                        hoursPerDay: try TimeDuration(value: 10.0, unit: .hour),
                        rate: try EnergyCostRate(perKWh: 6.0, currency: .rub)
                    )
                ]
            )
        )
        let sec = try DiagnosticsReportAdapters.adaptEnergyTariff(blockedTariff, runId: "r-bad")
        XCTAssertEqual(sec.status, .blocked)
        XCTAssertTrue(sec.typedResults.isEmpty)
        XCTAssertFalse(sec.trace.blockers.isEmpty)
    }
}
