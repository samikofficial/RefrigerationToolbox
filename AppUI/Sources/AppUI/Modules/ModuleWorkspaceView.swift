import CalculationCore
import CanonicalCoding
import CoreUnits
import Entitlements
import Foundation
import ReportEngine
import ReportEnginePDF
import SwiftUI
import ThermoEngine
#if canImport(UIKit)
import UIKit
#endif

/// Unified module workspace implementing `04-ios-appui-architecture.md` §3.2:
/// - Fast vs Detailed mode switch + non-dismissible `.fast` assumptions banner
/// - Typed inputs with explicit `bar(a)`/`bar(g)` & `dew`/`bubble`/`midpoint`
/// - `.blocked` zero-number guard (`output == nil` => ZERO numbers shown)
/// - Separate Thermal / Mechanical / Electrical power cards
/// - `CalculationTraceSheet` & `Swift Charts`
public struct ModuleWorkspaceView: View {
    public let section: EngineeringSection
    @Environment(AppEnvironment.self) private var env
    @State private var vm: ModuleWorkspaceViewModel
    @State private var showTraceSheet: Bool = false
    @State private var showReportSheet: Bool = false
    #if canImport(UIKit)
    @State private var copiedSwitchgearBrandRaw: String? = nil
    @State private var copyResetTask: Task<Void, Never>? = nil
    #endif

    public init(section: EngineeringSection) {
        self.section = section
        self._vm = State(initialValue: ModuleWorkspaceViewModel(activeModule: section.subModules[0]))
    }

