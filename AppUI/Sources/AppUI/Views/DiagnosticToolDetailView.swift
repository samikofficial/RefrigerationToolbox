import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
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

    @State private var inputError: String?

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
                    subtitle: "\(tool.estimatorType) • \(tool.standardRef)",
                    systemImage: tool.systemImage,
                    verificationLevel: tool.verificationLevel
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
        .navigationTitle(isRU ? tool.titleRU : tool.titleEN)
    }

    // MARK: - Superheat / Subcooling Advisor

    @ViewBuilder
    private func shscSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Хладагент" : "Refrigerant", selection: $refrigerant) {
                ForEach(Refrigerant.allCases, id: \.self) { ref in
                    Text(ref.rawValue).tag(ref)
                }
            }
            .pickerStyle(.menu)

            NumericQuantityField(label: isRU ? "P всас." : "P suction", unit: "bar(a)", text: $suctionPressureBarAbsText)
            NumericQuantityField(label: isRU ? "T всас." : "T suction", unit: "°C", text: $suctionLineTempCText)
            NumericQuantityField(label: isRU ? "P жидк." : "P liquid", unit: "bar(a)", text: $liquidPressureBarAbsText)
            NumericQuantityField(label: isRU ? "T жидк." : "T liquid", unit: "°C", text: $liquidLineTempCText)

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
                    value: out.primaryState.rawValue,
                    status: res.status,
                    subtitle: out.findings.map(\.rawValue).joined(separator: ", "),
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Перегрев (SH, dew)" : "Superheat (SH, dew)",
                        value: EngineeringFormatting.formatNumber(out.superheat.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: "ΔK",
                        status: res.status
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Переохлаждение (SC, bubble)" : "Subcooling (SC, bubble)",
                        value: EngineeringFormatting.formatNumber(out.subcooling.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: "ΔK",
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

            EngineeringTraceSection(trace: res.trace, status: res.status, isRU: isRU)

            if !res.trace.sources.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(res.trace.sources.indices, id: \.self) { idx in
                        EngineeringSourceCitationRow(citation: res.trace.sources[idx])
                    }
                }
                .engineeringCard()
            }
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
                    unit: "ΔK",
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

            EngineeringTraceSection(trace: res.trace, status: res.status, isRU: isRU)

            if !res.trace.sources.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(res.trace.sources.indices, id: \.self) { idx in
                        EngineeringSourceCitationRow(citation: res.trace.sources[idx])
                    }
                }
                .engineeringCard()
            }
        }
    }

    // MARK: - Defrost Energy Estimator

    @ViewBuilder
    private func defrostSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Тип оттайки" : "Defrost Method", selection: $defrostMethod) {
                ForEach(DefrostMethodKind.allCases, id: \.self) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)

            NumericQuantityField(label: isRU ? "Мощность оттайки" : "Defrost Power", unit: "kW", text: $defrostPowerKWText)
            NumericQuantityField(label: isRU ? "Циклов в сутки" : "Cycles / Day", unit: "1/d", text: $defrostCyclesText)
            NumericQuantityField(label: isRU ? "Длительность цикла" : "Cycle Duration", unit: "min", text: $defrostCycleMinText)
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
                        unit: "min"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Тепло в камеру" : "Heat Added to Room",
                        value: EngineeringFormatting.formatNumber(out.dailyHeatAddedToRoom.value(in: .kilowattHour), decimals: 2, language: lang),
                        unit: "kWh_th"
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
            NumericQuantityField(label: isRU ? "Расход хладагента" : "Ref. Mass Flow", unit: "kg/s", text: $hrMassFlowKgSText)
            NumericQuantityField(label: "h_in", unit: "kJ/kg", text: $hrInletEnthalpyKJkgText)
            NumericQuantityField(label: "h_out", unit: "kJ/kg", text: $hrOutletEnthalpyKJkgText)
            NumericQuantityField(label: isRU ? "T входа х/а" : "Ref. Inlet T", unit: "°C", text: $hrRefInletTempCText)
            NumericQuantityField(label: isRU ? "КПД рекуперации" : "Recovery Efficiency", unit: "%", text: $hrEfficiencyPctText)
            NumericQuantityField(label: isRU ? "T воды вход" : "Water Inlet T", unit: "°C", text: $hrWaterInletTempCText)
            NumericQuantityField(label: isRU ? "T воды выход" : "Water Outlet T", unit: "°C", text: $hrWaterOutletTempCText)
            NumericQuantityField(label: "cp (water)", unit: "kJ/(kg·K)", text: $hrWaterCpKJkgKText)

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
                        unit: "ΔK"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Недогрев (горячий конец)" : "Hot-End Approach",
                        value: EngineeringFormatting.formatNumber(out.hotEndApproach.value(in: .kelvinDelta), decimals: 1, language: lang),
                        unit: "ΔK"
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
            NumericQuantityField(label: isRU ? "Средняя эл. мощность" : "Avg Electrical Power", unit: "kW (el)", text: $tariffPowerKWText)
            NumericQuantityField(label: isRU ? "Коэфф. загрузки" : "Duty Cycle", unit: "%", text: $tariffDutyPctText)
            EngineeringDivider(label: isRU ? "Зона «День»" : "Day Zone")
            NumericQuantityField(label: isRU ? "Часов в сутки" : "Hours / Day", unit: "h", text: $tariffDayHoursText)
            NumericQuantityField(label: isRU ? "Тариф «День»" : "Day Rate", unit: "RUB/kWh", text: $tariffDayRateText)
            EngineeringDivider(label: isRU ? "Зона «Ночь»" : "Night Zone")
            NumericQuantityField(label: isRU ? "Часов в сутки" : "Hours / Day", unit: "h", text: $tariffNightHoursText)
            NumericQuantityField(label: isRU ? "Тариф «Ночь»" : "Night Rate", unit: "RUB/kWh", text: $tariffNightRateText)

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
                        unit: "\(out.currency.rawValue)/kWh"
                    )
                }
                .engineeringCard()
            }

            traceAndSources(res.trace, status: res.status, isRU: isRU)
        }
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
    }

    // MARK: - Throwing Helpers (Isolated Outside @ViewBuilder)

    private func runDefrost() {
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
            inputError = error.localizedDescription
        }
    }

    private func runHeatRecovery() {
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
            inputError = error.localizedDescription
        }
    }

    private func runTariff() {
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
            inputError = error.localizedDescription
        }
    }

    private func runSHSC() {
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
            inputError = error.localizedDescription
        }
    }

    private func runCondensation() {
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
            inputError = error.localizedDescription
        }
    }

    private func parseFinite(_ text: String, label: String) throws -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: label)
        }
        return value
    }
}
