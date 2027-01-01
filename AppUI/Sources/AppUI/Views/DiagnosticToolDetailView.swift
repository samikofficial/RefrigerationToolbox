import CalculationCore
import CanonicalCoding
import CoreUnits
import Entitlements
import Foundation
import ReportEngine
import ReportEnginePDF
import SwiftUI
import ThermoEngine

/// Interactive SwiftUI detail screen for field diagnostic advisors
/// (`SuperheatSubcoolingAdvisor` and `MoistureCondensationChecker`).
/// Zero bare colors, zero `do/catch` in `@ViewBuilder`, zero UI formulas.
public struct DiagnosticToolDetailView: View {
    public let tool: EngineeringDiagnosticsHubView.DiagnosticToolItem

    @Environment(AppEnvironment.self) private var env

    // SH/SC Advisor inputs
    @State private var refrigerant: Refrigerant = .R448A
    @State private var suctionPressureBarAbsText: String = "3.8"
    @State private var suctionLineTempCText: String = "2.0"
    @State private var liquidPressureBarAbsText: String = "17.5"
    @State private var liquidLineTempCText: String = "34.0"
    @State private var shscResult: CalculationResult<SuperheatSubcoolingOutput>?

    // Condensation Checker inputs
    @State private var ambientTempCText: String = "25.0"
    @State private var relativeHumidityPctText: String = "65.0"
    @State private var surfaceTempCText: String = "15.0"
    @State private var condensationResult: CalculationResult<MoistureCondensationOutput>?

    // Defrost Energy Estimator inputs
    @State private var defrostMethod: DefrostMethodKind = .electric
    @State private var defrostPowerKWText: String = "3.0"
    @State private var defrostCyclesText: String = "4"
    @State private var defrostCycleMinText: String = "20.0"
    @State private var defrostDrainLossPctText: String = "20.0"
    @State private var defrostResult: CalculationResult<DefrostEnergyOutput>?

    // Heat Recovery Estimator inputs
    @State private var hrMassFlowKgSText: String = "0.08"
    @State private var hrInletEnthalpyKJkgText: String = "445.0"
    @State private var hrOutletEnthalpyKJkgText: String = "410.0"
    @State private var hrRefInletTempCText: String = "75.0"
    @State private var hrEfficiencyPctText: String = "80.0"
    @State private var hrWaterInletTempCText: String = "15.0"
    @State private var hrWaterOutletTempCText: String = "55.0"
    @State private var hrWaterCpKJkgKText: String = "4.186"
    @State private var hrResult: CalculationResult<HeatRecoveryOutput>?

    // Energy Tariff Estimator inputs (RF 2-zone default: Day 16h + Night 8h)
    @State private var tariffPowerKWText: String = "10.0"
    @State private var tariffDutyPctText: String = "75.0"
    @State private var tariffDayHoursText: String = "16.0"
    @State private var tariffDayRateText: String = "8.20"
    @State private var tariffNightHoursText: String = "8.0"
    @State private var tariffNightRateText: String = "3.10"
    @State private var tariffResult: CalculationResult<EnergyTariffOutput>?

    // Oil Return Velocity Checker inputs
    @State private var oilOrientation: SuctionLineOrientation = .verticalRiser
    @State private var oilMassFlowText: String = "0.08"
    @State private var oilVaporDensityText: String = "12.5"
    @State private var oilInnerDiaMMText: String = "26.0"
    @State private var oilMinVelText: String = "8.0"
    @State private var oilMaxVelText: String = "15.0"
    @State private var oilResult: CalculationResult<OilReturnVelocityOutput>?

    // Liquid-Line Flash Gas Checker inputs
    @State private var fgRefrigerant: Refrigerant = .R448A
    @State private var fgCondPressureBarAText: String = "17.5"
    @State private var fgLiquidTempCText: String = "34.0"
    @State private var fgLiquidDensityText: String = "1020.0"
    @State private var fgFrictionKPaText: String = "35.0"
    @State private var fgVerticalRiseMText: String = "6.0"
    @State private var fgResult: CalculationResult<LiquidLineFlashGasOutput>?

    // Anti-Condensation Insulation Thickness Estimator inputs
    @State private var insAmbTempCText: String = "25.0"
    @State private var insRHText: String = "70.0"
    @State private var insColdTempCText: String = "-20.0"
    @State private var insLambdaText: String = "0.036"
    @State private var insHOutText: String = "9.0"
    @State private var insResult: CalculationResult<InsulationThicknessOutput>?

    // Cold-Room Pull-Down Time Estimator inputs
    @State private var pdMassKgText: String = "2000.0"
    @State private var pdCpKJkgKText: String = "3.4"
    @State private var pdInitTempCText: String = "15.0"
    @State private var pdTargetTempCText: String = "2.0"
    @State private var pdEvapKWText: String = "12.0"
    @State private var pdBaseKWText: String = "3.5"
    @State private var pdResult: CalculationResult<ColdRoomPullDownOutput>?

    // Condenser Fouling Impact Estimator inputs
    @State private var foulCleanUText: String = "850.0"
    @State private var foulRfText: String = "0.00025"
    @State private var foulCleanLMTDText: String = "10.0"
    @State private var foulSensText: String = "3.0"
    @State private var foulCleanPowerKWText: String = "15.0"
    @State private var foulResult: CalculationResult<CondenserFoulingImpactOutput>?

    // TXV / EEV Orifice Kv Estimator inputs
    @State private var txvMassFlowText: String = "0.08"
    @State private var txvLiquidDensityText: String = "1020.0"
    @State private var txvInletPBarAText: String = "17.5"
    @State private var txvOutletPBarAText: String = "3.8"
    @State private var txvResult: CalculationResult<EvaporatorValveSizingOutput>?

    // PRV Sizing Estimator inputs (EN 13136 / ASHRAE 15)
    @State private var prvRefrigerant: Refrigerant = .R448A
    @State private var prvDiameterMText: String = "0.35"
    @State private var prvLengthMText: String = "1.20"
    @State private var prvFactorText: String = "0.011"
    @State private var prvResult: CalculationResult<PressureReliefValveSizingOutput>?

    // VFD & Altitude Derating Estimator inputs (ISO 2533 / IEC 60034-1)
    @State private var derateNominalPowerKWText: String = "11.0"
    @State private var derateNominalHzText: String = "50.0"
    @State private var derateActualHzText: String = "60.0"
    @State private var derateMinHzText: String = "25.0"
    @State private var derateMaxHzText: String = "70.0"
    @State private var derateAltitudeMText: String = "1200.0"
    @State private var derateAmbientCText: String = "35.0"
    @State private var derateResult: CalculationResult<CompressorPowerDeratingOutput>?

    // Cooling Tower Approach Estimator inputs (ASHRAE Ch. 40)
    @State private var ctDryBulbCText: String = "30.0"
    @State private var ctRHText: String = "55.0"
    @State private var ctWaterInCText: String = "35.0"
    @State private var ctWaterOutCText: String = "29.0"
    @State private var ctWaterMassFlowText: String = "2.5"
    @State private var ctWaterCpText: String = "4.186"
    @State private var ctResult: CalculationResult<CoolingTowerOutput>?

    // Component-Level Refrigerant Charge Estimator inputs (EN 378-1 / ASHRAE)
    @State private var chgRefrigerant: Refrigerant = .R448A
    @State private var chgRecVolLText: String = "12.0"
    @State private var chgRecDensityText: String = "1020.0"
    @State private var chgRecFillText: String = "0.50"
    @State private var chgCondVolLText: String = "8.0"
    @State private var chgCondDensityText: String = "600.0"
    @State private var chgCondFillText: String = "0.35"
    @State private var chgEvapVolLText: String = "10.0"
    @State private var chgEvapDensityText: String = "250.0"
    @State private var chgEvapFillText: String = "0.30"
    @State private var chgResult: CalculationResult<RefrigerantChargeEstimateOutput>?

    // Pump Hydraulic Power Estimator inputs (ISO 9906)
    @State private var pumpFlowM3HText: String = "12.0"
    @State private var pumpDeltaPBarText: String = "2.5"
    @State private var pumpEffPctText: String = "68.0"
    @State private var pumpMotorEffPctText: String = "90.0"
    @State private var pumpResult: CalculationResult<PumpHydraulicPowerOutput>?

    // Subcooler / SLHX Effectiveness Estimator inputs (ASHRAE)
    @State private var scHotInCText: String = "38.0"
    @State private var scHotOutCText: String = "28.0"
    @State private var scColdInCText: String = "10.0"
    @State private var scMassFlowText: String = "0.12"
    @State private var scCpText: String = "1.45"
    @State private var scResult: CalculationResult<SubcoolerEffectivenessOutput>?

    // Thermal Expansion Vessel Estimator inputs (EN 12828 / DIN 4807)
    @State private var teSysVolLText: String = "500.0"
    @State private var teRhoColdText: String = "1045.0"
    @State private var teRhoHotText: String = "1015.0"
    @State private var tePMinBarAText: String = "2.0"
    @State private var tePMaxBarAText: String = "4.0"
    @State private var teResult: CalculationResult<ThermalExpansionOutput>?

    // Insulated Pipe Heat Gain Estimator inputs (ISO 12241)
    @State private var phgInnerRmmText: String = "21.0"
    @State private var phgOuterRmmText: String = "53.0"
    @State private var phgLengthMText: String = "25.0"
    @State private var phgFluidTempCText: String = "-18.0"
    @State private var phgAmbTempCText: String = "25.0"
    @State private var phgLambdaText: String = "0.036"
    @State private var phgHOutText: String = "9.0"
    @State private var phgResult: CalculationResult<PipeHeatGainOutput>?

    // Ventilation / Infiltration Cooling Load inputs (ASHRAE Ch. 18)
    @State private var ventFlowM3HText: String = "600.0"
    @State private var ventOutTCText: String = "30.0"
    @State private var ventOutRHText: String = "60.0"
    @State private var ventRoomTCText: String = "2.0"
    @State private var ventRoomRHText: String = "80.0"
    @State private var ventResult: CalculationResult<VentilationCoolingLoadOutput>?

    // Cooling Tower Water Balance inputs (ASHRAE Ch. 40)
    @State private var cwHeatKWText: String = "250.0"
    @State private var cwHfgKJkgText: String = "2430.0"
    @State private var cwCOCText: String = "4.0"
    @State private var cwDriftKgSText: String = "0.0005"
    @State private var cwResult: CalculationResult<CoolingWaterBlowdownOutput>?

    // Multi-Room Load Diversity inputs (ASHRAE Ch. 16 / SP 60)
    @State private var divRooms: [DiversityRoomRow] = [
        DiversityRoomRow(name: "Камера 1", peakLoadKWText: "18.0"),
        DiversityRoomRow(name: "Камера 2", peakLoadKWText: "12.0"),
        DiversityRoomRow(name: "Камера 3", peakLoadKWText: "9.5")
    ]
    @State private var divFactorText: String = "0.85"
    @State private var divResult: CalculationResult<CoolingLoadDiversityOutput>?

    @State private var inputError: String?
    @State private var showReportExportSheet: Bool = false

    public init(tool: EngineeringDiagnosticsHubView.DiagnosticToolItem) {
        self.tool = tool
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                EngineeringSectionHeader(
                    title: isRU ? tool.titleRU : tool.titleEN,
                    subtitle: tool.standardRef,
                    systemImage: tool.systemImage,
                    verificationLevel: tool.verificationLevel,
                    isRU: isRU
                )
                .engineeringCard()

                switch tool.id {
                case "sh-sc-advisor":
                    shscSection(isRU: isRU, lang: lang)
                case "condensation-checker":
                    condensationSection(isRU: isRU, lang: lang)
                case "defrost-estimator":
                    defrostSection(isRU: isRU, lang: lang)
                case "heat-recovery-estimator":
                    heatRecoverySection(isRU: isRU, lang: lang)
                case "energy-tariff-estimator":
                    tariffSection(isRU: isRU, lang: lang)
                case "oil-return-checker":
                    oilReturnSection(isRU: isRU, lang: lang)
                case "flash-gas-checker":
                    flashGasSection(isRU: isRU, lang: lang)
                case "insulation-thickness":
                    insulationSection(isRU: isRU, lang: lang)
                case "pulldown-time":
                    pullDownSection(isRU: isRU, lang: lang)
                case "condenser-fouling":
                    foulingSection(isRU: isRU, lang: lang)
                case "txv-eev-kv":
                    txvSizingSection(isRU: isRU, lang: lang)
                case "prv-sizing":
                    prvSizingSection(isRU: isRU, lang: lang)
                case "vfd-altitude-derating":
                    vfdDeratingSection(isRU: isRU, lang: lang)
                case "cooling-tower-approach":
                    coolingTowerSection(isRU: isRU, lang: lang)
                case "refrigerant-charge":
                    refrigerantChargeSection(isRU: isRU, lang: lang)
                case "pump-hydraulic-power":
                    pumpHydraulicPowerSection(isRU: isRU, lang: lang)
                case "subcooler-effectiveness":
                    subcoolerSection(isRU: isRU, lang: lang)
                case "expansion-vessel-sizing":
                    expansionVesselSection(isRU: isRU, lang: lang)
                case "pipe-heat-gain":
                    pipeHeatGainSection(isRU: isRU, lang: lang)
                case "ventilation-load":
                    ventilationLoadSection(isRU: isRU, lang: lang)
                case "cooling-water-blowdown":
                    coolingWaterBlowdownSection(isRU: isRU, lang: lang)
                case "cooling-load-diversity":
                    coolingLoadDiversitySection(isRU: isRU, lang: lang)
                default:
                    EngineeringBannerView(
                        status: .warning,
                        title: isRU ? "Инструмент не найден" : "Unknown tool",
                        message: tool.estimatorType,
                        isRU: isRU
                    )
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? tool.titleRU : tool.titleEN)
        .sheet(isPresented: $showReportExportSheet) {
            if let section = buildCurrentReportSection(isRU: isRU) {
                DiagnosticReportExportSheet(section: section)
            }
        }
    }

