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

    func testAdaptsCondensationHeatRecoveryFlashGasAndOilReturn() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)

        let cond = MoistureCondensationChecker().check(
            input: MoistureCondensationInput(
                mode: .detailed,
                ambientDryBulbTemp: try Temperature.celsius(25.0),
                ambientRelativeHumidity: try Percentage(percent: 60.0),
                surfaceTemp: try Temperature.celsius(20.0)
            )
        )
        let secCond = try DiagnosticsReportAdapters.adaptMoistureCondensation(cond, runId: "r-cond")
        XCTAssertNotEqual(secCond.status, .blocked)
        XCTAssertEqual(secCond.typedResults.count, 5)
        XCTAssertTrue(secCond.trace.sources.contains { $0.sourceId == "ashrae-condensation-margin-ch1" })

        let hr = HeatRecoveryEstimator().estimate(
            input: HeatRecoveryInput(
                mode: .detailed,
                refrigerantMassFlow: try MassFlow(value: 0.1, unit: .kgPerSecond),
                refrigerantInletEnthalpy: try Enthalpy(value: 450.0, unit: .kilojoulePerKg),
                refrigerantOutletEnthalpy: try Enthalpy(value: 400.0, unit: .kilojoulePerKg),
                refrigerantInletTemp: try Temperature.celsius(80.0),
                recoveryEfficiency: try Percentage(percent: 85.0),
                waterInletTemp: try Temperature.celsius(20.0),
                waterOutletTemp: try Temperature.celsius(55.0),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        let secHR = try DiagnosticsReportAdapters.adaptHeatRecovery(hr, runId: "r-hr")
        XCTAssertEqual(secHR.status, .valid)
        XCTAssertEqual(secHR.typedResults.count, 5)
        XCTAssertTrue(secHR.trace.sources.contains { $0.sourceId == "ashrae-hvac-systems-heat-recovery" })

        let fg = LiquidLineFlashGasChecker().check(
            input: LiquidLineFlashGasInput(
                mode: .detailed,
                refrigerant: .R448A,
                condenserOutletPressure: try AbsolutePressure(value: 16.0, unit: .bar),
                liquidTempAtValve: try Temperature.celsius(30.0),
                liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                frictionPressureDrop: try PressureDelta(value: 20.0, unit: .kilopascal),
                verticalRise: try Length(value: 2.0, unit: .meter)
            ),
            thermo: thermo
        )
        let secFG = try DiagnosticsReportAdapters.adaptLiquidLineFlashGas(fg, runId: "r-fg")
        XCTAssertNotEqual(secFG.status, .blocked)
        XCTAssertEqual(secFG.typedResults.count, 8)
        XCTAssertTrue(secFG.trace.sources.contains { $0.sourceId == "ashrae-liquid-line-flash-gas" })

        let oil = OilReturnVelocityChecker().check(
            input: OilReturnVelocityInput(
                mode: .detailed,
                orientation: .verticalRiser,
                massFlow: try MassFlow(value: 0.08, unit: .kgPerSecond),
                vaporDensity: try Density(value: 15.0, unit: .kgPerCubicMeter),
                innerDiameter: try Length(value: 26.0, unit: .millimeter),
                minRequiredVelocity: try Velocity(value: 7.0, unit: .metersPerSecond),
                maxRecommendedVelocity: try Velocity(value: 15.0, unit: .metersPerSecond)
            )
        )
        let secOil = try DiagnosticsReportAdapters.adaptOilReturnVelocity(oil, runId: "r-oil")
        XCTAssertNotEqual(secOil.status, .blocked)
        XCTAssertEqual(secOil.typedResults.count, 6)
        XCTAssertTrue(secOil.trace.sources.contains { $0.sourceId == "ashrae-refrigeration-ch2-oil-return" })

        let badOil = OilReturnVelocityChecker().check(
            input: OilReturnVelocityInput(
                orientation: .horizontal,
                massFlow: try MassFlow(value: 0.0, unit: .kgPerSecond),
                vaporDensity: try Density(value: 15.0, unit: .kgPerCubicMeter),
                innerDiameter: try Length(value: 26.0, unit: .millimeter),
                minRequiredVelocity: try Velocity(value: 4.0, unit: .metersPerSecond)
            )
        )
        let secBadOil = try DiagnosticsReportAdapters.adaptOilReturnVelocity(badOil, runId: "r-oil-bad")
        XCTAssertEqual(secBadOil.status, .blocked)
        XCTAssertTrue(secBadOil.typedResults.isEmpty)
    }
}
