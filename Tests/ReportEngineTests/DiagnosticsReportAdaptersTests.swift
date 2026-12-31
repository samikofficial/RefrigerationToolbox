import CalculationCore
import CanonicalCoding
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

    func testAdaptsDeratingCoolingTowerPullDownAndPRV() throws {
        let derate = CompressorPowerDeratingEstimator().estimate(
            input: CompressorPowerDeratingInput(
                mode: .detailed,
                nominalPower: try ElectricalPower.kW(10.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 45.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 60.0, unit: .hertz),
                siteAltitude: try Length(value: 500.0, unit: .meter),
                ambientTemp: try Temperature.celsius(25.0)
            )
        )
        let secDerate = try DiagnosticsReportAdapters.adaptCompressorPowerDerating(derate, runId: "r-derate")
        XCTAssertNotEqual(secDerate.status, .blocked)
        XCTAssertEqual(secDerate.typedResults.count, 7)
        XCTAssertTrue(secDerate.trace.sources.contains { $0.sourceId == "iso-2533-iec-60034-1-derating" })

        let ct = CoolingTowerApproachEstimator().estimate(
            input: CoolingTowerInput(
                mode: .detailed,
                ambientDryBulbTemp: try Temperature.celsius(30.0),
                ambientRelativeHumidity: try Percentage(percent: 50.0),
                waterInletTemp: try Temperature.celsius(35.0),
                waterOutletTemp: try Temperature.celsius(29.0),
                waterMassFlow: try MassFlow(value: 2.0, unit: .kgPerSecond),
                waterSpecificHeat: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK)
            )
        )
        let secCT = try DiagnosticsReportAdapters.adaptCoolingTowerApproach(ct, runId: "r-ct")
        XCTAssertNotEqual(secCT.status, .blocked)
        XCTAssertEqual(secCT.typedResults.count, 4)
        XCTAssertTrue(secCT.trace.sources.contains { $0.sourceId == "ashrae-cooling-tower-ch40" })

        let pd = ColdRoomPullDownTimeEstimator().estimate(
            input: ColdRoomPullDownInput(
                mode: .detailed,
                productMass: try Mass(value: 1000.0, unit: .kilogram),
                productSpecificHeat: try SpecificHeatCapacity(value: 3.5, unit: .kilojoulePerKgK),
                initialTemp: try Temperature.celsius(12.0),
                targetTemp: try Temperature.celsius(2.0),
                evaporatorCapacity: try ThermalPower.kW(15.0),
                baseHeatLoad: try ThermalPower.kW(5.0)
            )
        )
        let secPD = try DiagnosticsReportAdapters.adaptColdRoomPullDownTime(pd, runId: "r-pd")
        XCTAssertEqual(secPD.status, .valid)
        XCTAssertEqual(secPD.typedResults.count, 4)
        XCTAssertTrue(secPD.trace.sources.contains { $0.sourceId == "ashrae-refrigeration-ch24-pulldown" })

        let prv = PressureReliefValveSizingEstimator().estimate(
            input: PressureReliefValveSizingInput(
                mode: .detailed,
                refrigerant: .R448A,
                vesselDiameter: try Length(value: 0.4, unit: .meter),
                vesselLength: try Length(value: 1.5, unit: .meter),
                dischargeFactor: try PRVDischargeFactor(kgPerSM2: 0.05)
            )
        )
        let secPRV = try DiagnosticsReportAdapters.adaptPressureReliefValveSizing(prv, runId: "r-prv")
        XCTAssertEqual(secPRV.status, .valid)
        XCTAssertEqual(secPRV.typedResults.count, 4)
        XCTAssertTrue(secPRV.trace.sources.contains { $0.sourceId == "en-13136-ashrae-15-prv" })

        let badPRV = PressureReliefValveSizingEstimator().estimate(
            input: PressureReliefValveSizingInput(
                refrigerant: .R448A,
                vesselDiameter: try Length(value: 0.0, unit: .meter),
                vesselLength: try Length(value: 1.5, unit: .meter),
                dischargeFactor: try PRVDischargeFactor(kgPerSM2: 0.05)
            )
        )
        let secBadPRV = try DiagnosticsReportAdapters.adaptPressureReliefValveSizing(badPRV, runId: "r-prv-bad")
        XCTAssertEqual(secBadPRV.status, .blocked)
        XCTAssertTrue(secBadPRV.typedResults.isEmpty)
    }

    func testExportsDiagnosticsReportToHTMLAndCSV() throws {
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
        let defrost = DefrostEnergyEstimator().estimate(
            input: DefrostEnergyInput(
                method: .electric,
                defrostPower: try ElectricalPower.kW(4.0),
                cyclesPerDay: 4,
                cycleDuration: try TimeDuration(value: 30.0, unit: .minute),
                drainLossFraction: try DimensionlessRatio(rawRatio: 0.2)
            )
        )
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

        let secTariff = try DiagnosticsReportAdapters.adaptEnergyTariff(tariff, runId: "exp-tariff")
        let secDefrost = try DiagnosticsReportAdapters.adaptDefrostEnergy(defrost, runId: "exp-defrost")
        let secCharge = try DiagnosticsReportAdapters.adaptRefrigerantCharge(charge, runId: "exp-charge")

        let bom = [
            M10BOMItem(
                lineNumber: 1,
                moduleId: .m08,
                category: .vessel,
                name: "Liquid Receiver 8 L",
                manufacturerOrStandard: "EN 378-1",
                modelOrSizingSpec: "LR-8",
                quantity: .count(1),
                hasCatalogPartNumber: false,
                sourceId: "en-378-1-charge-mass-balance"
            )
        ]

        let bundle = ReportSourceBundle(
            projectId: "diag-export-test",
            projectName: "Diagnostics Integration Report",
            generatedAtISO: CanonicalTimestamp.format(Date(timeIntervalSince1970: 1_766_440_000)),
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: ReportCatalogIdentity(
                catalogVersion: "v1.0-test",
                catalogSHA256: String(repeating: "a", count: 64),
                channel: "dev"
            ),
            requestedKind: .draft,
            language: .en,
            sections: [secTariff, secDefrost, secCharge],
            missingModules: [.m01, .m03, .m04, .m05, .m06, .m07, .m10],
            billOfMaterials: bom,
            additionalSources: [
                ReportSourceEntry(
                    citation: SourceCitation(
                        sourceId: "en-378-1-charge-mass-balance",
                        documentCode: "EN 378-1",
                        version: "v1"
                    )
                )
            ]
        )

        let doc = try ReportDocumentBuilder.build(from: bundle)
        let htmlData = HTMLReportExporter.export(doc)
        let html = try XCTUnwrap(String(data: htmlData, encoding: .utf8))
        XCTAssertFalse(html.isEmpty)
        XCTAssertFalse(html.contains("NaN"))
        XCTAssertFalse(html.lowercased().contains("<script"))
        XCTAssertTrue(html.contains("Diagnostics Integration Report"))

        let csvData = CSVBOMExporter.export(items: doc.billOfMaterials, dialect: .rfc4180)
        let csv = try XCTUnwrap(String(data: csvData, encoding: .utf8))
        XCTAssertTrue(csv.contains("Liquid Receiver 8 L"))
        XCTAssertGreaterThanOrEqual(csv.split(whereSeparator: \.isNewline).count, 2)
    }

    func testAdaptsEvaporatorValveSizingAndBlocksWhenBlocked() throws {
        let valid = EvaporatorSuperheatValveSizingEstimator().estimate(
            input: EvaporatorValveSizingInput(
                mode: .detailed,
                massFlow: try MassFlow(value: 0.08, unit: .kgPerSecond),
                liquidDensity: try Density(value: 1020.0, unit: .kgPerCubicMeter),
                inletPressure: try AbsolutePressure(value: 17.5, unit: .bar),
                outletPressure: try AbsolutePressure(value: 3.8, unit: .bar)
            )
        )
        let sec = try DiagnosticsReportAdapters.adaptEvaporatorValveSizing(valid, runId: "r-txv")
        XCTAssertEqual(sec.status, .valid)
        XCTAssertEqual(sec.moduleId, .m05)
        XCTAssertEqual(sec.typedResults.count, 3)
        XCTAssertTrue(sec.trace.sources.contains { $0.sourceId == "iec-60534-2-1-kv-liquid" })

        let blocked = EvaporatorSuperheatValveSizingEstimator().estimate(
            input: EvaporatorValveSizingInput(
                mode: .detailed,
                massFlow: try MassFlow(value: 0.08, unit: .kgPerSecond),
                liquidDensity: try Density(value: 1020.0, unit: .kgPerCubicMeter),
                inletPressure: try AbsolutePressure(value: 4.0, unit: .bar),
                outletPressure: try AbsolutePressure(value: 10.0, unit: .bar)
            )
        )
        let secBad = try DiagnosticsReportAdapters.adaptEvaporatorValveSizing(blocked, runId: "r-txv-bad")
        XCTAssertEqual(secBad.status, .blocked)
        XCTAssertTrue(secBad.typedResults.isEmpty)
        XCTAssertFalse(secBad.trace.blockers.isEmpty)
    }

    func testAdaptsPumpSubcoolerAndThermalExpansionAndBlocksWhenBlocked() throws {
        let pump = PumpHydraulicPowerEstimator().estimate(
            input: PumpHydraulicPowerInput(
                mode: .detailed,
                volumetricFlowRate: try VolumeFlow(value: 12.0, unit: .cubicMetersPerHour),
                pressureRise: try PressureDelta(value: 2.5, unit: .bar),
                pumpEfficiency: try Percentage(percent: 68.0),
                motorEfficiency: try Percentage(percent: 90.0)
            )
        )
        let secPump = try DiagnosticsReportAdapters.adaptPumpHydraulicPower(pump, runId: "r-pump")
        XCTAssertEqual(secPump.status, .valid)
        XCTAssertEqual(secPump.moduleId, .m09)
        XCTAssertEqual(secPump.typedResults.count, 4)
        XCTAssertTrue(secPump.trace.sources.contains { $0.sourceId == "iso-9906-pump-hydraulic-power" })

        let badPump = PumpHydraulicPowerEstimator().estimate(
            input: PumpHydraulicPowerInput(
                mode: .detailed,
                volumetricFlowRate: try VolumeFlow(value: 0.0, unit: .cubicMetersPerHour),
                pressureRise: try PressureDelta(value: 2.5, unit: .bar),
                pumpEfficiency: try Percentage(percent: 68.0),
                motorEfficiency: try Percentage(percent: 90.0)
            )
        )
        let secBadPump = try DiagnosticsReportAdapters.adaptPumpHydraulicPower(badPump, runId: "r-pump-bad")
        XCTAssertEqual(secBadPump.status, .blocked)
        XCTAssertTrue(secBadPump.typedResults.isEmpty)
        XCTAssertFalse(secBadPump.trace.blockers.isEmpty)

        let sc = SubcoolerEffectivenessEstimator().estimate(
            input: SubcoolerEffectivenessInput(
                mode: .detailed,
                hotLiquidInletTemp: try Temperature.celsius(38.0),
                hotLiquidOutletTemp: try Temperature.celsius(28.0),
                coldStreamInletTemp: try Temperature.celsius(10.0),
                hotLiquidMassFlow: try MassFlow(value: 0.12, unit: .kgPerSecond),
                hotLiquidSpecificHeat: try SpecificHeatCapacity(value: 1.45, unit: .kilojoulePerKgK)
            )
        )
        let secSC = try DiagnosticsReportAdapters.adaptSubcoolerEffectiveness(sc, runId: "r-sc")
        XCTAssertEqual(secSC.status, .valid)
        XCTAssertEqual(secSC.moduleId, .m04)
        XCTAssertEqual(secSC.typedResults.count, 4)
        XCTAssertTrue(secSC.trace.sources.contains { $0.sourceId == "ashrae-slhx-effectiveness" })

        let badSC = SubcoolerEffectivenessEstimator().estimate(
            input: SubcoolerEffectivenessInput(
                mode: .detailed,
                hotLiquidInletTemp: try Temperature.celsius(10.0),
                hotLiquidOutletTemp: try Temperature.celsius(28.0),
                coldStreamInletTemp: try Temperature.celsius(15.0),
                hotLiquidMassFlow: try MassFlow(value: 0.12, unit: .kgPerSecond),
                hotLiquidSpecificHeat: try SpecificHeatCapacity(value: 1.45, unit: .kilojoulePerKgK)
            )
        )
        let secBadSC = try DiagnosticsReportAdapters.adaptSubcoolerEffectiveness(badSC, runId: "r-sc-bad")
        XCTAssertEqual(secBadSC.status, .blocked)
        XCTAssertTrue(secBadSC.typedResults.isEmpty)
        XCTAssertFalse(secBadSC.trace.blockers.isEmpty)

        let te = ThermalExpansionVolumeEstimator().estimate(
            input: ThermalExpansionInput(
                mode: .detailed,
                systemVolume: try Volume(value: 500.0, unit: .liter),
                densityAtColdTemp: try Density(value: 1045.0, unit: .kgPerCubicMeter),
                densityAtHotTemp: try Density(value: 1015.0, unit: .kgPerCubicMeter),
                minOperatingPressure: try AbsolutePressure(value: 2.0, unit: .bar),
                maxOperatingPressure: try AbsolutePressure(value: 4.0, unit: .bar)
            )
        )
        let secTE = try DiagnosticsReportAdapters.adaptThermalExpansionVolume(te, runId: "r-te")
        XCTAssertEqual(secTE.status, .valid)
        XCTAssertEqual(secTE.moduleId, .m06)
        XCTAssertEqual(secTE.typedResults.count, 4)
        XCTAssertTrue(secTE.trace.sources.contains { $0.sourceId == "en-12828-din-4807-expansion-vessel" })

        let badTE = ThermalExpansionVolumeEstimator().estimate(
            input: ThermalExpansionInput(
                mode: .detailed,
                systemVolume: try Volume(value: 500.0, unit: .liter),
                densityAtColdTemp: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                densityAtHotTemp: try Density(value: 1020.0, unit: .kgPerCubicMeter),
                minOperatingPressure: try AbsolutePressure(value: 2.0, unit: .bar),
                maxOperatingPressure: try AbsolutePressure(value: 4.0, unit: .bar)
            )
        )
        let secBadTE = try DiagnosticsReportAdapters.adaptThermalExpansionVolume(badTE, runId: "r-te-bad")
        XCTAssertEqual(secBadTE.status, .blocked)
        XCTAssertTrue(secBadTE.typedResults.isEmpty)
        XCTAssertFalse(secBadTE.trace.blockers.isEmpty)
    }
}