    // MARK: - Superheat / Subcooling Advisor

    @ViewBuilder
    private func shscSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker(isRU ? "Хладагент" : "Refrigerant", selection: $refrigerant) {
                    ForEach(Refrigerant.allCases, id: \.self) { ref in
                        Text(ref.rawValue).tag(ref)
                    }
                }
                .pickerStyle(.menu)
                HelpInfoButton(help: EngineeringHelpCatalog.en378Safety, isRU: isRU)
            }

            NumericQuantityField(
                label: isRU ? "P всас." : "P suction",
                unit: isRU ? "бар (абс.)" : "bar(a)",
                text: $suctionPressureBarAbsText,
                subtitle: isRU ? "Абсолютное давление" : "Absolute pressure",
                help: EngineeringHelpCatalog.pressureScale,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "T всас." : "T suction",
                unit: "°C",
                text: $suctionLineTempCText,
                help: EngineeringHelpCatalog.superheat,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "P жидк." : "P liquid",
                unit: isRU ? "бар (абс.)" : "bar(a)",
                text: $liquidPressureBarAbsText,
                subtitle: isRU ? "Абсолютное давление" : "Absolute pressure",
                help: EngineeringHelpCatalog.pressureScale,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "T жидк." : "T liquid",
                unit: "°C",
                text: $liquidLineTempCText,
                help: EngineeringHelpCatalog.subcooling,
                isRU: isRU
            )

            Button {
                runSHSC()
            } label: {
                Text(isRU ? "Выполнить диагностику SH / SC" : "Run SH / SC Diagnostics")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(
                status: .blocked,
                title: isRU ? "Ошибка ввода" : "Input Error",
                message: inputError,
                isRU: isRU
            )
        }

        if let res = shscResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Первичный диагноз" : "Primary State",
                    value: localizedDiagnosticState(out.primaryState, isRU: isRU),
                    status: res.status,
                    subtitle: out.findings.map { localizedDiagnosticState($0, isRU: isRU) }.joined(separator: ", "),
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Перегрев (SH, dew)" : "Superheat (SH, dew)",
                        value: EngineeringFormatting.formatNumber(out.superheat.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: isRU ? "К" : "ΔK",
                        status: res.status
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Переохлаждение (SC, bubble)" : "Subcooling (SC, bubble)",
                        value: EngineeringFormatting.formatNumber(out.subcooling.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: isRU ? "К" : "ΔK",
                        status: res.status
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T кип. (dew)" : "T evap (dew)",
                        value: EngineeringFormatting.formatNumber(out.evaporatingDewTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T конд. (bubble)" : "T cond (bubble)",
                        value: EngineeringFormatting.formatNumber(out.condensingBubbleTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Moisture Condensation Checker

    @ViewBuilder
    private func condensationSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "T воздуха (dry-bulb)" : "Ambient T (dry-bulb)", unit: "°C", text: $ambientTempCText)
            NumericQuantityField(label: isRU ? "Отн. влажность (RH)" : "Relative Humidity (RH)", unit: "%", text: $relativeHumidityPctText)
            NumericQuantityField(label: isRU ? "T поверхности" : "Surface Temp", unit: "°C", text: $surfaceTempCText)

            Button {
                runCondensation()
            } label: {
                Text(isRU ? "Проверить риск конденсации" : "Check Condensation Risk")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(
                status: .blocked,
                title: isRU ? "Ошибка ввода" : "Input Error",
                message: inputError,
                isRU: isRU
            )
        }

        if let res = condensationResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Запас до точки росы" : "Dew-Point Margin",
                    value: EngineeringFormatting.formatNumber(out.marginAboveDewPoint.value(in: .kelvinDelta), decimals: 2, language: lang),
                    unit: isRU ? "К" : "ΔK",
                    status: res.status,
                    subtitle: out.isFrosting
                        ? (isRU ? "Риск обмерзания / инея" : "Frost / icing risk")
                        : (out.isCondensing ? (isRU ? "Риск конденсации" : "Condensation risk") : (isRU ? "Безопасный запас" : "Safe margin")),
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Точка росы (T_dew)" : "Dew Point (T_dew)",
                        value: EngineeringFormatting.formatNumber(out.dewPointTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T поверхности" : "Surface Temp",
                        value: EngineeringFormatting.formatNumber(out.surfaceTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Конденсация" : "Condensing",
                        value: out.isCondensing ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.isCondensing ? .warning : .valid
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Иней / обмерзание" : "Frosting",
                        value: out.isFrosting ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.isFrosting ? .warning : .valid
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Defrost Energy Estimator

    @ViewBuilder
    private func defrostSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Тип оттайки" : "Defrost Method", selection: $defrostMethod) {
                ForEach(DefrostMethodKind.allCases, id: \.self) { m in
                    Text(localizedDefrostMethod(m, isRU: isRU)).tag(m)
                }
            }
            .pickerStyle(.segmented)

            NumericQuantityField(label: isRU ? "Мощность оттайки" : "Defrost Power", unit: isRU ? "кВт" : "kW", text: $defrostPowerKWText)
            NumericQuantityField(label: isRU ? "Циклов в сутки" : "Cycles / Day", unit: isRU ? "1/сут" : "1/d", text: $defrostCyclesText)
            NumericQuantityField(label: isRU ? "Длительность цикла" : "Cycle Duration", unit: isRU ? "мин" : "min", text: $defrostCycleMinText)
            NumericQuantityField(label: isRU ? "Потери с дренажом" : "Drain Loss", unit: "%", text: $defrostDrainLossPctText)

            Button {
                runDefrost()
            } label: {
                Text(isRU ? "Рассчитать энергию оттайки" : "Estimate Defrost Energy")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = defrostResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Суточная э/э оттайки" : "Daily Defrost Energy",
                    value: EngineeringFormatting.formatNumber(out.dailyElectricalEnergy.value(in: .kilowattHour), decimals: 2, language: lang),
                    unit: isRU ? "кВт·ч" : "kWh",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Суммарное время / сутки" : "Total Daily Duration",
                        value: EngineeringFormatting.formatNumber(out.totalDailyDuration.value(in: .minute), decimals: 1, language: lang),
                        unit: isRU ? "мин" : "min"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Тепло в камеру" : "Heat Added to Room",
                        value: EngineeringFormatting.formatNumber(out.dailyHeatAddedToRoom.value(in: .kilowattHour), decimals: 2, language: lang),
                        unit: isRU ? "кВт·ч (тепл.)" : "kWh_th"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Средняя доп. нагрузка" : "Avg Cooling Load",
                        value: EngineeringFormatting.formatNumber(out.equivalentAverageCoolingLoad.value(in: .kilowatt), decimals: 3, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Heat Recovery Estimator

    @ViewBuilder
    private func heatRecoverySection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Расход хладагента" : "Ref. Mass Flow", unit: isRU ? "кг/с" : "kg/s", text: $hrMassFlowKgSText)
            NumericQuantityField(label: "h_in", unit: isRU ? "кДж/кг" : "kJ/kg", text: $hrInletEnthalpyKJkgText)
            NumericQuantityField(label: "h_out", unit: isRU ? "кДж/кг" : "kJ/kg", text: $hrOutletEnthalpyKJkgText)
            NumericQuantityField(label: isRU ? "T входа х/а" : "Ref. Inlet T", unit: "°C", text: $hrRefInletTempCText)
            NumericQuantityField(label: isRU ? "КПД рекуперации" : "Recovery Efficiency", unit: "%", text: $hrEfficiencyPctText)
            NumericQuantityField(label: isRU ? "T воды вход" : "Water Inlet T", unit: "°C", text: $hrWaterInletTempCText)
            NumericQuantityField(label: isRU ? "T воды выход" : "Water Outlet T", unit: "°C", text: $hrWaterOutletTempCText)
            NumericQuantityField(label: "cp (water)", unit: isRU ? "кДж/(кг·К)" : "kJ/(kg·K)", text: $hrWaterCpKJkgKText)

            Button {
                runHeatRecovery()
            } label: {
                Text(isRU ? "Рассчитать рекуперацию" : "Estimate Heat Recovery")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = hrResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Утилизированная мощность" : "Recovered Thermal Power",
                    value: EngineeringFormatting.formatNumber(out.recoveredThermalPower.value(in: .kilowatt), decimals: 2, language: lang),
                    unit: isRU ? "кВт (тепл.)" : "kW (th)",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Доступное тепло х/а" : "Available Ref. Heat",
                        value: EngineeringFormatting.formatNumber(out.availableRefrigerantHeat.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Расход воды ГВС" : "Water Mass Flow",
                        value: EngineeringFormatting.formatNumber(out.waterMassFlow.value(in: .kgPerHour), decimals: 1, language: lang),
                        unit: isRU ? "кг/ч" : "kg/h"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Нагрев воды (ΔT)" : "Water Temp Rise",
                        value: EngineeringFormatting.formatNumber(out.waterTempRise.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Недогрев (горячий конец)" : "Hot-End Approach",
                        value: EngineeringFormatting.formatNumber(out.hotEndApproach.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Energy Tariff Estimator (RF 2-Zone)

    @ViewBuilder
    private func tariffSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Средняя эл. мощность" : "Avg Electrical Power", unit: isRU ? "кВт (эл.)" : "kW (el)", text: $tariffPowerKWText)
            NumericQuantityField(label: isRU ? "Коэфф. загрузки" : "Duty Cycle", unit: "%", text: $tariffDutyPctText)
            EngineeringDivider(label: isRU ? "Зона «День»" : "Day Zone")
            NumericQuantityField(label: isRU ? "Часов в сутки" : "Hours / Day", unit: isRU ? "ч" : "h", text: $tariffDayHoursText)
            NumericQuantityField(label: isRU ? "Тариф «День»" : "Day Rate", unit: isRU ? "руб/кВт·ч" : "RUB/kWh", text: $tariffDayRateText)
            EngineeringDivider(label: isRU ? "Зона «Ночь»" : "Night Zone")
            NumericQuantityField(label: isRU ? "Часов в сутки" : "Hours / Day", unit: isRU ? "ч" : "h", text: $tariffNightHoursText)
            NumericQuantityField(label: isRU ? "Тариф «Ночь»" : "Night Rate", unit: isRU ? "руб/кВт·ч" : "RUB/kWh", text: $tariffNightRateText)

            Button {
                runTariff()
            } label: {
                Text(isRU ? "Рассчитать стоимость э/э" : "Estimate Electricity Cost")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = tariffResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Годовая стоимость э/э" : "Annual Electricity Cost",
                    value: EngineeringFormatting.formatNumber(out.totalAnnualCost.amount, decimals: 0, language: lang),
                    unit: out.currency.rawValue,
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Суточная стоимость" : "Daily Cost",
                        value: EngineeringFormatting.formatNumber(out.totalDailyCost.amount, decimals: 2, language: lang),
                        unit: out.currency.rawValue
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Суточное потребление" : "Daily Energy",
                        value: EngineeringFormatting.formatNumber(out.totalDailyEnergy.value(in: .kilowattHour), decimals: 2, language: lang),
                        unit: isRU ? "кВт·ч" : "kWh"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Годовое потребление" : "Annual Energy",
                        value: EngineeringFormatting.formatNumber(out.totalAnnualEnergy.value(in: .kilowattHour), decimals: 0, language: lang),
                        unit: isRU ? "кВт·ч" : "kWh"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Средневзв. тариф" : "Blended Rate",
                        value: EngineeringFormatting.formatNumber(out.effectiveBlendedRate.perKWh, decimals: 2, language: lang),
                        unit: isRU ? "\(out.currency.rawValue)/кВт·ч" : "\(out.currency.rawValue)/kWh"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Oil Return Velocity Checker

    @ViewBuilder
    private func oilReturnSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Участок линии" : "Line Orientation", selection: $oilOrientation) {
                Text(isRU ? "Горизонт." : "Horizontal").tag(SuctionLineOrientation.horizontal)
                Text(isRU ? "Вертик. подъём" : "Vertical Riser").tag(SuctionLineOrientation.verticalRiser)
            }
            .pickerStyle(.segmented)

            NumericQuantityField(
                label: isRU ? "Расход хладагента" : "Ref. Mass Flow",
                unit: isRU ? "кг/с" : "kg/s",
                text: $oilMassFlowText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Плотность пара" : "Vapor Density",
                unit: isRU ? "кг/м³" : "kg/m³",
                text: $oilVaporDensityText
            )
            NumericQuantityField(
                label: isRU ? "Внутр. диаметр" : "Inner Diameter",
                unit: isRU ? "мм" : "mm",
                text: $oilInnerDiaMMText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Мин. скорость масла" : "Min Oil-Return v",
                unit: isRU ? "м/с" : "m/s",
                text: $oilMinVelText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Макс. скорость (опц.)" : "Max Velocity (opt.)",
                unit: isRU ? "м/с" : "m/s",
                text: $oilMaxVelText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )

            Button {
                runOilReturn()
            } label: {
                Text(isRU ? "Проверить возврат масла" : "Check Oil Return")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = oilResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Скорость пара" : "Vapor Velocity",
                    value: EngineeringFormatting.formatNumber(out.vaporVelocity.value(in: .metersPerSecond), decimals: 2, language: lang),
                    unit: isRU ? "м/с" : "m/s",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Возврат масла" : "Oil Return OK",
                        value: out.meetsOilReturnCriterion ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.meetsOilReturnCriterion ? .valid : .warning
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Мин. требуемая" : "Min Required",
                        value: EngineeringFormatting.formatNumber(out.minRequiredVelocity.value(in: .metersPerSecond), decimals: 2, language: lang),
                        unit: isRU ? "м/с" : "m/s"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Площадь сечения" : "Cross-Section Area",
                        value: EngineeringFormatting.formatNumber(out.crossSectionArea.value(in: .squareMillimeter), decimals: 1, language: lang),
                        unit: isRU ? "мм²" : "mm²"
                    )
                    if let exceeds = out.exceedsMaxVelocity {
                        EngineeringKeyValueRow(
                            label: isRU ? "Превышение макс." : "Exceeds Max v",
                            value: exceeds ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                            status: exceeds ? .warning : .valid
                        )
                    }
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Liquid-Line Flash Gas Checker

    @ViewBuilder
    private func flashGasSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker(isRU ? "Хладагент" : "Refrigerant", selection: $fgRefrigerant) {
                    ForEach(Refrigerant.allCases, id: \.self) { ref in
                        Text(ref.rawValue).tag(ref)
                    }
                }
                .pickerStyle(.menu)
                HelpInfoButton(help: EngineeringHelpCatalog.en378Safety, isRU: isRU)
            }

            NumericQuantityField(
                label: isRU ? "P выхода конд." : "Cond. Outlet P",
                unit: isRU ? "бар (абс.)" : "bar(a)",
                text: $fgCondPressureBarAText,
                subtitle: isRU ? "Абсолютное давление" : "Absolute pressure",
                help: EngineeringHelpCatalog.pressureScale,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "T жидкости у ТРВ" : "Liquid Temp at TXV",
                unit: "°C",
                text: $fgLiquidTempCText,
                help: EngineeringHelpCatalog.subcooling,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Плотность жидк." : "Liquid Density",
                unit: isRU ? "кг/м³" : "kg/m³",
                text: $fgLiquidDensityText
            )
            NumericQuantityField(
                label: isRU ? "Потери на трение" : "Friction ΔP",
                unit: isRU ? "кПа" : "kPa",
                text: $fgFrictionKPaText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Вертик. подъём" : "Vertical Rise",
                unit: isRU ? "м" : "m",
                text: $fgVerticalRiseMText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )

            Button {
                runFlashGas()
            } label: {
                Text(isRU ? "Проверить вскипание" : "Check Flash Gas")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = fgResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Запас переохлаждения у ТРВ" : "Subcooling Margin at TXV",
                    value: EngineeringFormatting.formatNumber(out.subcoolingMarginAtValve.value(in: .kelvinDelta), decimals: 2, language: lang),
                    unit: isRU ? "К" : "ΔK",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Вскипание (flash gas)" : "Flash Gas",
                        value: out.hasFlashGas ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.hasFlashGas ? .warning : .valid
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "P на входе ТРВ" : "Valve Inlet P",
                        value: EngineeringFormatting.formatNumber(out.valveInletPressure.value(in: .bar), decimals: 2, language: lang),
                        unit: isRU ? "бар (абс.)" : "bar(a)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T пузырька у ТРВ" : "Bubble T at Valve",
                        value: EngineeringFormatting.formatNumber(out.bubbleTempAtValve.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Потери на подъём" : "Static Head ΔP",
                        value: EngineeringFormatting.formatNumber(out.staticHeadPressureDrop.value(in: .kilopascal), decimals: 2, language: lang),
                        unit: isRU ? "кПа" : "kPa"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Anti-Condensation Insulation Thickness Estimator

    @ViewBuilder
    private func insulationSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "T наружного воздуха" : "Ambient Temp", unit: "°C", text: $insAmbTempCText)
            NumericQuantityField(label: isRU ? "Отн. влажность (RH)" : "Relative Humidity", unit: "%", text: $insRHText)
            NumericQuantityField(label: isRU ? "T холодной пов." : "Cold Surface Temp", unit: "°C", text: $insColdTempCText)
            NumericQuantityField(label: isRU ? "Теплопроводность λ" : "Thermal Cond. λ", unit: isRU ? "Вт/(м·К)" : "W/(m·K)", text: $insLambdaText)
            NumericQuantityField(label: isRU ? "Коэфф. теплоотдачи h_out" : "External h_out", unit: isRU ? "Вт/(м²·К)" : "W/(m²·K)", text: $insHOutText)

            Button {
                runInsulation()
            } label: {
                Text(isRU ? "Рассчитать толщину изоляции" : "Estimate Insulation Thickness")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = insResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Мин. толщина изоляции" : "Minimum Thickness",
                    value: EngineeringFormatting.formatNumber(out.minimumThickness.value(in: .millimeter), decimals: 1, language: lang),
                    unit: isRU ? "мм" : "mm",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Точка росы (T_dew)" : "Dew Point (T_dew)",
                        value: EngineeringFormatting.formatNumber(out.dewPointTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Термическое сопр. R" : "Required R",
                        value: EngineeringFormatting.formatNumber(out.requiredThermalResistance.value(in: .squareMeterKelvinPerWatt), decimals: 3, language: lang),
                        unit: isRU ? "м²·К/Вт" : "m²·K/W"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Коэфф. теплопер. U" : "Overall U at L_min",
                        value: EngineeringFormatting.formatNumber(out.overallHeatTransferCoeffAtMinThickness.value(in: .wPerM2K), decimals: 3, language: lang),
                        unit: isRU ? "Вт/(м²·К)" : "W/(m²·K)"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Cold-Room Pull-Down Time Estimator

    @ViewBuilder
    private func pullDownSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Масса продукта" : "Product Mass", unit: isRU ? "кг" : "kg", text: $pdMassKgText)
            NumericQuantityField(label: isRU ? "Теплоёмкость cp" : "Specific Heat cp", unit: isRU ? "кДж/(кг·К)" : "kJ/(kg·K)", text: $pdCpKJkgKText)
            NumericQuantityField(label: isRU ? "Нач. температура" : "Initial Temp", unit: "°C", text: $pdInitTempCText)
            NumericQuantityField(label: isRU ? "Конеч. температура" : "Target Temp", unit: "°C", text: $pdTargetTempCText)
            NumericQuantityField(label: isRU ? "Мощность испар." : "Evap. Capacity", unit: isRU ? "кВт" : "kW", text: $pdEvapKWText)
            NumericQuantityField(label: isRU ? "Фон. теплоприток" : "Base Heat Load", unit: isRU ? "кВт" : "kW", text: $pdBaseKWText)

            Button {
                runPullDown()
            } label: {
                Text(isRU ? "Оценить время охлаждения" : "Estimate Pull-Down Time")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = pdResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Время выхода на режим" : "Pull-Down Duration",
                    value: EngineeringFormatting.formatNumber(out.pullDownDuration.value(in: .hour), decimals: 2, language: lang),
                    unit: isRU ? "ч" : "h",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Чистый запас холода" : "Net Cooling Power",
                        value: EngineeringFormatting.formatNumber(out.netCoolingPower.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт" : "kW"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Перепад температур" : "Temp Drop (ΔT)",
                        value: EngineeringFormatting.formatNumber(out.temperatureDrop.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Удельное тепло" : "Specific Energy",
                        value: EngineeringFormatting.formatNumber(out.specificSensibleEnergy.value(in: .kilojoulePerKg), decimals: 1, language: lang),
                        unit: isRU ? "кДж/кг" : "kJ/kg"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    // MARK: - Condenser Fouling Impact Estimator

    @ViewBuilder
    private func foulingSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Чистый U" : "Clean Overall U", unit: isRU ? "Вт/(м²·К)" : "W/(m²·K)", text: $foulCleanUText)
            NumericQuantityField(label: isRU ? "Сопр. загрязнения Rf" : "Fouling Rf", unit: isRU ? "м²·К/Вт" : "m²·K/W", text: $foulRfText)
            NumericQuantityField(label: isRU ? "Чистый LMTD" : "Clean LMTD", unit: isRU ? "К" : "ΔK", text: $foulCleanLMTDText)
            NumericQuantityField(label: isRU ? "Чувств. мощности" : "Power Sensitivity", unit: isRU ? "%/К" : "%/ΔK", text: $foulSensText)
            NumericQuantityField(label: isRU ? "Чистая мощность компр." : "Clean Comp. Power", unit: isRU ? "кВт" : "kW", text: $foulCleanPowerKWText)

            Button {
                runFouling()
            } label: {
                Text(isRU ? "Оценить потери" : "Estimate Fouling Impact")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = foulResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Рост T конденсации" : "Condensing Temp Rise",
                    value: EngineeringFormatting.formatNumber(out.condensingTempRise.value(in: .kelvinDelta), decimals: 2, language: lang),
                    unit: isRU ? "К" : "ΔK",
                    status: res.status,
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Загрязнённый U" : "Fouled Overall U",
                        value: EngineeringFormatting.formatNumber(out.fouledOverallU.value(in: .wPerM2K), decimals: 1, language: lang),
                        unit: isRU ? "Вт/(м²·К)" : "W/(m²·K)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Перерасход мощности" : "Power Penalty",
                        value: EngineeringFormatting.formatNumber(out.powerPenaltyPercent.percent, decimals: 1, language: lang),
                        unit: "%"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Доп. мощность" : "Additional Power",
                        value: EngineeringFormatting.formatNumber(out.additionalCompressorPower.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт" : "kW"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Новая мощность" : "Fouled Power",
                        value: EngineeringFormatting.formatNumber(out.fouledCompressorPower.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт" : "kW"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    public static func formatShareSummary(
        title: String,
        standardRef: String,
        status: CalculationStatus,
        trace: CalculationTrace,
        engineerHeader: String?,
        isRU: Bool
    ) -> String {
        var lines: [String] = []
        lines.append("Refrigeration Toolbox — \(title) (\(standardRef))")
        if let header = engineerHeader, !header.isEmpty {
            lines.append(header)
        }

        let statusText: String
        switch status {
        case .valid:
            statusText = isRU ? "Действителен" : "Valid"
        case .warning:
            statusText = isRU ? "Предупреждение" : "Warning"
        case .blocked:
            statusText = isRU ? "Заблокирован" : "Blocked"
        }
        lines.append("\(isRU ? "Статус" : "Status"): \(statusText)")

        if !trace.inputs.isEmpty {
            lines.append("")
            lines.append(isRU ? "Исходные данные:" : "Inputs:")
            for input in trace.inputs {
                lines.append("- \(input.label): \(input.valueDisplay)")
            }
        }

        if !trace.blockers.isEmpty {
            lines.append("")
            lines.append(isRU ? "Блокировки:" : "Blockers:")
            for blocker in trace.blockers {
                lines.append("- [\(blocker.code)] \(blocker.message)")
            }
        }

        if status != .blocked {
            if !trace.steps.isEmpty {
                lines.append("")
                lines.append(isRU ? "Результаты / шаги:" : "Results / Steps:")
                for step in trace.steps {
                    lines.append("- \(step.description): \(step.resultDisplay)")
                }
            }
            if !trace.warnings.isEmpty {
                lines.append("")
                lines.append(isRU ? "Предупреждения:" : "Warnings:")
                for warning in trace.warnings {
                    lines.append("- [\(warning.code)] \(warning.message)")
                }
            }
        }

        if !trace.sources.isEmpty {
            lines.append("")
            lines.append(isRU ? "Источники:" : "Sources:")
            for src in trace.sources {
                if let version = src.version, !version.isEmpty {
                    lines.append("- \(src.documentCode) (\(version))")
                } else {
                    lines.append("- \(src.documentCode)")
                }
            }
        }

        return lines.joined(separator: "\n")
    }

    @ViewBuilder
    private func traceAndSources(_ trace: CalculationTrace, status: CalculationStatus, isRU: Bool) -> some View {
        EngineeringTraceSection(trace: trace, status: status, isRU: isRU)
        if !trace.sources.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(trace.sources.indices, id: \.self) { idx in
                    EngineeringSourceCitationRow(citation: trace.sources[idx])
                }
            }
            .engineeringCard()
        }
        Button {
            showReportExportSheet = true
        } label: {
            Label(
                isRU ? "Экспорт отчёта (PDF / HTML / JSON)" : "Export Report (PDF / HTML / JSON)",
                systemImage: "doc.richtext"
            )
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(AppTheme.accent)
        ShareLink(
            item: Self.formatShareSummary(
                title: isRU ? tool.titleRU : tool.titleEN,
                standardRef: tool.standardRef,
                status: status,
                trace: trace,
                engineerHeader: env.unitPreferences.formattedReportHeader,
                isRU: isRU
            )
        ) {
            Label(
                isRU ? "Поделиться протоколом расчёта" : "Share Calculation Summary",
                systemImage: "square.and.arrow.up"
            )
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
        .tint(AppTheme.accent)
    }

    // MARK: - Throwing Helpers (Isolated Outside @ViewBuilder)

    private func runDefrost() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<DefrostEnergyInput, Error> {
            let p = try ElectricalPower.kW(try parseFinite(defrostPowerKWText, label: "Defrost power (kW)"))
            let cyclesDouble = try parseFinite(defrostCyclesText, label: "Cycles / day")
            let dur = try TimeDuration(value: try parseFinite(defrostCycleMinText, label: "Cycle duration (min)"), unit: .minute)
            let drainFrac = try DimensionlessRatio(rawRatio: (try parseFinite(defrostDrainLossPctText, label: "Drain loss (%)")) / 100.0)
            return DefrostEnergyInput(
                mode: .detailed,
                method: defrostMethod,
                defrostPower: p,
                cyclesPerDay: Int(cyclesDouble.rounded()),
                cycleDuration: dur,
                drainLossFraction: drainFrac
            )
        }
        switch built {
        case .success(let input):
            defrostResult = DefrostEnergyEstimator().estimate(input: input)
        case .failure(let error):
            defrostResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runHeatRecovery() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<HeatRecoveryInput, Error> {
            let mDot = try MassFlow.kgPerSecond(try parseFinite(hrMassFlowKgSText, label: "Ref. mass flow (kg/s)"))
            let hIn = try Enthalpy(value: try parseFinite(hrInletEnthalpyKJkgText, label: "h_in (kJ/kg)"), unit: .kilojoulePerKg)
            let hOut = try Enthalpy(value: try parseFinite(hrOutletEnthalpyKJkgText, label: "h_out (kJ/kg)"), unit: .kilojoulePerKg)
            let tRef = try Temperature.celsius(try parseFinite(hrRefInletTempCText, label: "Ref. inlet T (°C)"))
            let eta = try Percentage(percent: try parseFinite(hrEfficiencyPctText, label: "Efficiency (%)"))
            let tWIn = try Temperature.celsius(try parseFinite(hrWaterInletTempCText, label: "Water inlet T (°C)"))
            let tWOut = try Temperature.celsius(try parseFinite(hrWaterOutletTempCText, label: "Water outlet T (°C)"))
            let cpW = try SpecificHeatCapacity(value: try parseFinite(hrWaterCpKJkgKText, label: "cp water"), unit: .kilojoulePerKgK)
            return HeatRecoveryInput(
                mode: .detailed,
                refrigerantMassFlow: mDot,
                refrigerantInletEnthalpy: hIn,
                refrigerantOutletEnthalpy: hOut,
                refrigerantInletTemp: tRef,
                recoveryEfficiency: eta,
                waterInletTemp: tWIn,
                waterOutletTemp: tWOut,
                waterSpecificHeat: cpW
            )
        }
        switch built {
        case .success(let input):
            hrResult = HeatRecoveryEstimator().estimate(input: input)
        case .failure(let error):
            hrResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runTariff() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<EnergyTariffInput, Error> {
            let p = try ElectricalPower.kW(try parseFinite(tariffPowerKWText, label: "Avg power (kW)"))
            let duty = try Percentage(percent: try parseFinite(tariffDutyPctText, label: "Duty cycle (%)"))
            let dayH = try TimeDuration.hours(try parseFinite(tariffDayHoursText, label: "Day hours"))
            let dayRate = try EnergyCostRate(perKWh: try parseFinite(tariffDayRateText, label: "Day rate"), currency: .rub)
            let nightH = try TimeDuration.hours(try parseFinite(tariffNightHoursText, label: "Night hours"))
            let nightRate = try EnergyCostRate(perKWh: try parseFinite(tariffNightRateText, label: "Night rate"), currency: .rub)
            return EnergyTariffInput(
                mode: .detailed,
                scheme: .twoZoneDayNight,
                averageElectricalPower: p,
                dutyCycle: duty,
                zones: [
                    TariffZoneSpec(kind: .day, label: "Day", hoursPerDay: dayH, rate: dayRate),
                    TariffZoneSpec(kind: .night, label: "Night", hoursPerDay: nightH, rate: nightRate)
                ],
                daysPerYear: 365
            )
        }
        switch built {
        case .success(let input):
            tariffResult = EnergyTariffEstimator().estimate(input: input)
        case .failure(let error):
            tariffResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runSHSC() {
        AppHaptics.impactLight()
        inputError = nil
        condensationResult = nil
        let built = Result<SuperheatSubcoolingInput, Error> {
            let pSuc = try AbsolutePressure.bar(try parseFinite(suctionPressureBarAbsText, label: "P suction (bar(a))"))
            let tSuc = try Temperature.celsius(try parseFinite(suctionLineTempCText, label: "T suction (°C)"))
            let pLiq = try AbsolutePressure.bar(try parseFinite(liquidPressureBarAbsText, label: "P liquid (bar(a))"))
            let tLiq = try Temperature.celsius(try parseFinite(liquidLineTempCText, label: "T liquid (°C)"))
            return SuperheatSubcoolingInput(
                mode: .detailed,
                refrigerant: refrigerant,
                suctionPressure: pSuc,
                suctionLineTemp: tSuc,
                liquidPressure: pLiq,
                liquidLineTemp: tLiq
            )
        }
        switch built {
        case .success(let input):
            shscResult = SuperheatSubcoolingAdvisor().diagnose(input: input, thermo: env.thermo)
        case .failure(let error):
            shscResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runCondensation() {
        AppHaptics.impactLight()
        inputError = nil
        shscResult = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<MoistureCondensationInput, Error> {
            let tAmb = try Temperature.celsius(try parseFinite(ambientTempCText, label: "Ambient T (°C)"))
            let rh = try Percentage(percent: try parseFinite(relativeHumidityPctText, label: "RH (%)"))
            let tSurf = try Temperature.celsius(try parseFinite(surfaceTempCText, label: "Surface T (°C)"))
            return MoistureCondensationInput(
                mode: .detailed,
                ambientDryBulbTemp: tAmb,
                ambientRelativeHumidity: rh,
                surfaceTemp: tSurf,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            condensationResult = MoistureCondensationChecker().check(input: input)
        case .failure(let error):
            condensationResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runOilReturn() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<OilReturnVelocityInput, Error> {
            let mDot = try MassFlow.kgPerSecond(try parseFinite(oilMassFlowText, label: "Mass flow (kg/s)"))
            let rho = try Density(value: try parseFinite(oilVaporDensityText, label: "Vapor density (kg/m³)"), unit: .kgPerCubicMeter)
            let dia = try Length.millimeter(try parseFinite(oilInnerDiaMMText, label: "Inner diameter (mm)"))
            let vMin = try Velocity(value: try parseFinite(oilMinVelText, label: "Min velocity (m/s)"), unit: .metersPerSecond)
            let maxTrimmed = oilMaxVelText.trimmingCharacters(in: .whitespacesAndNewlines)
            let vMax: Velocity? = maxTrimmed.isEmpty ? nil : try Velocity(value: try parseFinite(maxTrimmed, label: "Max velocity (m/s)"), unit: .metersPerSecond)
            return OilReturnVelocityInput(
                mode: .detailed,
                orientation: oilOrientation,
                massFlow: mDot,
                vaporDensity: rho,
                innerDiameter: dia,
                minRequiredVelocity: vMin,
                maxRecommendedVelocity: vMax
            )
        }
        switch built {
        case .success(let input):
            oilResult = OilReturnVelocityChecker().check(input: input)
        case .failure(let error):
            oilResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runFlashGas() {
        AppHaptics.impactLight()
        inputError = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<LiquidLineFlashGasInput, Error> {
            let pCond = try AbsolutePressure.bar(try parseFinite(fgCondPressureBarAText, label: "Cond. outlet P (bar(a))"))
            let tLiq = try Temperature.celsius(try parseFinite(fgLiquidTempCText, label: "Liquid temp (°C)"))
            let rhoLiq = try Density(value: try parseFinite(fgLiquidDensityText, label: "Liquid density (kg/m³)"), unit: .kgPerCubicMeter)
            let dpFric = try PressureDelta(value: try parseFinite(fgFrictionKPaText, label: "Friction ΔP (kPa)"), unit: .kilopascal)
            let rise = try Length.meter(try parseFinite(fgVerticalRiseMText, label: "Vertical rise (m)"))
            return LiquidLineFlashGasInput(
                mode: .detailed,
                refrigerant: fgRefrigerant,
                condenserOutletPressure: pCond,
                liquidTempAtValve: tLiq,
                liquidDensity: rhoLiq,
                frictionPressureDrop: dpFric,
                verticalRise: rise,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            fgResult = LiquidLineFlashGasChecker().check(input: input, thermo: env.thermo)
        case .failure(let error):
            fgResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runInsulation() {
        AppHaptics.impactLight()
        inputError = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<InsulationThicknessInput, Error> {
            let tAmb = try Temperature.celsius(try parseFinite(insAmbTempCText, label: "Ambient temp (°C)"))
            let rh = try Percentage(percent: try parseFinite(insRHText, label: "RH (%)"))
            let tCold = try Temperature.celsius(try parseFinite(insColdTempCText, label: "Cold surface temp (°C)"))
            let k = try ThermalConductivity(value: try parseFinite(insLambdaText, label: "Thermal conductivity λ"), unit: .wPerMK)
            let hOut = try HeatTransferCoeff.wPerM2K(try parseFinite(insHOutText, label: "External h_out"))
            return InsulationThicknessInput(
                mode: .detailed,
                ambientTemp: tAmb,
                ambientRelativeHumidity: rh,
                coldSurfaceTemp: tCold,
                thermalConductivity: k,
                externalHeatTransferCoeff: hOut,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            insResult = InsulationThicknessEstimator().estimate(input: input)
        case .failure(let error):
            insResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runPullDown() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<ColdRoomPullDownInput, Error> {
            let mass = try Mass(value: try parseFinite(pdMassKgText, label: "Product mass (kg)"), unit: .kilogram)
            let cp = try SpecificHeatCapacity(value: try parseFinite(pdCpKJkgKText, label: "cp (kJ/(kg·K))"), unit: .kilojoulePerKgK)
            let tInit = try Temperature.celsius(try parseFinite(pdInitTempCText, label: "Initial temp (°C)"))
            let tTarget = try Temperature.celsius(try parseFinite(pdTargetTempCText, label: "Target temp (°C)"))
            let qEvap = try ThermalPower.kW(try parseFinite(pdEvapKWText, label: "Evap. capacity (kW)"))
            let qBase = try ThermalPower.kW(try parseFinite(pdBaseKWText, label: "Base heat load (kW)"))
            return ColdRoomPullDownInput(
                mode: .detailed,
                productMass: mass,
                productSpecificHeat: cp,
                initialTemp: tInit,
                targetTemp: tTarget,
                evaporatorCapacity: qEvap,
                baseHeatLoad: qBase
            )
        }
        switch built {
        case .success(let input):
            pdResult = ColdRoomPullDownTimeEstimator().estimate(input: input)
        case .failure(let error):
            pdResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func runFouling() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<CondenserFoulingImpactInput, Error> {
            let uClean = try HeatTransferCoeff.wPerM2K(try parseFinite(foulCleanUText, label: "Clean U"))
            let rFoul = try ThermalResistance(value: try parseFinite(foulRfText, label: "Fouling Rf"), unit: .squareMeterKelvinPerWatt)
            let lmtd = try TemperatureDelta.kelvinDelta(try parseFinite(foulCleanLMTDText, label: "Clean LMTD"))
            let sens = try PowerPenaltySensitivity(percentPerKelvinDelta: try parseFinite(foulSensText, label: "Power sensitivity"))
            let pClean = try ElectricalPower.kW(try parseFinite(foulCleanPowerKWText, label: "Clean power (kW)"))
            return CondenserFoulingImpactInput(
                mode: .detailed,
                cleanOverallU: uClean,
                foulingResistance: rFoul,
                cleanLMTD: lmtd,
                powerPenaltySensitivity: sens,
                cleanCompressorPower: pClean
            )
        }
        switch built {
        case .success(let input):
            foulResult = CondenserFoulingImpactEstimator().estimate(input: input)
        case .failure(let error):
            foulResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - TXV / EEV Orifice Kv

    @ViewBuilder
    private func txvSizingSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Массовый расход" : "Mass Flow", unit: isRU ? "кг/с" : "kg/s", text: $txvMassFlowText)
            NumericQuantityField(label: isRU ? "Плотность жидкости" : "Liquid Density", unit: isRU ? "кг/м³" : "kg/m³", text: $txvLiquidDensityText)
            NumericQuantityField(label: isRU ? "Давление на входе" : "Inlet Pressure", unit: isRU ? "бар (абс.)" : "bar(a)", text: $txvInletPBarAText)
            NumericQuantityField(label: isRU ? "Давление на выходе" : "Outlet Pressure", unit: isRU ? "бар (абс.)" : "bar(a)", text: $txvOutletPBarAText)

            Button {
                runTXV()
            } label: {
                Text(isRU ? "Рассчитать Kv" : "Calculate Kv")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = txvResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Коэффициент расхода Kv" : "Flow Coefficient Kv",
                    value: EngineeringFormatting.formatNumber(out.kv.rawValue, decimals: 3, language: lang),
                    unit: isRU ? "м³/ч" : "m³/h",
                    status: res.status,
                    subtitle: "IEC 60534-2-1",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Перепад давления ΔP" : "Pressure Drop ΔP",
                        value: EngineeringFormatting.formatNumber(out.pressureDrop.value(in: .bar), decimals: 2, language: lang),
                        unit: isRU ? "бар" : "bar"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Объёмный расход жидкости" : "Liquid Volumetric Flow",
                        value: EngineeringFormatting.formatNumber(out.volumetricFlow.value(in: .cubicMetersPerHour), decimals: 3, language: lang),
                        unit: isRU ? "м³/ч" : "m³/h"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runTXV() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<EvaporatorValveSizingInput, Error> {
            let mDot = try MassFlow.kgPerSecond(try parseFinite(txvMassFlowText, label: "Mass flow (kg/s)"))
            let rho = try Density(value: try parseFinite(txvLiquidDensityText, label: "Liquid density (kg/m³)"), unit: .kgPerCubicMeter)
            let pIn = try AbsolutePressure.bar(try parseFinite(txvInletPBarAText, label: "Inlet pressure (bar(a))"))
            let pOut = try AbsolutePressure.bar(try parseFinite(txvOutletPBarAText, label: "Outlet pressure (bar(a))"))
            return EvaporatorValveSizingInput(
                mode: .detailed,
                massFlow: mDot,
                liquidDensity: rho,
                inletPressure: pIn,
                outletPressure: pOut
            )
        }
        switch built {
        case .success(let input):
            txvResult = EvaporatorSuperheatValveSizingEstimator().estimate(input: input)
        case .failure(let error):
            txvResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - PRV Sizing (EN 13136 / ASHRAE 15)

    @ViewBuilder
    private func prvSizingSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Хладагент" : "Refrigerant", selection: $prvRefrigerant) {
                ForEach(Refrigerant.allCases, id: \.self) { ref in
                    Text(ref.rawValue).tag(ref)
                }
            }
            NumericQuantityField(label: isRU ? "Наружный диаметр D" : "Vessel Diameter D", unit: isRU ? "м" : "m", text: $prvDiameterMText)
            NumericQuantityField(label: isRU ? "Длина сосуда L" : "Vessel Length L", unit: isRU ? "м" : "m", text: $prvLengthMText)
            NumericQuantityField(label: isRU ? "Коэффициент f (EN 13136)" : "Discharge Factor f", unit: isRU ? "кг/(с·м²)" : "kg/(s·m²)", text: $prvFactorText)
            Text(
                isRU
                    ? "Явный коэффициент f задаётся по таблице EN 13136 / ASHRAE 15 для выбранного хладагента (без скрытых подстановок)."
                    : "Enter explicit factor f from EN 13136 / ASHRAE 15 table for the selected refrigerant (zero hidden defaults)."
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            Button {
                runPRV()
            } label: {
                Text(isRU ? "Рассчитать ППК" : "Size PRV")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = prvResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Мин. расход сброса Q_m" : "Min. Discharge Flow Q_m",
                    value: EngineeringFormatting.formatNumber(out.minimumRequiredMassFlow.value(in: .kgPerSecond), decimals: 4, language: lang),
                    unit: isRU ? "кг/с" : "kg/s",
                    status: res.status,
                    subtitle: "Q_m = f · D · L (\(out.refrigerant.rawValue))",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Проекция D·L" : "Projected Area D·L",
                        value: EngineeringFormatting.formatNumber(out.projectedAreaDL.value(in: .squareMeter), decimals: 3, language: lang),
                        unit: isRU ? "м²" : "m²"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Наружная площадь цилиндра" : "External Cylinder Area",
                        value: EngineeringFormatting.formatNumber(out.externalCylindricalArea.value(in: .squareMeter), decimals: 3, language: lang),
                        unit: isRU ? "м²" : "m²"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runPRV() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<PressureReliefValveSizingInput, Error> {
            let d = try Length.meter(try parseFinite(prvDiameterMText, label: "Vessel diameter D (m)"))
            let l = try Length.meter(try parseFinite(prvLengthMText, label: "Vessel length L (m)"))
            let f = try PRVDischargeFactor(kgPerSM2: try parseFinite(prvFactorText, label: "Discharge factor f"))
            return PressureReliefValveSizingInput(
                mode: .detailed,
                refrigerant: prvRefrigerant,
                vesselDiameter: d,
                vesselLength: l,
                dischargeFactor: f
            )
        }
        switch built {
        case .success(let input):
            prvResult = PressureReliefValveSizingEstimator().estimate(input: input)
        case .failure(let error):
            prvResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - VFD & Altitude Derating (ISO 2533 / IEC 60034-1)

    @ViewBuilder
    private func vfdDeratingSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Номинальная мощность" : "Nominal Power", unit: isRU ? "кВт" : "kW", text: $derateNominalPowerKWText)
            NumericQuantityField(label: isRU ? "Номинальная частота" : "Nominal Frequency", unit: isRU ? "Гц" : "Hz", text: $derateNominalHzText)
            NumericQuantityField(label: isRU ? "Рабочая частота ЧРП" : "Actual VFD Frequency", unit: isRU ? "Гц" : "Hz", text: $derateActualHzText)
            NumericQuantityField(label: isRU ? "Мин. частота ЧРП" : "Min VFD Frequency", unit: isRU ? "Гц" : "Hz", text: $derateMinHzText)
            NumericQuantityField(label: isRU ? "Макс. частота ЧРП" : "Max VFD Frequency", unit: isRU ? "Гц" : "Hz", text: $derateMaxHzText)
            NumericQuantityField(label: isRU ? "Высота площадки" : "Site Altitude", unit: isRU ? "м" : "m", text: $derateAltitudeMText)
            NumericQuantityField(label: isRU ? "Температура воздуха" : "Ambient Temp", unit: "°C", text: $derateAmbientCText)

            Button {
                runVFDDerating()
            } label: {
                Text(isRU ? "Проверить ЧРП и высоту" : "Check VFD & Altitude")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = derateResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Мощность при частоте ЧРП" : "Frequency-Scaled Power",
                    value: EngineeringFormatting.formatNumber(out.frequencyScaledPower.value(in: .kilowatt), decimals: 2, language: lang),
                    unit: isRU ? "кВт" : "kW",
                    status: out.isWithinDeratedMotorLimit ? .valid : .warning,
                    subtitle: out.isWithinDeratedMotorLimit
                        ? (isRU ? "В пределах лимита охлаждения двигателя" : "Within derated motor cooling limit")
                        : (isRU ? "Превышен лимит охлаждения двигателя!" : "Exceeds derated motor cooling limit!"),
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Атмосферное давление" : "Site P_atm",
                        value: EngineeringFormatting.formatNumber(out.siteAtmosphericPressure.value(in: .bar), decimals: 4, language: lang),
                        unit: isRU ? "бар (абс.)" : "bar(a)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Коэфф. плотности воздуха" : "Air Density Ratio",
                        value: EngineeringFormatting.formatNumber(out.airDensityRatio.rawRatio, decimals: 3, language: lang)
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Допуст. мощность (высота)" : "Derated Motor Limit",
                        value: EngineeringFormatting.formatNumber(out.deratedMotorPowerLimit.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт" : "kW"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runVFDDerating() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<CompressorPowerDeratingInput, Error> {
            let pNom = try ElectricalPower.kW(try parseFinite(derateNominalPowerKWText, label: "Nominal power (kW)"))
            let fNom = try Frequency.hz(try parseFinite(derateNominalHzText, label: "Nominal frequency (Hz)"))
            let fAct = try Frequency.hz(try parseFinite(derateActualHzText, label: "Actual frequency (Hz)"))
            let fMin = try Frequency.hz(try parseFinite(derateMinHzText, label: "Min frequency (Hz)"))
            let fMax = try Frequency.hz(try parseFinite(derateMaxHzText, label: "Max frequency (Hz)"))
            let alt = try Length.meter(try parseFinite(derateAltitudeMText, label: "Site altitude (m)"))
            let tAmb = try Temperature.celsius(try parseFinite(derateAmbientCText, label: "Ambient temp (°C)"))
            return CompressorPowerDeratingInput(
                mode: .detailed,
                nominalPower: pNom,
                nominalFrequency: fNom,
                actualFrequency: fAct,
                minAllowedFrequency: fMin,
                maxAllowedFrequency: fMax,
                siteAltitude: alt,
                ambientTemp: tAmb
            )
        }
        switch built {
        case .success(let input):
            derateResult = CompressorPowerDeratingEstimator().estimate(input: input)
        case .failure(let error):
            derateResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Cooling Tower Approach (ASHRAE Ch. 40)

    @ViewBuilder
    private func coolingTowerSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Температура наружного воздуха (сухой)" : "Ambient Dry-Bulb Temp", unit: "°C", text: $ctDryBulbCText)
            NumericQuantityField(label: isRU ? "Относительная влажность RH" : "Ambient Relative Humidity", unit: "%", text: $ctRHText)
            NumericQuantityField(label: isRU ? "Вода на входе T_in" : "Water Inlet Temp T_in", unit: "°C", text: $ctWaterInCText)
            NumericQuantityField(label: isRU ? "Вода на выходе T_out" : "Water Outlet Temp T_out", unit: "°C", text: $ctWaterOutCText)
            NumericQuantityField(label: isRU ? "Массовый расход воды" : "Water Mass Flow", unit: isRU ? "кг/с" : "kg/s", text: $ctWaterMassFlowText)
            NumericQuantityField(label: isRU ? "Теплоёмкость воды cp" : "Water Specific Heat cp", unit: isRU ? "кДж/(кг·К)" : "kJ/(kg·K)", text: $ctWaterCpText)

            Button {
                runCoolingTower()
            } label: {
                Text(isRU ? "Рассчитать градирню" : "Calculate Cooling Tower")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = ctResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Подход к мокрому термометру" : "Approach to Wet-Bulb",
                    value: EngineeringFormatting.formatNumber(out.approach.value(in: .kelvinDelta), decimals: 2, language: lang),
                    unit: isRU ? "К" : "ΔK",
                    status: res.status,
                    subtitle: "ASHRAE Ch. 40 (T_out − T_wb)",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Мокрый термометр T_wb" : "Wet-Bulb Temp T_wb",
                        value: EngineeringFormatting.formatNumber(out.ambientWetBulbTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Перепад воды (Range)" : "Cooling Range",
                        value: EngineeringFormatting.formatNumber(out.coolingRange.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Теплосъём Q" : "Heat Rejection Q",
                        value: EngineeringFormatting.formatNumber(out.heatRejection.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт" : "kW"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runCoolingTower() {
        AppHaptics.impactLight()
        inputError = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<CoolingTowerInput, Error> {
            let tDB = try Temperature.celsius(try parseFinite(ctDryBulbCText, label: "Ambient dry-bulb (°C)"))
            let rh = try Percentage(percent: try parseFinite(ctRHText, label: "Relative humidity (%)"))
            let tIn = try Temperature.celsius(try parseFinite(ctWaterInCText, label: "Water inlet (°C)"))
            let tOut = try Temperature.celsius(try parseFinite(ctWaterOutCText, label: "Water outlet (°C)"))
            let mDot = try MassFlow.kgPerSecond(try parseFinite(ctWaterMassFlowText, label: "Water mass flow (kg/s)"))
            let cp = try SpecificHeatCapacity(value: try parseFinite(ctWaterCpText, label: "Water cp (kJ/kg·K)"), unit: .kilojoulePerKgK)
            return CoolingTowerInput(
                mode: .detailed,
                ambientDryBulbTemp: tDB,
                ambientRelativeHumidity: rh,
                waterInletTemp: tIn,
                waterOutletTemp: tOut,
                waterMassFlow: mDot,
                waterSpecificHeat: cp,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            ctResult = CoolingTowerApproachEstimator().estimate(input: input)
        case .failure(let error):
            ctResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Component-Level Refrigerant Charge (EN 378-1 / ASHRAE)

    @ViewBuilder
    private func refrigerantChargeSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Хладагент" : "Refrigerant", selection: $chgRefrigerant) {
                ForEach(Refrigerant.allCases, id: \.self) { ref in
                    Text(ref.rawValue).tag(ref)
                }
            }

            Text(isRU ? "Ресивер" : "Receiver")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            NumericQuantityField(label: isRU ? "Объём ресивера" : "Receiver Volume", unit: isRU ? "л" : "L", text: $chgRecVolLText)
            NumericQuantityField(label: isRU ? "Плотность в ресивере" : "Receiver Density", unit: isRU ? "кг/м³" : "kg/m³", text: $chgRecDensityText)
            NumericQuantityField(label: isRU ? "Коэфф. заполнения (0…1)" : "Fill Fraction (0…1)", unit: "", text: $chgRecFillText)

            Text(isRU ? "Конденсатор" : "Condenser")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            NumericQuantityField(label: isRU ? "Объём конденсатора" : "Condenser Volume", unit: isRU ? "л" : "L", text: $chgCondVolLText)
            NumericQuantityField(label: isRU ? "Плотность в конденсаторе" : "Condenser Density", unit: isRU ? "кг/м³" : "kg/m³", text: $chgCondDensityText)
            NumericQuantityField(label: isRU ? "Коэфф. заполнения (0…1)" : "Fill Fraction (0…1)", unit: "", text: $chgCondFillText)

            Text(isRU ? "Испаритель" : "Evaporator")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            NumericQuantityField(label: isRU ? "Объём испарителя" : "Evaporator Volume", unit: isRU ? "л" : "L", text: $chgEvapVolLText)
            NumericQuantityField(label: isRU ? "Плотность в испарителе" : "Evaporator Density", unit: isRU ? "кг/м³" : "kg/m³", text: $chgEvapDensityText)
            NumericQuantityField(label: isRU ? "Коэфф. заполнения (0…1)" : "Fill Fraction (0…1)", unit: "", text: $chgEvapFillText)

            Text(
                isRU
                    ? "Все коэффициенты заполнения задаются пользователем явно (без скрытых допущений)."
                    : "All volumetric fill fractions are explicit user inputs (zero hidden defaults)."
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            Button {
                runRefrigerantCharge()
            } label: {
                Text(isRU ? "Рассчитать заправку" : "Calculate Charge")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = chgResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Суммарная заправка" : "Total Refrigerant Charge",
                    value: EngineeringFormatting.formatNumber(out.totalCharge.value(in: .kilogram), decimals: 2, language: lang),
                    unit: isRU ? "кг" : "kg",
                    status: res.status,
                    subtitle: "EN 378-1 • \(out.refrigerant.rawValue)",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    ForEach(out.componentBreakdowns, id: \.kind) { comp in
                        EngineeringKeyValueRow(
                            label: comp.label,
                            value: "\(EngineeringFormatting.formatNumber(comp.refrigerantMass.value(in: .kilogram), decimals: 2, language: lang)) \(isRU ? "кг" : "kg") (\(EngineeringFormatting.formatNumber(comp.shareOfTotal.percent, decimals: 1, language: lang))%)"
                        )
                    }
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runRefrigerantCharge() {
        AppHaptics.impactLight()
        inputError = nil
        let isRU = env.unitPreferences.isRU
        let built = Result<RefrigerantChargeEstimateInput, Error> {
            let receiver = ChargeComponentInput(
                kind: .receiver,
                label: isRU ? "Ресивер" : "Receiver",
                internalVolume: try Volume(value: try parseFinite(chgRecVolLText, label: "Receiver volume (L)"), unit: .liter),
                refrigerantDensity: try Density(value: try parseFinite(chgRecDensityText, label: "Receiver density (kg/m³)"), unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: try parseFinite(chgRecFillText, label: "Receiver fill fraction"))
            )
            let condenser = ChargeComponentInput(
                kind: .condenser,
                label: isRU ? "Конденсатор" : "Condenser",
                internalVolume: try Volume(value: try parseFinite(chgCondVolLText, label: "Condenser volume (L)"), unit: .liter),
                refrigerantDensity: try Density(value: try parseFinite(chgCondDensityText, label: "Condenser density (kg/m³)"), unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: try parseFinite(chgCondFillText, label: "Condenser fill fraction"))
            )
            let evaporator = ChargeComponentInput(
                kind: .evaporator,
                label: isRU ? "Испаритель" : "Evaporator",
                internalVolume: try Volume(value: try parseFinite(chgEvapVolLText, label: "Evaporator volume (L)"), unit: .liter),
                refrigerantDensity: try Density(value: try parseFinite(chgEvapDensityText, label: "Evaporator density (kg/m³)"), unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: try parseFinite(chgEvapFillText, label: "Evaporator fill fraction"))
            )
            return RefrigerantChargeEstimateInput(
                mode: .detailed,
                refrigerant: chgRefrigerant,
                components: [receiver, condenser, evaporator]
            )
        }
        switch built {
        case .success(let input):
            chgResult = RefrigerantChargeEstimator().estimate(input: input)
        case .failure(let error):
            chgResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Pump Hydraulic Power (ISO 9906)

    @ViewBuilder
    private func pumpHydraulicPowerSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Объёмный расход" : "Volumetric Flow", unit: isRU ? "м³/ч" : "m³/h", text: $pumpFlowM3HText)
            NumericQuantityField(label: isRU ? "Напор ΔP" : "Pressure Rise ΔP", unit: isRU ? "бар" : "bar", text: $pumpDeltaPBarText)
            NumericQuantityField(label: isRU ? "КПД насоса" : "Pump Efficiency", unit: "%", text: $pumpEffPctText)
            NumericQuantityField(label: isRU ? "КПД двигателя" : "Motor Efficiency", unit: "%", text: $pumpMotorEffPctText)

            Button {
                runPumpPower()
            } label: {
                Text(isRU ? "Рассчитать мощность насоса" : "Calculate Pump Power")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = pumpResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Электрическая мощность" : "Electrical Input Power",
                    value: EngineeringFormatting.formatNumber(out.electricalPower.value(in: .kilowatt), decimals: 2, language: lang),
                    unit: isRU ? "кВт (эл.)" : "kW (el)",
                    status: res.status,
                    subtitle: "ISO 9906",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Гидравлическая мощность" : "Hydraulic Power",
                        value: EngineeringFormatting.formatNumber(out.hydraulicPower.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (гидр.)" : "kW (hyd)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Мощность на валу" : "Shaft Power",
                        value: EngineeringFormatting.formatNumber(out.shaftPower.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (вал)" : "kW (mech)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Суммарный КПД" : "Overall Efficiency",
                        value: EngineeringFormatting.formatNumber(out.overallEfficiency.percent, decimals: 1, language: lang),
                        unit: "%"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runPumpPower() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<PumpHydraulicPowerInput, Error> {
            let flow = try VolumeFlow(value: try parseFinite(pumpFlowM3HText, label: "Flow rate (m³/h)"), unit: .cubicMetersPerHour)
            let dP = try PressureDelta(value: try parseFinite(pumpDeltaPBarText, label: "Pressure rise (bar)"), unit: .bar)
            let etaP = try Percentage(percent: try parseFinite(pumpEffPctText, label: "Pump efficiency (%)"))
            let etaM = try Percentage(percent: try parseFinite(pumpMotorEffPctText, label: "Motor efficiency (%)"))
            return PumpHydraulicPowerInput(
                mode: .detailed,
                volumetricFlowRate: flow,
                pressureRise: dP,
                pumpEfficiency: etaP,
                motorEfficiency: etaM
            )
        }
        switch built {
        case .success(let input):
            pumpResult = PumpHydraulicPowerEstimator().estimate(input: input)
        case .failure(let error):
            pumpResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Subcooler / SLHX Effectiveness (ASHRAE)

    @ViewBuilder
    private func subcoolerSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Горячая жидкость, вход" : "Hot Liquid Inlet", unit: "°C", text: $scHotInCText)
            NumericQuantityField(label: isRU ? "Горячая жидкость, выход" : "Hot Liquid Outlet", unit: "°C", text: $scHotOutCText)
            NumericQuantityField(label: isRU ? "Холодный поток, вход" : "Cold Stream Inlet", unit: "°C", text: $scColdInCText)
            NumericQuantityField(label: isRU ? "Массовый расход жидкости" : "Liquid Mass Flow", unit: isRU ? "кг/с" : "kg/s", text: $scMassFlowText)
            NumericQuantityField(label: isRU ? "Теплоёмкость cp" : "Specific Heat cp", unit: isRU ? "кДж/(кг·К)" : "kJ/(kg·K)", text: $scCpText)

            Button {
                runSubcooler()
            } label: {
                Text(isRU ? "Рассчитать переохладитель" : "Calculate Subcooler")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = scResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Эффективность ε" : "Effectiveness ε",
                    value: EngineeringFormatting.formatNumber(out.effectiveness.percent, decimals: 1, language: lang),
                    unit: "%",
                    status: res.status,
                    subtitle: "ASHRAE SLHX",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Теплосъём переохлаждения" : "Subcooling Duty Q_sub",
                        value: EngineeringFormatting.formatNumber(out.subcoolingDuty.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Снижение температуры жидкости" : "Liquid Temp Drop ΔT_h",
                        value: EngineeringFormatting.formatNumber(out.hotTempDrop.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Подход на холодном конце" : "Cold-End Approach",
                        value: EngineeringFormatting.formatNumber(out.coldEndApproach.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: isRU ? "К" : "ΔK"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runSubcooler() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<SubcoolerEffectivenessInput, Error> {
            let tHIn = try Temperature.celsius(try parseFinite(scHotInCText, label: "Hot liquid inlet (°C)"))
            let tHOut = try Temperature.celsius(try parseFinite(scHotOutCText, label: "Hot liquid outlet (°C)"))
            let tCIn = try Temperature.celsius(try parseFinite(scColdInCText, label: "Cold stream inlet (°C)"))
            let mDot = try MassFlow.kgPerSecond(try parseFinite(scMassFlowText, label: "Mass flow (kg/s)"))
            let cp = try SpecificHeatCapacity(value: try parseFinite(scCpText, label: "Specific heat (kJ/kg·K)"), unit: .kilojoulePerKgK)
            return SubcoolerEffectivenessInput(
                mode: .detailed,
                hotLiquidInletTemp: tHIn,
                hotLiquidOutletTemp: tHOut,
                coldStreamInletTemp: tCIn,
                hotLiquidMassFlow: mDot,
                hotLiquidSpecificHeat: cp
            )
        }
        switch built {
        case .success(let input):
            scResult = SubcoolerEffectivenessEstimator().estimate(input: input)
        case .failure(let error):
            scResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Thermal Expansion Vessel (EN 12828 / DIN 4807)

    @ViewBuilder
    private func expansionVesselSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Объём системы V_sys" : "System Volume V_sys", unit: isRU ? "л" : "L", text: $teSysVolLText)
            NumericQuantityField(label: isRU ? "Плотность (холодная)" : "Density (Cold)", unit: isRU ? "кг/м³" : "kg/m³", text: $teRhoColdText)
            NumericQuantityField(label: isRU ? "Плотность (горячая)" : "Density (Hot)", unit: isRU ? "кг/м³" : "kg/m³", text: $teRhoHotText)
            NumericQuantityField(label: isRU ? "Мин. давление P_min" : "Min Pressure P_min", unit: isRU ? "бар (абс.)" : "bar(a)", text: $tePMinBarAText)
            NumericQuantityField(label: isRU ? "Макс. давление P_max" : "Max Pressure P_max", unit: isRU ? "бар (абс.)" : "bar(a)", text: $tePMaxBarAText)

            Button {
                runExpansionVessel()
            } label: {
                Text(isRU ? "Рассчитать бак" : "Size Expansion Vessel")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = teResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Мин. объём бака V_min" : "Min. Vessel Volume V_min",
                    value: EngineeringFormatting.formatNumber(out.minimumVesselVolume.value(in: .liter), decimals: 1, language: lang),
                    unit: isRU ? "л" : "L",
                    status: res.status,
                    subtitle: "EN 12828 / DIN 4807",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Объём расширения V_exp" : "Expansion Volume V_exp",
                        value: EngineeringFormatting.formatNumber(out.expansionVolume.value(in: .liter), decimals: 2, language: lang),
                        unit: isRU ? "л" : "L"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Относит. расширение" : "Relative Expansion",
                        value: EngineeringFormatting.formatNumber(out.relativeExpansionFraction.rawRatio, decimals: 4, language: lang)
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Коэфф. заполнения бака" : "Acceptance Factor",
                        value: EngineeringFormatting.formatNumber(out.acceptanceFactor.rawRatio, decimals: 3, language: lang)
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runExpansionVessel() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<ThermalExpansionInput, Error> {
            let vSys = try Volume(value: try parseFinite(teSysVolLText, label: "System volume (L)"), unit: .liter)
            let rhoCold = try Density(value: try parseFinite(teRhoColdText, label: "Cold density (kg/m³)"), unit: .kgPerCubicMeter)
            let rhoHot = try Density(value: try parseFinite(teRhoHotText, label: "Hot density (kg/m³)"), unit: .kgPerCubicMeter)
            let pMin = try AbsolutePressure.bar(try parseFinite(tePMinBarAText, label: "Min pressure (bar(a))"))
            let pMax = try AbsolutePressure.bar(try parseFinite(tePMaxBarAText, label: "Max pressure (bar(a))"))
            return ThermalExpansionInput(
                mode: .detailed,
                systemVolume: vSys,
                densityAtColdTemp: rhoCold,
                densityAtHotTemp: rhoHot,
                minOperatingPressure: pMin,
                maxOperatingPressure: pMax
            )
        }
        switch built {
        case .success(let input):
            teResult = ThermalExpansionVolumeEstimator().estimate(input: input)
        case .failure(let error):
            teResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Insulated Pipe Heat Gain (ISO 12241)

    @ViewBuilder
    private func pipeHeatGainSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Наружный радиус трубы r_i" : "Pipe Outer Radius r_i", unit: isRU ? "мм" : "mm", text: $phgInnerRmmText)
            NumericQuantityField(label: isRU ? "Наружный радиус изоляции r_o" : "Insulation Outer Radius r_o", unit: isRU ? "мм" : "mm", text: $phgOuterRmmText)
            NumericQuantityField(label: isRU ? "Длина участка L" : "Pipe Length L", unit: isRU ? "м" : "m", text: $phgLengthMText)
            NumericQuantityField(label: isRU ? "Температура среды" : "Fluid Temp", unit: "°C", text: $phgFluidTempCText)
            NumericQuantityField(label: isRU ? "Температура окружающая" : "Ambient Temp", unit: "°C", text: $phgAmbTempCText)
            NumericQuantityField(label: isRU ? "Теплопроводность λ" : "Conductivity k", unit: isRU ? "Вт/(м·К)" : "W/(m·K)", text: $phgLambdaText)
            NumericQuantityField(label: isRU ? "Коэфф. теплоотдачи h_out" : "External h_out", unit: isRU ? "Вт/(м²·К)" : "W/(m²·K)", text: $phgHOutText)

            Button {
                runPipeHeatGain()
            } label: {
                Text(isRU ? "Рассчитать теплопритоки" : "Calculate Heat Gain")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = phgResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Суммарный тепловой поток" : "Total Heat Gain",
                    value: EngineeringFormatting.formatNumber(out.totalHeatGain.value(in: .kilowatt), decimals: 3, language: lang),
                    unit: isRU ? "кВт (тепл.)" : "kW (th)",
                    status: res.status,
                    subtitle: "ISO 12241",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Удельные потери / приток" : "Heat Gain per Meter",
                        value: EngineeringFormatting.formatNumber(out.heatGainPerMeter.value(in: .watt), decimals: 2, language: lang),
                        unit: isRU ? "Вт/м" : "W/m"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Толщина изоляции" : "Insulation Thickness",
                        value: EngineeringFormatting.formatNumber(out.insulationThickness.value(in: .millimeter), decimals: 1, language: lang),
                        unit: isRU ? "мм" : "mm"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Температура поверхности" : "Outer Surface Temp",
                        value: EngineeringFormatting.formatNumber(out.outerSurfaceTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runPipeHeatGain() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<PipeHeatGainInput, Error> {
            let rI = try Length(value: try parseFinite(phgInnerRmmText, label: "Pipe outer radius r_i (mm)"), unit: .millimeter)
            let rO = try Length(value: try parseFinite(phgOuterRmmText, label: "Insulation outer radius r_o (mm)"), unit: .millimeter)
            let len = try Length.meter(try parseFinite(phgLengthMText, label: "Pipe length (m)"))
            let tFluid = try Temperature.celsius(try parseFinite(phgFluidTempCText, label: "Fluid temp (°C)"))
            let tAmb = try Temperature.celsius(try parseFinite(phgAmbTempCText, label: "Ambient temp (°C)"))
            let k = try ThermalConductivity(value: try parseFinite(phgLambdaText, label: "Conductivity k (W/m·K)"), unit: .wPerMK)
            let hOut = try HeatTransferCoeff.wPerM2K(try parseFinite(phgHOutText, label: "External h_out (W/m²·K)"))
            return PipeHeatGainInput(
                mode: .detailed,
                pipeOuterRadius: rI,
                insulationOuterRadius: rO,
                pipeLength: len,
                fluidTemp: tFluid,
                ambientTemp: tAmb,
                insulationConductivity: k,
                externalHeatTransferCoeff: hOut
            )
        }
        switch built {
        case .success(let input):
            phgResult = PipeHeatGainEstimator().estimate(input: input)
        case .failure(let error):
            phgResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Ventilation / Infiltration Load (ASHRAE Ch. 18)

    @ViewBuilder
    private func ventilationLoadSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Расход воздуха" : "Airflow Rate", unit: isRU ? "м³/ч" : "m³/h", text: $ventFlowM3HText)
            NumericQuantityField(label: isRU ? "Наружный воздух T_out" : "Outdoor Dry-Bulb T_out", unit: "°C", text: $ventOutTCText)
            NumericQuantityField(label: isRU ? "Наружная влажность RH_out" : "Outdoor RH_out", unit: "%", text: $ventOutRHText)
            NumericQuantityField(label: isRU ? "Воздух в камере T_room" : "Room Dry-Bulb T_room", unit: "°C", text: $ventRoomTCText)
            NumericQuantityField(label: isRU ? "Влажность в камере RH_room" : "Room RH_room", unit: "%", text: $ventRoomRHText)

            Button {
                runVentilationLoad()
            } label: {
                Text(isRU ? "Рассчитать вентиляцию" : "Calculate Ventilation Load")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = ventResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Полная тепловая нагрузка" : "Total Cooling Load",
                    value: EngineeringFormatting.formatNumber(out.totalLoad.value(in: .kilowatt), decimals: 2, language: lang),
                    unit: isRU ? "кВт (тепл.)" : "kW (th)",
                    status: res.status,
                    subtitle: "ASHRAE Ch. 18",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Явная нагрузка" : "Sensible Load",
                        value: EngineeringFormatting.formatNumber(out.sensibleLoad.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Скрытая нагрузка (влага)" : "Latent Load",
                        value: EngineeringFormatting.formatNumber(out.latentLoad.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Расход сухого воздуха" : "Dry Air Mass Flow",
                        value: EngineeringFormatting.formatNumber(out.dryAirMassFlow.value(in: .kgPerSecond), decimals: 3, language: lang),
                        unit: isRU ? "кг/с" : "kg/s"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runVentilationLoad() {
        AppHaptics.impactLight()
        inputError = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<VentilationCoolingLoadInput, Error> {
            let flow = try VolumeFlow(value: try parseFinite(ventFlowM3HText, label: "Airflow (m³/h)"), unit: .cubicMetersPerHour)
            let tOut = try Temperature.celsius(try parseFinite(ventOutTCText, label: "Outdoor temp (°C)"))
            let rhOut = try Percentage(percent: try parseFinite(ventOutRHText, label: "Outdoor RH (%)"))
            let tRoom = try Temperature.celsius(try parseFinite(ventRoomTCText, label: "Room temp (°C)"))
            let rhRoom = try Percentage(percent: try parseFinite(ventRoomRHText, label: "Room RH (%)"))
            return VentilationCoolingLoadInput(
                mode: .detailed,
                volumetricFlowRate: flow,
                outdoorDryBulbTemp: tOut,
                outdoorRelativeHumidity: rhOut,
                roomDryBulbTemp: tRoom,
                roomRelativeHumidity: rhRoom,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            ventResult = VentilationCoolingLoadEstimator().estimate(input: input)
        case .failure(let error):
            ventResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Cooling Tower Water Balance (ASHRAE Ch. 40)

    @ViewBuilder
    private func coolingWaterBlowdownSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "Теплосброс градирни Q" : "Heat Rejection Q", unit: isRU ? "кВт (тепл.)" : "kW (th)", text: $cwHeatKWText)
            NumericQuantityField(label: isRU ? "Скрытая теплота h_fg" : "Latent Heat h_fg", unit: isRU ? "кДж/кг" : "kJ/kg", text: $cwHfgKJkgText)
            NumericQuantityField(label: isRU ? "Кратность упаривания COC (>1)" : "Cycles of Concentration COC (>1)", unit: "", text: $cwCOCText)
            NumericQuantityField(label: isRU ? "Каплеунос (drift)" : "Drift Loss Rate", unit: isRU ? "кг/с" : "kg/s", text: $cwDriftKgSText)
            Text(
                isRU
                    ? "h_fg, COC и каплеунос задаются явно без скрытых значений по умолчанию."
                    : "h_fg, COC, and drift loss are explicit user inputs (zero hidden defaults)."
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            Button {
                runCoolingWaterBlowdown()
            } label: {
                Text(isRU ? "Рассчитать баланс воды" : "Calculate Water Balance")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = cwResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Подпиточная вода" : "Make-Up Water Rate",
                    value: EngineeringFormatting.formatNumber(out.makeupWaterRate.value(in: .kgPerSecond), decimals: 4, language: lang),
                    unit: isRU ? "кг/с" : "kg/s",
                    status: res.status,
                    subtitle: "ASHRAE Ch. 40",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Испарение" : "Evaporation Rate",
                        value: EngineeringFormatting.formatNumber(out.evaporationRate.value(in: .kgPerSecond), decimals: 4, language: lang),
                        unit: isRU ? "кг/с" : "kg/s"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Продувка (blowdown)" : "Blowdown Rate",
                        value: EngineeringFormatting.formatNumber(out.blowdownRate.value(in: .kgPerSecond), decimals: 4, language: lang),
                        unit: isRU ? "кг/с" : "kg/s"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Каплеунос (drift)" : "Drift Loss Rate",
                        value: EngineeringFormatting.formatNumber(out.driftLossRate.value(in: .kgPerSecond), decimals: 4, language: lang),
                        unit: isRU ? "кг/с" : "kg/s"
                    )
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    private func runCoolingWaterBlowdown() {
        AppHaptics.impactLight()
        inputError = nil
        let built = Result<CoolingWaterBlowdownInput, Error> {
            let q = try ThermalPower.kW(try parseFinite(cwHeatKWText, label: "Heat rejection (kW)"))
            let hfg = try Enthalpy(value: try parseFinite(cwHfgKJkgText, label: "Latent heat h_fg (kJ/kg)"), unit: .kilojoulePerKg)
            let coc = try DimensionlessRatio(rawRatio: try parseFinite(cwCOCText, label: "Cycles of concentration"))
            let drift = try MassFlow.kgPerSecond(try parseFinite(cwDriftKgSText, label: "Drift loss (kg/s)"))
            return CoolingWaterBlowdownInput(
                mode: .detailed,
                heatRejection: q,
                latentHeatOfVaporization: hfg,
                cyclesOfConcentration: coc,
                driftLossRate: drift
            )
        }
        switch built {
        case .success(let input):
            cwResult = CoolingWaterBlowdownEstimator().estimate(input: input)
        case .failure(let error):
            cwResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    // MARK: - Multi-Room Load Diversity (ASHRAE Ch. 16 / SP 60)

    @ViewBuilder
    private func coolingLoadDiversitySection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach($divRooms) { $room in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        TextField(
                            isRU ? "Название камеры" : "Room name",
                            text: $room.name
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.subheadline.weight(.medium))

                        if divRooms.count > 1 {
                            Button(role: .destructive) {
                                let targetID = room.id
                                divRooms.removeAll { $0.id == targetID }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.subheadline)
                            }
                            .accessibilityLabel(isRU ? "Удалить камеру" : "Remove room")
                        }
                    }

                    NumericQuantityField(
                        label: isRU ? "Пиковая нагрузка" : "Peak Load",
                        unit: isRU ? "кВт (тепл.)" : "kW (th)",
                        text: $room.peakLoadKWText
                    )
                }
                .padding(.vertical, 4)
            }

            Button {
                let nextName = Self.nextDefaultRoomName(existing: divRooms, isRU: isRU)
                divRooms.append(
                    DiversityRoomRow(
                        name: nextName,
                        peakLoadKWText: "10.0"
                    )
                )
            } label: {
                Label(
                    isRU ? "Добавить камеру" : "Add Room",
                    systemImage: "plus.circle"
                )
                .font(.subheadline.weight(.medium))
            }
            .disabled(divRooms.count >= 16)

            NumericQuantityField(label: isRU ? "Коэфф. одновременности (0…1]" : "Diversity Factor (0…1]", unit: "", text: $divFactorText)
            Text(
                isRU
                    ? "Коэффициент одновременности задаётся пользователем явно (без скрытых значений). Поддерживается от 1 до 16 камер."
                    : "Diversity factor is an explicit user input (zero hidden defaults). Supports 1 to 16 rooms."
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            Button {
                runCoolingLoadDiversity()
            } label: {
                Text(isRU ? "Рассчитать нагрузку централи" : "Calculate Block Load")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(status: .blocked, title: isRU ? "Ошибка ввода" : "Input Error", message: inputError, isRU: isRU)
        }

        if let res = divResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")
            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Расчётная одновременная нагрузка" : "Simultaneous Design Load",
                    value: EngineeringFormatting.formatNumber(out.simultaneousDesignLoad.value(in: .kilowatt), decimals: 2, language: lang),
                    unit: isRU ? "кВт (тепл.)" : "kW (th)",
                    status: res.status,
                    subtitle: "ASHRAE Ch. 16 • SP 60",
                    isRU: isRU
                )
                VStack(spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Сумма пиковых нагрузок" : "Sum of Peak Loads",
                        value: EngineeringFormatting.formatNumber(out.sumOfPeakLoads.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Экономия за счёт одновременности" : "Peak Diversity Savings",
                        value: EngineeringFormatting.formatNumber(out.peakDiversitySavings.value(in: .kilowatt), decimals: 2, language: lang),
                        unit: isRU ? "кВт (тепл.)" : "kW (th)"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Наиболее нагруженная камера" : "Peak Load Room",
                        value: out.peakRoom.roomName
                    )
                    if !out.roomBreakdowns.isEmpty {
                        Divider()
                        ForEach(out.roomBreakdowns, id: \.roomId) { rb in
                            EngineeringKeyValueRow(
                                label: rb.roomName,
                                value: "\(EngineeringFormatting.formatNumber(rb.peakLoad.value(in: .kilowatt), decimals: 2, language: lang)) (\(EngineeringFormatting.formatNumber(rb.shareOfSum.percent, decimals: 1, language: lang))%)",
                                unit: isRU ? "кВт (тепл.)" : "kW (th)"
                            )
                        }
                    }
                }
                .engineeringCard()
            }
            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
    }

    public static func nextDefaultRoomName(existing: [DiversityRoomRow], isRU: Bool) -> String {
        let used = Set(existing.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        var n = 1
        while used.contains("камера \(n)") || used.contains("room \(n)") {
            n += 1
        }
        return isRU ? "Камера \(n)" : "Room \(n)"
    }

    public static func buildDiversityEntries(from rows: [DiversityRoomRow], isRU: Bool) throws -> [RoomCoolingLoadEntry] {
        try rows.enumerated().map { idx, row in
            let fallbackName = isRU ? "Камера \(idx + 1)" : "Room \(idx + 1)"
            let trimmed = row.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = trimmed.isEmpty ? fallbackName : trimmed
            let label = isRU ? "\(resolvedName) — нагрузка (кВт)" : "\(resolvedName) load (kW)"
            let kw = try Self.parseFiniteStatic(row.peakLoadKWText, label: label)
            return RoomCoolingLoadEntry(
                roomId: "r\(idx + 1)",
                roomName: resolvedName,
                peakLoad: try ThermalPower.kW(kw)
            )
        }
    }

    private func runCoolingLoadDiversity() {
        AppHaptics.impactLight()
        inputError = nil
        let isRU = env.unitPreferences.isRU
        let built = Result<CoolingLoadDiversityInput, Error> {
            let entries = try Self.buildDiversityEntries(from: divRooms, isRU: isRU)
            let factor = try DimensionlessRatio(
                rawRatio: try parseFinite(
                    divFactorText,
                    label: isRU ? "Коэфф. одновременности" : "Diversity factor"
                )
            )
            return CoolingLoadDiversityInput(
                mode: .detailed,
                rooms: entries,
                diversityFactor: factor
            )
        }
        switch built {
        case .success(let input):
            divResult = CoolingLoadDiversityEstimator().estimate(input: input)
        case .failure(let error):
            divResult = nil
            inputError = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    private func localizedDiagnosticState(_ state: RefrigerationDiagnosticState, isRU: Bool) -> String {
        switch state {
        case .normal:
            return isRU ? "Норма" : "Normal"
        case .undercharged:
            return isRU ? "Недозаправка" : "Undercharged"
        case .overcharged:
            return isRU ? "Перезаправка" : "Overcharged"
        case .liquidSluggingRisk:
            return isRU ? "Риск залива" : "Slugging Risk"
        case .restrictedExpansionOrFilter:
            return isRU ? "Засорение ТРВ / фильтра" : "TXV / Filter Restriction"
        case .condenserFoulingOrNonCondensables:
            return isRU ? "Загрязнение / неконденсир." : "Fouling / Non-Condensables"
        }
    }

    private func localizedDefrostMethod(_ method: DefrostMethodKind, isRU: Bool) -> String {
        switch method {
        case .electric:
            return isRU ? "ТЭН" : "Electric"
        case .hotGas:
            return isRU ? "Гор. газ" : "Hot Gas"
        case .offCycle:
            return isRU ? "Естеств." : "Off-Cycle"
        }
    }

    public static func buildDiagnosticReportBundle(
        sections: [ReportSourceSection],
        reportTitle: String,
        requestedKind: ReportDocumentKind,
        language: ReportLanguage,
        appVersion: String,
        coreVersion: String,
        catalog: ReportCatalogIdentity?,
        generatedAtISO: String
    ) -> ReportSourceBundle {
        ReportSourceBundle(
            projectId: nil,
            projectName: reportTitle,
            generatedAtISO: generatedAtISO,
            appVersion: appVersion,
            coreVersion: coreVersion,
            catalog: catalog,
            requestedKind: requestedKind,
            language: language,
            sections: sections
        )
    }

    public static func buildDiagnosticReportBundle(
        section: ReportSourceSection,
        requestedKind: ReportDocumentKind,
        language: ReportLanguage,
        appVersion: String,
        coreVersion: String,
        catalog: ReportCatalogIdentity?,
        generatedAtISO: String
    ) -> ReportSourceBundle {
        buildDiagnosticReportBundle(
            sections: [section],
            reportTitle: section.title,
            requestedKind: requestedKind,
            language: language,
            appVersion: appVersion,
            coreVersion: coreVersion,
            catalog: catalog,
            generatedAtISO: generatedAtISO
        )
    }

    private func buildCurrentReportSection(isRU: Bool) -> ReportSourceSection? {
        let title = isRU ? tool.titleRU : tool.titleEN
        switch tool.id {
        case "sh-sc-advisor":
            guard let res = shscResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptSuperheatSubcooling(res, title: title)
        case "condensation-checker":
            guard let res = condensationResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptMoistureCondensation(res, title: title)
        case "defrost-estimator":
            guard let res = defrostResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptDefrostEnergy(res, title: title)
        case "heat-recovery-estimator":
            guard let res = hrResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptHeatRecovery(res, title: title)
        case "energy-tariff-estimator":
            guard let res = tariffResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptEnergyTariff(res, title: title)
        case "oil-return-checker":
            guard let res = oilResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptOilReturnVelocity(res, title: title)
        case "flash-gas-checker":
            guard let res = fgResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptLiquidLineFlashGas(res, title: title)
        case "insulation-thickness":
            guard let res = insResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptInsulationThickness(res, title: title)
        case "pulldown-time":
            guard let res = pdResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptColdRoomPullDownTime(res, title: title)
        case "condenser-fouling":
            guard let res = foulResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptCondenserFoulingImpact(res, title: title)
        case "txv-eev-kv":
            guard let res = txvResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptEvaporatorValveSizing(res, title: title)
        case "prv-sizing":
            guard let res = prvResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptPressureReliefValveSizing(res, title: title)
        case "vfd-altitude-derating":
            guard let res = derateResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptCompressorPowerDerating(res, title: title)
        case "cooling-tower-approach":
            guard let res = ctResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptCoolingTowerApproach(res, title: title)
        case "refrigerant-charge":
            guard let res = chgResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptRefrigerantCharge(res, title: title)
        case "pump-hydraulic-power":
            guard let res = pumpResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptPumpHydraulicPower(res, title: title)
        case "subcooler-effectiveness":
            guard let res = scResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptSubcoolerEffectiveness(res, title: title)
        case "expansion-vessel-sizing":
            guard let res = teResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptThermalExpansionVolume(res, title: title)
        case "pipe-heat-gain":
            guard let res = phgResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptPipeHeatGain(res, title: title)
        case "ventilation-load":
            guard let res = ventResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptVentilationCoolingLoad(res, title: title)
        case "cooling-water-blowdown":
            guard let res = cwResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptCoolingWaterBlowdown(res, title: title)
        case "cooling-load-diversity":
            guard let res = divResult else { return nil }
            return try? DiagnosticsReportAdapters.adaptCoolingLoadDiversity(res, title: title)
        default:
            return nil
        }
    }

    private func parseFinite(_ text: String, label: String) throws -> Double {
        try Self.parseFiniteStatic(text, label: label)
    }

    private static func parseFiniteStatic(_ text: String, label: String) throws -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: label)
        }
        return value
    }
}

/// Editable room entry row for the Multi-Room Load Diversity diagnostic tool.
public struct DiversityRoomRow: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var peakLoadKWText: String

    public init(id: UUID = UUID(), name: String, peakLoadKWText: String) {
        self.id = id
        self.name = name
        self.peakLoadKWText = peakLoadKWText
    }
}

/// Branded PDF / HTML / JSON export sheet for any standalone diagnostic tool.
/// Mirrors `ReportExportSheet` and enforces `RV-05` / `RV-07` `.draft` watermarking
/// for blocked results or non-Pro accounts.
public struct DiagnosticReportExportSheet: View {
    public let sections: [ReportSourceSection]
    public let reportTitle: String
    public let fileIdentifier: String
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var requestedKind: ReportDocumentKind = .draft
    @State private var showPaywall: Bool = false

    public init(section: ReportSourceSection) {
        self.init(
            sections: [section],
            reportTitle: section.title,
            fileIdentifier: section.sectionId
        )
    }

    public init(sections: [ReportSourceSection], reportTitle: String, fileIdentifier: String) {
        self.sections = sections
        self.reportTitle = reportTitle
        self.fileIdentifier = fileIdentifier
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let isBlocked = sections.isEmpty || sections.contains(where: { $0.status == .blocked })
        let canFinal = !isBlocked && FeatureGate.canExportBrandedFinalPDF(tier: env.activeTier)
        let catalog = ReportCatalogIdentity(
            catalogVersion: env.activeCatalogPointer.catalogVersion,
            catalogSHA256: env.activeCatalogPointer.sha256,
            channel: env.activeCatalogPointer.channel
        )
        let bundle = DiagnosticToolDetailView.buildDiagnosticReportBundle(
            sections: sections,
            reportTitle: reportTitle,
            requestedKind: canFinal ? requestedKind : .draft,
            language: env.unitPreferences.language,
            appVersion: env.appVersion,
            coreVersion: env.coreVersion.stringValue,
            catalog: catalog,
            generatedAtISO: CanonicalTimestamp.format(Date())
        )

        NavigationStack {
            VStack(spacing: 12) {
                Picker(isRU ? "Тип отчёта" : "Report Kind", selection: $requestedKind) {
                    Text(isRU ? "Черновик (Draft)" : "Draft").tag(ReportDocumentKind.draft)
                    Text(isRU ? "Финальный (Final)" : "Final").tag(ReportDocumentKind.final)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if requestedKind == .final && isBlocked {
                    Label(
                        isRU
                            ? (sections.count > 1
                                ? "Один или несколько разделов заблокированы — отчёт будет помечен как ЧЕРНОВИК (RV-05/RV-07)."
                                : "Расчёт заблокирован — отчёт будет помечен как ЧЕРНОВИК (RV-05/RV-07).")
                            : (sections.count > 1
                                ? "One or more sections are blocked — report will be downgraded to DRAFT (RV-05/RV-07)."
                                : "Calculation is blocked — report will be downgraded to DRAFT (RV-05/RV-07)."),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusWarning)
                    .padding(.horizontal)
                }

                if requestedKind == .final && !FeatureGate.canExportBrandedFinalPDF(tier: env.activeTier) {
                    Button(isRU ? "Открыть Pro для финального бланка" : "Unlock Pro for Branded Final PDF") {
                        showPaywall = true
                    }
                    .buttonStyle(.borderedProminent)
                }

                switch buildDocument(from: bundle) {
                case .success(let doc):
                    if requestedKind == .final && canFinal && doc.reportKind == .draft {
                        Label(
                            isRU
                                ? "Отчёт понижен до ЧЕРНОВИКА по правилам RV-05 (пользовательские данные / неподтверждённые источники / предупреждения каталога)."
                                : "Report downgraded to DRAFT per RV-05 (user-supplied data / unverified sources / catalog warnings).",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusWarning)
                        .padding(.horizontal)
                    }

                    let pdfData = PDFReportRenderer.renderPDFData(
                        doc,
                        organizationHeader: env.unitPreferences.formattedReportHeader
                    )
                    PDFKitPreviewView(pdfData: pdfData)
                        .frame(maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal)

                    let safeId = Self.sanitizedFilenameComponent(fileIdentifier)
                    let baseName = "Report_\(safeId)_\(doc.reportKind.rawValue)"

                    HStack(spacing: 12) {
                        if let pdfURL = writeTempFile(data: pdfData, filename: "\(baseName).pdf") {
                            ShareLink(item: pdfURL) {
                                Label("PDF", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        let htmlData = HTMLReportExporter.export(doc)
                        if let htmlURL = writeTempFile(data: htmlData, filename: "\(baseName).html") {
                            ShareLink(item: htmlURL) {
                                Label("HTML", systemImage: "globe")
                            }
                            .buttonStyle(.bordered)
                        }

                        if let jsonData = try? CanonicalJSONReportExporter.export(doc, pretty: true),
                           let jsonURL = writeTempFile(data: jsonData, filename: "\(baseName).json") {
                            ShareLink(item: jsonURL) {
                                Label("JSON", systemImage: "curlybraces")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.bottom)

                case .failure(let error):
                    Spacer()
                    let message = EngineeringFormatting.localizedError(error, isRU: isRU)
                    Label(
                        isRU
                            ? "Не удалось сформировать отчёт: \(message)"
                            : "Unable to build report: \(message)",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.statusBlocked)
                    .multilineTextAlignment(.center)
                    .padding()
                    Spacer()
                }
            }
            .navigationTitle(isRU ? "Экспорт отчёта" : "Report Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRU ? "Закрыть" : "Close") { dismiss() }
                }
            }
            .sheet(isPresented: $showPaywall) {
                ProPaywallSheet()
            }
        }
    }

    private func buildDocument(from bundle: ReportSourceBundle) -> Result<EngineeringReportDocument, Error> {
        do {
            return .success(try ReportDocumentBuilder.build(from: bundle))
        } catch {
            return .failure(error)
        }
    }

    private static func sanitizedFilenameComponent(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = raw.unicodeScalars.map {
            ($0.isASCII && allowed.contains($0)) ? Character($0) : "_"
        }
        let result = String(cleaned)
        return result.isEmpty ? "report" : result
    }

    private func writeTempFile(data: Data, filename: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