    public static func formatSwitchgearSummary(
        rec: M13BrandSwitchgearRecommendation,
        isRU: Bool
    ) -> String {
        var lines: [String] = [
            rec.brand == .siemens ? "Siemens SIRIUS / SENTRON" : "ABB MS / AF / DS"
        ]
        if let msp = rec.motorStarterProtector {
            var line = "MSP: \(msp.orderNumber) (\(msp.frameSize))"
            if let legacy = msp.legacyOrderNumber {
                line += isRU ? " [замена \(legacy)]" : " [replaces \(legacy)]"
            }
            lines.append(line)
        }
        if let cont = rec.contactor {
            lines.append("\(isRU ? "Контактор" : "Contactor"): \(cont.orderNumber) × \(rec.contactorCount)")
        }
        if let r1 = rec.rcbo1PN {
            lines.append("RCBO 1P+N: \(r1.typeDesignation) (\(r1.orderNumber))")
        }
        if let r3 = rec.rcbo3PN {
            lines.append("RCBO 3P+N: \(r3.typeDesignation) (\(r3.orderNumber))")
        }
        return lines.joined(separator: "\n")
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        Form {
            if section.subModules.count > 1 {
                Section(isRU ? "Раздел" : "Sub-module") {
                    Picker("", selection: $vm.activeModule) {
                        ForEach(section.subModules, id: \.self) { mod in
                            Text(mod.humanTitle(isRU: isRU)).tag(mod)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }

            // 1. Calculation Mode Picker + Non-dismissible .fast Assumptions Banner
            Section {
                HStack(spacing: 8) {
                    Picker(isRU ? "Режим расчёта" : "Calculation Mode", selection: $vm.mode) {
                        Text(isRU ? "Быстрый" : "Fast").tag(CalculationMode.fast)
                        Text(isRU ? "Подробный" : "Detailed").tag(CalculationMode.detailed)
                    }
                    .pickerStyle(.segmented)
                    HelpInfoButton(
                        title: isRU ? "Режим расчёта" : "Calculation Mode",
                        summary: isRU
                            ? "«Быстрый» подставляет стандартные инженерные параметры методики (все допущения записываются в отчёт). «Подробный» требует ручного ввода всех исходных величин."
                            : "Fast mode uses standard normative defaults (logged transparently in the report). Detailed mode requires explicit entry of all inputs.",
                        typicalRange: isRU ? "Начните с «Быстрого», затем уточните в «Подробном»" : "Start with Fast, refine in Detailed",
                        engineeringNote: isRU ? "Оба режима используют одно и то же расчётное ядро." : "Both modes run the exact same core solver."
                    )
                }

                if vm.mode == .fast {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(
                                isRU
                                    ? "Стандартные параметры методики — доступны в отчёте"
                                    : "Standard method parameters applied — logged in report"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        if let trace = vm.payload?.trace, !trace.assumptions.isEmpty {
                            DisclosureGroup(isRU ? "Допущения (\(trace.assumptions.count))" : "Assumptions (\(trace.assumptions.count))") {
                                ForEach(trace.assumptions.indices, id: \.self) { idx in
                                    let a = trace.assumptions[idx]
                                    Text("• \(a.parameter): \(a.assumedValueDisplay) (\(a.normativeBasis))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .font(.caption2)
                            .tint(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // 2. Typed Inputs
            ModuleInputViews(vm: vm)

            if vm.activeModule == .m08 || vm.activeModule == .m11 {
                Section {
                    NavigationLink {
                        RetrofitComparisonView()
                    } label: {
                        Label(
                            isRU ? "Сравнить хладагенты и ретрофит" : "Side-by-Side Retrofit Comparison",
                            systemImage: "arrow.left.arrow.right.circle.fill"
                        )
                    }
                    if vm.activeModule == .m11 {
                        NavigationLink {
                            PTTableView()
                        } label: {
                            Label(
                                isRU ? "Таблица P/T и полевая линейка" : "Interactive P/T Table & Ruler",
                                systemImage: "tablecells.fill"
                            )
                        }
                    }
                }
            }

            // Action Button
            Section {
                Button {
                    AppHaptics.impactMedium()
                    vm.runCalculation(env: env)
                } label: {
                    HStack {
                        Spacer()
                        if vm.isCalculating {
                            ProgressView()
                                .padding(.trailing, 6)
                        }
                        Text(isRU ? "Рассчитать" : "Calculate")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(vm.isCalculating)
            }

            if let msg = vm.inputValidationMessage {
                Section {
                    Label(msg, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.statusBlocked)
                        .font(.subheadline)
                }
            }

            // 3. Results & Diagnostics (with .blocked ZERO-NUMBER GUARD)
            if let payload = vm.payload {
                resultSection(payload: payload, isRU: isRU)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("\(section.indexNumber). \(section.title(isRU: isRU))")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showTraceSheet) {
            if let trace = vm.payload?.trace {
                CalculationTraceSheet(trace: trace, isRU: isRU)
            }
        }
        .sheet(isPresented: $showReportSheet) {
            if let payload = vm.payload {
                ModuleReportShareSheet(payload: payload, env: env)
            }
        }
    }

    @ViewBuilder
    private func resultSection(payload: ModuleCalculatedPayload, isRU: Bool) -> some View {
        let trace = payload.trace

        // Status Banner
        Section(isRU ? "Статус расчёта" : "Calculation Status") {
            HStack {
                statusBadge(status: payload.status, isRU: isRU)
                Spacer()
                Button(isRU ? "Отчёт" : "Report") {
                    showReportSheet = true
                }
                .font(.caption.weight(.semibold))
                .padding(.trailing, 8)
                Button(isRU ? "Трассировка и источники" : "Trace & Sources") {
                    showTraceSheet = true
                }
                .font(.caption.weight(.semibold))
            }

            // ZERO-NUMBER GUARD: when .blocked or output == nil, NEVER render computed numbers!
            if payload.status == .blocked || !payload.hasOutput {
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        isRU ? "Расчёт заблокирован — результаты не отображаются" : "Calculation blocked — computed numbers suppressed",
                        systemImage: "xmark.octagon.fill"
                    )
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.statusBlocked)

                    ForEach(trace.blockers.indices, id: \.self) { idx in
                        let b = trace.blockers[idx]
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.code)
                                .font(.caption.monospaced().bold())
                                .foregroundStyle(AppTheme.statusBlocked)
                            Text(b.message)
                                .font(.caption)
                            if let param = b.affectedParameter {
                                Text(isRU ? "Параметр: \(param)" : "Parameter: \(param)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(.vertical, 4)
            }

            if !trace.warnings.isEmpty {
                DisclosureGroup(isRU ? "Предупреждения (\(trace.warnings.count))" : "Warnings (\(trace.warnings.count))") {
                    ForEach(trace.warnings.indices, id: \.self) { idx in
                        let w = trace.warnings[idx]
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.code)
                                .font(.caption.monospaced().bold())
                                .foregroundStyle(AppTheme.statusWarning)
                            Text(w.message)
                                .font(.caption)
                        }
                    }
                }
                .foregroundStyle(AppTheme.statusWarning)
            }
        }

        // Valid / Warning Results (only when output != nil and status != .blocked)
        if payload.status != .blocked && payload.hasOutput {
            typedOutputCards(payload: payload, isRU: isRU)
        }
    }

    @ViewBuilder
    private func typedOutputCards(payload: ModuleCalculatedPayload, isRU: Bool) -> some View {
        switch payload {
        case .m01(let res):
            if let out = res.output {
                let lang = env.unitPreferences.language
                let atm = env.unitPreferences.atmosphericReference
                let lpGaugeBar = out.compressorSuctionState.pressure.gauge(relativeTo: atm).value(in: .bar)
                let lpTempC = out.compressorSuctionState.temperature.value(in: .celsius)
                let hpGaugeBar = out.actualDischargeState.pressure.gauge(relativeTo: atm).value(in: .bar)
                let hpTempC = out.actualDischargeState.temperature.value(in: .celsius)

                Section {
                    HStack(spacing: 8) {
                        instrumentSummaryTile(
                            title: isRU ? "Низкое (LP)" : "Low Side (LP)",
                            primaryValue: "\(EngineeringFormatting.formatNumber(lpGaugeBar, decimals: 2, language: lang)) \(isRU ? "бар (изб.)" : "bar(g)")",
                            secondaryValue: "\(EngineeringFormatting.formatNumber(lpTempC, decimals: 1, language: lang)) °C",
                            color: AppTheme.lowPressure
                        )
                        instrumentSummaryTile(
                            title: isRU ? "Высокое (HP)" : "High Side (HP)",
                            primaryValue: "\(EngineeringFormatting.formatNumber(hpGaugeBar, decimals: 2, language: lang)) \(isRU ? "бар (изб.)" : "bar(g)")",
                            secondaryValue: "\(EngineeringFormatting.formatNumber(hpTempC, decimals: 1, language: lang)) °C",
                            color: AppTheme.highPressure
                        )
                        if let copEff = out.copEffective {
                            instrumentSummaryTile(
                                title: "COP",
                                primaryValue: EngineeringFormatting.cop(copEff, language: lang),
                                secondaryValue: isRU ? "эфф." : "eff.",
                                color: AppTheme.statusValid
                            )
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                }

                Section(isRU ? "Энергетический баланс" : "Energy Balance") {
                    powerCard(
                        title: isRU ? "Холод и тепло" : "Thermal Capacity",
                        color: .blue,
                        rows: [
                            (isRU ? "Уд. холодопроизводительность q₀" : "Specific Cooling q₀", "\(EngineeringFormatting.formatNumber(out.specificCoolingCapacity.value(in: .kilojoulePerKg), decimals: 2, language: lang)) \(isRU ? "кДж/кг" : "kJ/kg")"),
                            (isRU ? "Отвод тепла конденсатором Qk" : "Condenser Heat Rejection Qk", out.condenserHeatRejection.map { EngineeringFormatting.thermalPower($0, language: lang) } ?? "—")
                        ]
                    )
                    powerCard(
                        title: isRU ? "Механическая мощность вала" : "Shaft Power",
                        color: .teal,
                        rows: [
                            (isRU ? "Изоэнтропная мощность" : "Isentropic Power", out.isentropicCompressionPower.map { EngineeringFormatting.mechanicalPower($0, language: lang) } ?? "—"),
                            (isRU ? "Мощность на валу" : "Shaft Power", out.shaftPower.map { EngineeringFormatting.mechanicalPower($0, language: lang) } ?? "—")
                        ]
                    )
                    powerCard(
                        title: isRU ? "Электросеть" : "Electrical Input",
                        color: .purple,
                        rows: [
                            (isRU ? "Потребляемая эл. мощность" : "Electrical Input", out.electricalPowerInput.map { EngineeringFormatting.electricalPower($0, language: lang) } ?? "—"),
                            (isRU ? "Холодильный коэфф. COP (теор. / эфф.)" : "COP (theoretical / effective)", "\(EngineeringFormatting.cop(out.copTheoretical, language: lang)) / \(out.copEffective.map { EngineeringFormatting.cop($0, language: lang) } ?? "—")")
                        ]
                    )
                }

                Section(isRU ? "Диаграмма lg p - h" : "lg p - h Diagram") {
                    let dome: PHDomeCurve? = (env.thermo as? TabulatedCoolPropBackend).flatMap { tabulated in
                        try? PHCurveGenerator.generateDome(refrigerant: out.refrigerant, thermo: tabulated, sampleCount: 40)
                    }
                    PHDiagramChartView(
                        cycleOutput: out,
                        domeCurve: dome,
                        atmosphericReference: env.unitPreferences.atmosphericReference,
                        isRU: isRU
                    )
                    .frame(height: 280)
                }
            }

        case .m02(let res):
            if let out = res.output {
                Section(isRU ? "Теплопритоки камеры" : "Cold Room Heat Load") {
                    LabeledContent(isRU ? "Q₁ (Ограждения)" : "Q₁ (Transmission)", value: "\(fmt(out.q1Transmission.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Q₂ (Продукт)" : "Q₂ (Product)", value: "\(fmt(out.q2ProductCooling.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Q₃ (Инфильтрация)" : "Q₃ (Infiltration)", value: "\(fmt(out.q3Infiltration.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Q₄ (Эксплуатация)" : "Q₄ (Operational)", value: "\(fmt(out.q4Operational.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Q₅ (Оттайка)" : "Q₅ (Defrost)", value: "\(fmt(out.q5Defrost.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Требуемая Q₀" : "Required Equipment Q₀", value: "\(fmt(out.requiredEquipmentCapacity.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")")
                        .font(.headline)
                        .monospacedDigit()
                }
            }

        case .m03(let res):
            if let out = res.output {
                Section(isRU ? "Подобранные компрессоры" : "Selected Compressors") {
                    if out.acceptedCandidates.isEmpty {
                        Text(isRU ? "Нет подходящих моделей в каталоге для текущей рабочей точки." : "No matching catalog candidates for current operating point.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(out.acceptedCandidates, id: \.compressorId) { cand in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(cand.manufacturer.rawValue) \(cand.model)")
                                    .font(.headline)
                                let q0Str = fmt(cand.totalCoolingCapacity.value(in: .kilowatt), decimals: 2, isRU: isRU)
                                let pelStr = fmt(cand.totalPowerInput.value(in: .kilowatt), decimals: 2, isRU: isRU)
                                let copStr = fmt(cand.cop.rawValue, decimals: 2, isRU: isRU)
                                Text(
                                    isRU
                                        ? "Q₀ = \(q0Str) кВт | P_эл = \(pelStr) кВт (эл.) | COP = \(copStr)"
                                        : "Q₀ = \(q0Str) kW | P_el = \(pelStr) kW (el) | COP = \(copStr)"
                                )
                                    .font(.caption.monospacedDigit())
                            }
                        }
                    }
                }
                Section(isRU ? "Рабочий конверт компрессора" : "Compressor Operating Envelope") {
                    OperatingEnvelopeChartView(
                        evapTempC: Double(vm.evapTempText) ?? -10,
                        condTempC: Double(vm.condTempText) ?? 40,
                        reference: vm.tempReference,
                        isRU: isRU
                    )
                    .frame(height: 240)
                }
            }

        case .m03Grid(let res):
            if let out = res.output {
                Section(isRU ? "BITZER R410A (KP-101-2-RUS, ранжирование по COP)" : "BITZER R410A (KP-101-2-RUS, COP-ranked)") {
                    if out.accepted.isEmpty {
                        Text(isRU ? "Нет допустимых моделей BITZER R410A для заданной рабочей точки." : "No valid BITZER R410A candidates for the requested point.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(out.accepted, id: \.model) { cand in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("BITZER \(cand.model) ×\(cand.parallelCount)")
                                        .font(.headline)
                                    Spacer()
                                    Text("COP \(fmt(cand.cop.rawValue, decimals: 3, isRU: isRU))")
                                        .font(.subheadline.monospacedDigit().weight(.bold))
                                        .foregroundStyle(AppTheme.statusValid)
                                }
                                let q0Str = fmt(cand.totalCoolingCapacity.value(in: .kilowatt), decimals: 3, isRU: isRU)
                                let pelStr = fmt(cand.totalPowerInput.value(in: .kilowatt), decimals: 3, isRU: isRU)
                                Text(
                                    isRU
                                        ? "Q₀ = \(q0Str) кВт | P_эл = \(pelStr) кВт (эл.)"
                                        : "Q₀ = \(q0Str) kW | P_el = \(pelStr) kW (el)"
                                )
                                .font(.caption.monospacedDigit())
                                if let margin = cand.capacityMarginPercent {
                                    let mStr = fmt(margin.percent, decimals: 1, isRU: isRU)
                                    Text(isRU ? "Запас мощности: +\(mStr)%" : "Capacity margin: +\(mStr)%")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Text("src: \(cand.ratingProvenance.sourceId) • \(cand.ratingProvenance.interpolationKind.rawValue)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    if !out.rejected.isEmpty {
                        DisclosureGroup(isRU ? "Отклонённые модели (\(out.rejected.count))" : "Rejected Models (\(out.rejected.count))") {
                            ForEach(out.rejected.indices, id: \.self) { idx in
                                let rej = out.rejected[idx]
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(rej.model) [\(rej.errorCode)]")
                                        .font(.caption.monospaced().bold())
                                        .foregroundStyle(AppTheme.statusWarning)
                                    Text(rej.reason)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                Section(isRU ? "Рабочий конверт компрессора" : "Compressor Operating Envelope") {
                    OperatingEnvelopeChartView(
                        evapTempC: Double(vm.evapTempText) ?? -10,
                        condTempC: Double(vm.condTempText) ?? 40,
                        reference: vm.tempReference,
                        isRU: isRU
                    )
                    .frame(height: 240)
                }
            }

        case .m04(let res):
            if let out = res.output {
                Section(isRU ? "Теплообменник" : "Heat Exchanger") {
                    LabeledContent(isRU ? "Среднелогарифм. разность (LMTD)" : "LMTD", value: "\(fmt(out.lmtd.value(in: .kelvinDelta), decimals: 2, isRU: isRU)) \(isRU ? "К" : "ΔK")").monospacedDigit()
                    if let area = out.requiredArea {
                        LabeledContent(isRU ? "Требуемая площадь" : "Required Area", value: "\(fmt(area.value(in: .squareMeter), decimals: 2, isRU: isRU)) \(isRU ? "м²" : "m²")").monospacedDigit()
                    }
                    if let u = out.fouledOverallU {
                        LabeledContent(isRU ? "Коэфф. U (с загрязн.)" : "Overall U (fouled)", value: "\(fmt(u.value(in: .wPerM2K), decimals: 1, isRU: isRU)) \(isRU ? "Вт/(м²·К)" : "W/(m²·K)")").monospacedDigit()
                    }
                }
                if let rating = out.standardRatingAssessment {
                    Section(isRU ? "Эквивалент \(rating.condition.rawValue) и серии" : "\(rating.condition.rawValue) Equivalent & Series") {
                        LabeledContent(
                            isRU ? "Стандартный режим" : "Standard Condition",
                            value: rating.condition.rawValue
                        )
                        LabeledContent(
                            isRU ? "Эквивалентная номинальная Q" : "Equivalent Nominal Q",
                            value: "\(fmt(rating.equivalentNominalCapacity.value(in: .kilowatt), decimals: 2, isRU: isRU)) \(isRU ? "кВт" : "kW")"
                        )
                        .monospacedDigit()
                        if let fin = rating.recommendedFinSpacingMm {
                            LabeledContent(
                                isRU ? "Рекоменд. шаг ламелей" : "Recommended Fin Spacing",
                                value: fin
                            )
                        }
                        if rating.matchingSeries.isEmpty {
                            Text(
                                isRU
                                    ? "В локальном каталоге нет подтверждённых серий для \(out.refrigerant.rawValue) (без подмены хладагента)."
                                    : "No verified bundled series matches \(out.refrigerant.rawValue) (zero substitution)."
                            )
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusWarning)
                        } else {
                            ForEach(rating.matchingSeries) { series in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(series.manufacturer.rawValue) \(series.seriesCode)")
                                        .font(.caption.weight(.semibold))
                                    Text(isRU ? series.summaryRU : series.summaryEN)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        Text(
                            isRU
                                ? "Эквивалентная мощность \(rating.condition.rawValue). Точный подбор модели и габаритов выполняется по официальным листам Güntner GPC / thermofin® (без выдуманных кВт)."
                                : rating.catalogSelectionNote
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
            }

        case .m05(let res):
            if let out = res.output {
                Section(isRU ? "Трубопроводы" : "Piping Results") {
                    ForEach(out.lines, id: \.id) { line in
                        let roleLabel: String = {
                            switch line.role {
                            case .suction: return isRU ? "Всасывание" : "Suction"
                            case .discharge: return isRU ? "Нагнетание" : "Discharge"
                            case .liquid: return isRU ? "Жидкостная" : "Liquid"
                            }
                        }()
                        let oilLabel: String = {
                            switch line.oilReturnStatus {
                            case .notApplicable: return isRU ? "н/п" : "n/a"
                            case .ok: return isRU ? "Норма" : "OK"
                            case .insufficientVelocity: return isRU ? "Низкая скорость" : "Low velocity"
                            }
                        }()
                        VStack(alignment: .leading, spacing: 2) {
                            let vStr = fmt(line.velocityFullLoad.value(in: .metersPerSecond), decimals: 2, isRU: isRU)
                            let dpStr = fmt(line.pressureDrop.value(in: .bar), decimals: 3, isRU: isRU)
                            Text("\(line.id) (\(roleLabel))").font(.subheadline.bold())
                            Text(
                                isRU
                                    ? "v=\(vStr) м/с | ΔP=\(dpStr) Δбар | масло: \(oilLabel)"
                                    : "v=\(vStr) m/s | ΔP=\(dpStr) Δbar | oil: \(oilLabel)"
                            )
                            .font(.caption.monospacedDigit())
                        }
                    }
                }
            }

        case .m06(let res):
            if let out = res.output {
                Section(isRU ? "Ресивер и ТР ТС 032" : "Receiver & TR TS 032") {
                    LabeledContent(isRU ? "Мин. объём ресивера" : "Required Receiver Volume", value: "\(fmt(out.requiredReceiverVolume.value(in: .liter), decimals: 2, isRU: isRU)) \(isRU ? "л" : "L")").monospacedDigit()
                    LabeledContent(isRU ? "Расчётное давление (PS)" : "PS", value: "\(fmt(out.designGaugePressure.value(in: .bar), decimals: 2, isRU: isRU)) \(isRU ? "бар (изб.)" : "bar(g)")").monospacedDigit()
                    LabeledContent(isRU ? "Произведение PS·V" : "PS·V", value: "\(fmt(out.psVProduct.value(in: .barGaugeLiter), decimals: 1, isRU: isRU)) \(isRU ? "бар (изб.)·л" : "bar(g)·L")").monospacedDigit()
                    LabeledContent(isRU ? "Группа среды ТР ТС 032" : "TR TS 032 Group", value: "\(out.trTs032FluidGroup)")
                }
            }

        case .m07(let res):
            if let out = res.output {
                Section(isRU ? "2-ступ. цикл и ECO" : "Two-Stage & ECO") {
                    LabeledContent(isRU ? "Мощность вала (общ.)" : "Total Shaft Power", value: "\(fmt(out.totalShaftPower.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт (мех.)" : "kW (mech)")").monospacedDigit()
                    LabeledContent(isRU ? "Отвод тепла конденсатором" : "Condenser Heat Rejection", value: "\(fmt(out.condenserHeatRejection.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "COP системы (по валу)" : "System COP (shaft)", value: fmt(out.systemCopShaft.rawValue, decimals: 3, isRU: isRU)).monospacedDigit()
                    LabeledContent(isRU ? "COP (база 1-ступ.)" : "COP (1-stage baseline)", value: fmt(out.singleStageBaselineCop.rawValue, decimals: 3, isRU: isRU)).monospacedDigit()
                }
            }

        case .m08(let res):
            if let out = res.output, let ch = out.charge {
                Section(isRU ? "Заправка системы" : "System Charge") {
                    LabeledContent(isRU ? "Полная заправка" : "Total Charge", value: "\(fmt(ch.totalCharge.value(in: .kilogram), decimals: 2, isRU: isRU)) \(isRU ? "кг" : "kg")").font(.headline).monospacedDigit()
                    LabeledContent(isRU ? "Элементов в расчёте" : "Components", value: "\(ch.componentCharges.count)")
                }
            }

        case .m09(let res):
            if let out = res.output {
                Section(isRU ? "Годовая энергия и стоимость" : "Annual Energy & Cost") {
                    LabeledContent(isRU ? "Энергия в год" : "Annual Electricity", value: "\(fmt(out.annualElectricalEnergy.value(in: .kilowattHour), decimals: 0, isRU: isRU)) \(isRU ? "кВт·ч" : "kWh")").monospacedDigit()
                    LabeledContent(isRU ? "Стоимость в год" : "Annual Cost", value: "\(fmt(out.annualElectricityCost.amount, decimals: 0, isRU: isRU)) \(out.annualElectricityCost.currency.rawValue)").font(.headline).monospacedDigit()
                    if let scop = out.seasonalCOP {
                        LabeledContent(isRU ? "Сезонный COP" : "Seasonal COP", value: fmt(scop.rawValue, decimals: 3, isRU: isRU)).monospacedDigit()
                    }
                }
                Section(isRU ? "Энергопотребление по бинам" : "Bin Energy Chart") {
                    SeasonalEnergyChartView(bins: out.binEvaluations, isRU: isRU)
                        .frame(height: 240)
                }
            }

        case .m11(let res):
            if let out = res.output {
                let lang = env.unitPreferences.language
                Section(isRU ? "Результаты P/T и SH/SC" : "P/T & SH/SC Results") {
                    if let sat = out.saturationPoint {
                        LabeledContent(isRU ? "Давление абс." : "P abs", value: EngineeringFormatting.pressureAbsolute(sat.pressureAbs, language: lang)).monospacedDigit()
                        LabeledContent(isRU ? "Давление изб." : "P gauge", value: EngineeringFormatting.pressureGauge(sat.pressureGauge, language: lang)).monospacedDigit()
                        LabeledContent(isRU ? "Кипение (bubble)" : "Bubble (Q=0)", value: EngineeringFormatting.temperature(sat.bubbleTemp, language: lang)).monospacedDigit()
                        LabeledContent(isRU ? "Конденсация (dew)" : "Dew (Q=1)", value: EngineeringFormatting.temperature(sat.dewTemp, language: lang)).monospacedDigit()
                        LabeledContent(isRU ? "Глайд ΔT" : "Glide ΔT", value: EngineeringFormatting.temperatureDelta(sat.glide, language: lang)).monospacedDigit()
                    }
                    if let diag = out.fieldDiagnostics {
                        LabeledContent(isRU ? "Перегрев SH (dew)" : "Superheat (dew)", value: EngineeringFormatting.temperatureDelta(diag.superheatVsDew, language: lang)).monospacedDigit()
                        LabeledContent(isRU ? "Переохлаждение SC" : "Subcooling (bubble)", value: EngineeringFormatting.temperatureDelta(diag.subcoolingVsBubble, language: lang)).monospacedDigit()
                    }
                }
            }

        case .m12(let res):
            if let out = res.output {
                Section(isRU ? "Теплофизика продукта" : "Product Freezing Results") {
                    LabeledContent(isRU ? "Всего теплоты" : "Total Product Heat", value: "\(fmt(out.totalProductHeatEnergy.value(in: .kilowattHour), decimals: 2, isRU: isRU)) \(isRU ? "кВт·ч" : "kWh")").monospacedDigit()
                    LabeledContent(isRU ? "Средняя нагрузка" : "Average Cooling Power", value: "\(fmt(out.averageCoolingThermalPower.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                    LabeledContent(isRU ? "Пиковая нагрузка" : "Peak Cooling Power", value: "\(fmt(out.peakCoolingThermalPower.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                }
            }

        case .m13(let res):
            if let out = res.output {
                Section(isRU ? "Электрика и кабель ПУЭ-7" : "Electrical & PUE-7 Cable") {
                    LabeledContent(isRU ? "Рабочий ток" : "Total Running Current", value: "\(fmt(out.totalRunningCurrent.value(in: .ampere), decimals: 2, isRU: isRU)) \(isRU ? "А" : "A")").monospacedDigit()
                    LabeledContent(isRU ? "Электрическая мощность" : "Total Electrical Power", value: "\(fmt(out.totalElectricalPower.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт (эл.)" : "kW (el)")").monospacedDigit()
                    LabeledContent(isRU ? "Пусковой ток" : "Peak Inrush Current", value: "\(fmt(out.peakInrushCurrent.value(in: .ampere), decimals: 2, isRU: isRU)) \(isRU ? "А" : "A")").monospacedDigit()
                    if let cable = out.cableResult {
                        let cStr = fmt(cable.selectedCrossSection.value(in: .squareMillimeter), decimals: 1, isRU: isRU)
                        let duStr = fmt(cable.voltageDropPercent.percent, decimals: 2, isRU: isRU)
                        LabeledContent(
                            isRU ? "Сечение кабеля" : "Cable Cross-Section",
                            value: isRU ? "\(cStr) мм² (ΔU=\(duStr)%)" : "\(cStr) mm² (ΔU=\(duStr)%)"
                        ).monospacedDigit()
                    }
                }
                if let sw = out.switchgearSelection {
                    Section {
                        switchgearBrandCard(rec: sw.siemens, isRU: isRU)
                        switchgearBrandCard(rec: sw.abb, isRU: isRU)
                    } header: {
                        HStack {
                            Text(isRU ? "Подбор аппаратуры: Siemens & ABB" : "Switchgear Selection: Siemens & ABB")
                            Spacer()
                            HelpInfoButton(help: EngineeringHelpCatalog.switchgearSiemensABB, isRU: isRU)
                        }
                    }
                }
                if out.loadSwitchgearSelections.count > 1 {
                    Section(isRU ? "Спецификация щита по фидерам (Siemens / ABB)" : "Panel Feeder BOM (Siemens / ABB)") {
                        ForEach(out.loadSwitchgearSelections, id: \.loadId) { sel in
                            let eval = out.loadEvaluations.first { $0.id == sel.loadId }
                            let na = isRU ? "н/д" : "n/a"
                            let currentStr = eval.map { "\(fmt($0.runningCurrent.value(in: .ampere), decimals: 2, isRU: isRU)) \(isRU ? "А" : "A")" } ?? na
                            let siemensMSP = sel.siemens.motorStarterProtector?.orderNumber ?? na
                            let siemensCont = sel.siemens.contactor.map { "\($0.orderNumber)×\(sel.siemens.contactorCount)" } ?? na
                            let abbMSP = sel.abb.motorStarterProtector?.orderNumber ?? na
                            let abbCont = sel.abb.contactor.map { "\($0.orderNumber)×\(sel.abb.contactorCount)" } ?? na
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(sel.loadId)
                                        .font(.caption.weight(.semibold))
                                    Spacer()
                                    Text(currentStr)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Text("Siemens: \(siemensMSP) / \(siemensCont)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.teal)
                                Text("ABB: \(abbMSP) / \(abbCont)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.red)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }

        case .m14(let res):
            if let out = res.output {
                Section(isRU ? "Соответствие РМРС" : "RMRS Compliance") {
                    LabeledContent(isRU ? "Статус РМРС" : "Compliance Status", value: out.classificationComplianceStatus.rawValue)
                    LabeledContent(isRU ? "Крен / Дифферент" : "Inclination Check", value: out.inclinationCheckPassed ? (isRU ? "Норма" : "PASS") : (isRU ? "Не соответствует" : "FAIL"))
                    LabeledContent(isRU ? "Трубки забортной воды" : "Seawater Tube Check", value: out.seawaterCondensingCheck.isTubeMaterialCompliant ? (isRU ? "Норма" : "PASS") : (isRU ? "Не соответствует" : "FAIL"))
                    LabeledContent(isRU ? "Резервирование" : "Redundancy", value: out.redundancyCompliance.isRedundant ? (isRU ? "Норма" : "PASS") : (isRU ? "Не соответствует" : "FAIL"))
                }
            }

        case .m15(let res):
            if let out = res.output {
                Section(isRU ? "Чиллер и гидравлика" : "Chiller & Hydraulics") {
                    LabeledContent(isRU ? "Запас до замерзания" : "Freeze Margin", value: "\(fmt(out.freezeSafetyMargin.value(in: .kelvinDelta), decimals: 2, isRU: isRU)) \(isRU ? "К" : "ΔK")").monospacedDigit()
                    LabeledContent(isRU ? "Расход носителя" : "Secondary Flow", value: "\(fmt(out.secondaryFluidVolumeFlow.value(in: .cubicMetersPerHour), decimals: 2, isRU: isRU)) \(isRU ? "м³/ч" : "m³/h")").monospacedDigit()
                    LabeledContent(isRU ? "Гидравлич. мощность насоса" : "Pump Hydraulic Power", value: "\(fmt(out.pumpHydraulicPower.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт (мех.)" : "kW (mech)")").monospacedDigit()
                    LabeledContent(isRU ? "Нагрузка испарителя" : "Total Evap Load", value: "\(fmt(out.totalEvaporatorLoad.value(in: .kilowatt), decimals: 3, isRU: isRU)) \(isRU ? "кВт" : "kW")").monospacedDigit()
                }
            }

        default:
            EmptyView()
        }
    }

    private func fmt(_ value: Double, decimals: Int, isRU: Bool) -> String {
        EngineeringFormatting.formatNumber(value, decimals: decimals, language: isRU ? .ru : .en)
    }

    @ViewBuilder
    private func switchgearBrandCard(rec: M13BrandSwitchgearRecommendation, isRU: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(rec.brand == .siemens ? "Siemens SIRIUS / SENTRON" : "ABB MS / AF / DS")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(rec.brand.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(rec.brand == .siemens ? Color.teal.opacity(0.16) : Color.red.opacity(0.14))
                    .foregroundStyle(rec.brand == .siemens ? .teal : .red)
                    .clipShape(Capsule())
                #if canImport(UIKit)
                let isCopied = (copiedSwitchgearBrandRaw == rec.brand.rawValue)
                Button {
                    let brandRaw = rec.brand.rawValue
                    UIPasteboard.general.string = Self.formatSwitchgearSummary(rec: rec, isRU: isRU)
                    AppHaptics.selection()
                    copiedSwitchgearBrandRaw = brandRaw
                    copyResetTask?.cancel()
                    copyResetTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        guard !Task.isCancelled, copiedSwitchgearBrandRaw == brandRaw else { return }
                        copiedSwitchgearBrandRaw = nil
                    }
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isCopied ? AppTheme.statusValid : .secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    isCopied
                        ? (isRU ? "Артикулы \(rec.brand.rawValue) скопированы" : "\(rec.brand.rawValue) part numbers copied")
                        : (isRU ? "Скопировать артикулы \(rec.brand.rawValue)" : "Copy \(rec.brand.rawValue) part numbers")
                )
                #endif
            }

            // Motor Starter Protector (MSP)
            VStack(alignment: .leading, spacing: 2) {
                Text(isRU ? "Автомат защиты двигателя (MSP)" : "Motor Starter Protector (MSP)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if let msp = rec.motorStarterProtector {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(msp.orderNumber)
                            .font(.subheadline.monospaced().weight(.bold))
                        Text(msp.frameSize)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if let legacy = msp.legacyOrderNumber {
                            Text(isRU ? "замена \(legacy)" : "replaces \(legacy)")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.secondary.opacity(0.14))
                                .clipShape(Capsule())
                        }
                    }
                    let minStr = fmt(msp.overloadMin.value(in: .ampere), decimals: 2, isRU: isRU)
                    let maxStr = fmt(msp.overloadMax.value(in: .ampere), decimals: 2, isRU: isRU)
                    let rangeStr = isRU ? "\(minStr)–\(maxStr) А" : "\(minStr)–\(maxStr) A"
                    let settingStr = rec.mspRecommendedSetting.map {
                        let s = fmt($0.value(in: .ampere), decimals: 1, isRU: isRU)
                        return isRU ? " • уставка \(s) А" : " • dial \(s) A"
                    } ?? ""
                    let magStr = msp.magneticTripCurrent.map {
                        let m = fmt($0.value(in: .ampere), decimals: 0, isRU: isRU)
                        return isRU ? " • отсечка \(m) А" : " • mag \(m) A"
                    } ?? ""
                    Text(rangeStr + settingStr + magStr)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else if let note = rec.mspNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusWarning)
                }
            }

            // AC-3 Contactor
            VStack(alignment: .leading, spacing: 2) {
                Text(isRU ? "Контактор (AC-3, 400 В)" : "Contactor (AC-3, 400 V)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if let cont = rec.contactor {
                    HStack(spacing: 6) {
                        Text("\(cont.orderNumber) × \(rec.contactorCount)")
                            .font(.subheadline.monospaced().weight(.bold))
                        Text("\(fmt(cont.ratedAC3Current400V.value(in: .ampere), decimals: 0, isRU: isRU)) \(isRU ? "А AC-3" : "A AC-3")")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    if let note = rec.contactorNote {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else if let note = rec.contactorNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusWarning)
                }
            }

            // RCBO (30 mA, Type A, Curve C)
            VStack(alignment: .leading, spacing: 2) {
                Text(isRU ? "Дифавтомат (RCBO 30 мА, тип A, C)" : "RCBO (30 mA, Type A, Curve C)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if rec.rcbo1PN == nil && rec.rcbo3PN == nil {
                    if let note = rec.rcboNote {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.statusWarning)
                    }
                } else {
                    if let r1 = rec.rcbo1PN {
                        Text("1P+N: \(r1.typeDesignation) (\(r1.orderNumber))")
                            .font(.caption.monospaced())
                    }
                    if let r3 = rec.rcbo3PN {
                        Text("3P+N: \(r3.typeDesignation) (\(r3.orderNumber))")
                            .font(.caption.monospaced())
                    }
                    if let note = rec.rcboNote {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !rec.warnings.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(rec.warnings, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.statusWarning)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func instrumentSummaryTile(
        title: String,
        primaryValue: String,
        secondaryValue: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(primaryValue)
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(secondaryValue)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(color.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(color.opacity(0.22), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func powerCard(title: String, color: Color, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
            ForEach(rows.indices, id: \.self) { idx in
                HStack {
                    Text(rows[idx].0)
                        .font(.subheadline)
                    Spacer()
                    Text(rows[idx].1)
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func statusBadge(status: CalculationStatus, isRU: Bool) -> some View {
        switch status {
        case .valid:
            Label(isRU ? "Валидно" : "Valid", systemImage: "checkmark.circle.fill")
                .foregroundStyle(AppTheme.statusValid)
                .font(.subheadline.weight(.semibold))
        case .warning:
            Label(isRU ? "С предупреждениями" : "Warning", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(AppTheme.statusWarning)
                .font(.subheadline.weight(.semibold))
        case .blocked:
            Label(isRU ? "Заблокировано" : "Blocked", systemImage: "xmark.octagon.fill")
                .foregroundStyle(AppTheme.statusBlocked)
                .font(.subheadline.weight(.bold))
        }
    }
}

/// Helper mapping any `ModuleCalculatedPayload` cleanly onto `ReportSectionAdapter` (`ModuleReportAdapters.swift`).
public enum ModuleReportAdapterBridge {
    @MainActor
    public static func makeSection(
        from payload: ModuleCalculatedPayload,
        atmosphericReference: AtmosphericReference
    ) throws -> ReportSourceSection {
        switch payload {
        case .m01(let r): return try ReportSectionAdapter.adaptM01(r, atmosphericReference: atmosphericReference)
        case .m02(let r): return try ReportSectionAdapter.adaptM02(r)
        case .m03(let r): return try ReportSectionAdapter.adaptM03(r)
        case .m03Grid(let r):
            let rows: [ReportValueRow] = (r.status != .blocked ? r.output?.accepted ?? [] : []).flatMap { cand in
                [
                    ReportValueRow(key: "model_\(cand.model)", label: "BITZER \(cand.model) ×\(cand.parallelCount)", typedValue: .text(cand.ratingProvenance.sourceId)),
                    ReportValueRow(key: "qo_\(cand.model)", label: "Qo (\(cand.model))", typedValue: .thermalPower(cand.totalCoolingCapacity)),
                    ReportValueRow(key: "pe_\(cand.model)", label: "Pe (\(cand.model))", typedValue: .electricalPower(cand.totalPowerInput)),
                    ReportValueRow(key: "cop_\(cand.model)", label: "COP (\(cand.model))", typedValue: .cop(cand.cop))
                ]
            }
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encoded = try encoder.encode(r)
            let digest = try CanonicalJSON.digest(jsonData: encoded, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
            return ReportSourceSection(
                sectionId: "sec-m03-grid",
                moduleId: .m03,
                title: "M03 — BITZER R410A Rating Grid Selection",
                runId: r.trace.traceId.uuidString,
                runResultDigest: digest,
                status: r.status,
                trace: r.trace,
                typedResults: rows
            )
        case .m04(let r): return try ReportSectionAdapter.adaptM04(r)
        case .m05(let r): return try ReportSectionAdapter.adaptM05(r)
        case .m06(let r): return try ReportSectionAdapter.adaptM06(r)
        case .m07(let r): return try ReportSectionAdapter.adaptM07(r)
        case .m08(let r): return try ReportSectionAdapter.adaptM08(r)
        case .m09(let r): return try ReportSectionAdapter.adaptM09(r)
        case .m11(let r): return try ReportSectionAdapter.adaptM11(r)
        case .m12(let r): return try ReportSectionAdapter.adaptM12(r)
        case .m13(let r): return try ReportSectionAdapter.adaptM13(r)
        case .m14(let r): return try ReportSectionAdapter.adaptM14(r)
        case .m15(let r): return try ReportSectionAdapter.adaptM15(r)
        }
    }

    @MainActor
    public static func makeEmbeddedPHSVG(
        from payloads: [ModuleCalculatedPayload],
        env: AppEnvironment
    ) -> String? {
        guard let tabulated = env.thermo as? TabulatedCoolPropBackend else { return nil }
        for payload in payloads {
            if case .m01(let res) = payload, res.status != .blocked, let out = res.output {
                guard let dome = try? PHCurveGenerator.generateDome(refrigerant: out.refrigerant, thermo: tabulated, sampleCount: 40) else {
                    return nil
                }
                return try? PHDiagramSVGExporter.render(
                    dome: dome,
                    cycle: out,
                    atmosphericReference: env.unitPreferences.atmosphericReference,
                    title: "\(out.refrigerant.rawValue) lg p-h"
                )
            }
        }
        return nil
    }
}

/// Sheet exporting a single module calculation via `ReportSectionAdapter` -> `ReportEngine` (`PDF` / `JSON` / `HTML`).
public struct ModuleReportShareSheet: View {
    public let payload: ModuleCalculatedPayload
    public let env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var requestedKind: ReportDocumentKind = .draft
    @State private var showPaywall: Bool = false

    public init(payload: ModuleCalculatedPayload, env: AppEnvironment) {
        self.payload = payload
        self.env = env
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let canProFinal = FeatureGate.canExportBrandedFinalPDF(tier: env.activeTier)
        let buildResult = buildReportResult(effectiveKind: canProFinal ? requestedKind : .draft)

        NavigationStack {
            VStack(spacing: 12) {
                Picker(isRU ? "Тип отчёта" : "Report Kind", selection: $requestedKind) {
                    Text(isRU ? "Черновик (Draft)" : "Draft").tag(ReportDocumentKind.draft)
                    Text(isRU ? "Финальный (Final)" : "Final").tag(ReportDocumentKind.final)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if requestedKind == .final && !canProFinal {
                    Button(isRU ? "Открыть Pro для финального бланка" : "Unlock Pro for Branded Final PDF") {
                        showPaywall = true
                    }
                    .buttonStyle(.borderedProminent)
                }

                switch buildResult {
                case .success(let built):
                    let section = built.section
                    let doc = built.doc
                    let safeBase = Self.sanitizedFilename("\(section.sectionId)_\(doc.reportKind.rawValue)")

                    if requestedKind == .final && canProFinal && doc.reportKind == .draft {
                        Label(
                            section.status == .blocked
                                ? (isRU
                                    ? "Расчёт заблокирован — отчёт будет помечен как ЧЕРНОВИК."
                                    : "Calculation blocked — report will be downgraded to DRAFT.")
                                : (isRU
                                    ? "Отчёт понижен до ЧЕРНОВИКА по правилам RV-05 (пользовательские данные / неподтверждённые источники / предупреждения каталога)."
                                    : "Report downgraded to DRAFT per RV-05 (user-supplied data / unverified sources / catalog warnings)."),
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusWarning)
                        .padding(.horizontal)
                    }

                    HStack(spacing: 12) {
                        Label(section.sectionId, systemImage: "doc.text")
                        Text("•")
                        Text(String(doc.integrity.documentSHA256.prefix(10)))
                            .monospaced()
                        Spacer()
                        Text(isRU ? "Доп.: \(doc.assumptionsRegister.count)" : "Assump.: \(doc.assumptionsRegister.count)")
                        Text(isRU ? "Ист.: \(doc.sourcesRegister.count)" : "Src.: \(doc.sourcesRegister.count)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                    let pdfData = PDFReportRenderer.renderPDFData(
                        doc,
                        organizationHeader: env.unitPreferences.formattedReportHeader
                    )
                    PDFKitPreviewView(pdfData: pdfData)
                        .frame(maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal)

                    HStack(spacing: 12) {
                        if let pdfURL = writeTempFile(data: pdfData, filename: "\(safeBase).pdf") {
                            ShareLink(item: pdfURL) {
                                Label("PDF", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        if let jsonData = try? CanonicalJSONReportExporter.export(doc, pretty: true),
                           let jsonURL = writeTempFile(data: jsonData, filename: "\(safeBase).json") {
                            ShareLink(item: jsonURL) {
                                Label("JSON", systemImage: "curlybraces")
                            }
                            .buttonStyle(.bordered)
                        }
                        let htmlData = HTMLReportExporter.export(doc)
                        if let htmlURL = writeTempFile(data: htmlData, filename: "\(safeBase).html") {
                            ShareLink(item: htmlURL) {
                                Label("HTML", systemImage: "globe")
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
            .navigationTitle(isRU ? "Отчёт модуля" : "Module Report")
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

    private func buildReportResult(
        effectiveKind: ReportDocumentKind
    ) -> Result<(section: ReportSourceSection, doc: EngineeringReportDocument), Error> {
        do {
            let section = try ModuleReportAdapterBridge.makeSection(
                from: payload,
                atmosphericReference: env.unitPreferences.atmosphericReference
            )
            let doc = try ReportDocumentBuilder.build(
                from: ReportSourceBundle(
                    projectId: nil,
                    projectName: section.title,
                    generatedAtISO: CanonicalTimestamp.format(Date()),
                    appVersion: env.appVersion,
                    coreVersion: env.coreVersion.stringValue,
                    catalog: ReportCatalogIdentity(
                        catalogVersion: env.activeCatalogPointer.catalogVersion,
                        catalogSHA256: env.activeCatalogPointer.sha256,
                        channel: env.activeCatalogPointer.channel
                    ),
                    requestedKind: effectiveKind,
                    language: env.unitPreferences.language,
                    sections: [section],
                    embeddedPHDiagramSVG: ModuleReportAdapterBridge.makeEmbeddedPHSVG(from: [payload], env: env)
                )
            )
            return .success((section: section, doc: doc))
        } catch {
            return .failure(error)
        }
    }

    private static func sanitizedFilename(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let scalars = raw.unicodeScalars.map {
            ($0.isASCII && allowed.contains($0)) ? Character($0) : "_"
        }
        let cleaned = String(scalars)
        return cleaned.isEmpty ? "module_report" : cleaned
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
