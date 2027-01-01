import CalculationCore
import CoreUnits
import EquipmentDatabase
import ReportEngine
import SwiftUI
import ThermoEngine

/// Guided compressor screening view:
/// user enters cooling capacity `Q₀`, evaporating temp `t₀` (dew), condensing temp `tc` (dew), and refrigerant.
/// M01 computes real suction volume flow `V_suc`, COP, and condenser heat rejection `Q_k`,
/// and screens only refrigerant-compatible catalog series where `V_h >= V_suc` (no unverified `ηᵥ` or fake envelope claim).
public struct CompressorQuickSelectorView: View {
    public enum TypeFilter: Int, CaseIterable, Identifiable {
        case all = 0
        case reciprocating = 1
        case screw = 2

        public var id: Int { rawValue }

        func label(isRU: Bool) -> String {
            switch self {
            case .all: return isRU ? "Все" : "All"
            case .reciprocating: return isRU ? "Поршневые" : "Reciprocating"
            case .screw: return isRU ? "Винтовые" : "Screw"
            }
        }
    }

    public struct MatchedCompressor: Identifiable, Sendable {
        public let id: String
        public let record: CompressorRecord
        public let requiredFlowM3H: Double
        public let displacementM3H: Double
        public let ratio: Double
        public let envelopeVerified: Bool
        public let sourceId: String
        public let sourcePage: Int
        public let bitzerGridRating: BitzerRatingGridEvaluationResult?

        public init(
            id: String,
            record: CompressorRecord,
            requiredFlowM3H: Double,
            displacementM3H: Double,
            ratio: Double,
            envelopeVerified: Bool,
            sourceId: String,
            sourcePage: Int,
            bitzerGridRating: BitzerRatingGridEvaluationResult? = nil
        ) {
            self.id = id
            self.record = record
            self.requiredFlowM3H = requiredFlowM3H
            self.displacementM3H = displacementM3H
            self.ratio = ratio
            self.envelopeVerified = envelopeVerified
            self.sourceId = sourceId
            self.sourcePage = sourcePage
            self.bitzerGridRating = bitzerGridRating
        }
    }

    private struct SelectionOutcome {
        let cycleResult: CalculationResult<M01CycleOutput>?
        let suctionFlowM3H: Double?
        let matches: [MatchedCompressor]
        let noSeriesForRefrigerant: Bool
        let assumptionsList: [String]
        let errorMessage: String?
    }

    @Environment(AppEnvironment.self) private var env

    @State private var isDetailed: Bool = false
    @State private var refrigerant: Refrigerant = .R448A
    @State private var capacityText: String = "10.0"
    @State private var evapTempText: String = "-10"
    @State private var condTempText: String = "40"
    @State private var superheatText: String = "7"
    @State private var subcoolingText: String = "3"
    @State private var typeFilter: TypeFilter = .all
    @State private var frequencyHz: Int = 50
    @State private var manufacturerFilter: String = "all"
    @State private var parallelCount: Int = 1

    @State private var outcome: SelectionOutcome?
    @State private var exportedSection: ReportSourceSection?
    @State private var showReportExportSheet: Bool = false
    @State private var reportExportError: String?
    private let autoEvaluate: Bool

    public init(autoEvaluate: Bool = false) {
        self.autoEvaluate = autoEvaluate
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                QuickGuideBanner(
                    title: isRU ? "Как подобрать компрессор" : "How to select a compressor",
                    steps: isRU
                        ? [
                            "Выберите готовый режим или введите нужную холодопроизводительность (кВт).",
                            "Проверьте температуры кипения и конденсации (для смесей — по точке росы).",
                            "Нажмите «Подобрать варианты» — приложение проверит совместимость серии и запас подачи компрессора."
                        ]
                        : [
                            "Pick a regime preset or enter your target cooling capacity Q₀.",
                            "Verify evaporating t₀ and condensing tc (dew point).",
                            "Tap Screen Compressors — only approved series with Vₕ ≥ V_suc are shown."
                        ]
                )

                // BITZER-style one-tap regime presets
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        presetChip(title: isRU ? "Охлаждение -10/+45°" : "MT -10/+45°", t0: "-10", tc: "45")
                        presetChip(title: isRU ? "Заморозка -35/+40°" : "LT -35/+40°", t0: "-35", tc: "40")
                        presetChip(title: isRU ? "Кондиц. +5/+50°" : "AC +5/+50°", t0: "5", tc: "50")
                    }
                }

                Picker("", selection: $isDetailed) {
                    Text(isRU ? "Быстрый" : "Quick").tag(false)
                    Text(isRU ? "Подробный" : "Detailed").tag(true)
                }
                .pickerStyle(.segmented)

                // Inputs Card
                VStack(alignment: .leading, spacing: 14) {
                    Text(isRU ? "Требуемый режим" : "Target Duty")
                        .font(.headline)

                    HStack {
                        Text(isRU ? "Хладагент" : "Refrigerant")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: $refrigerant) {
                            ForEach(Refrigerant.allCases, id: \.self) { ref in
                                Text(ref.rawValue).tag(ref)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(AppTheme.accent)
                    }

                    if !env.unitPreferences.favoriteRefrigerants.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(env.unitPreferences.favoriteRefrigerants, id: \.self) { ref in
                                    let isSelected = (refrigerant == ref)
                                    Button {
                                        AppHaptics.selection()
                                        refrigerant = ref
                                    } label: {
                                        Text(ref.rawValue)
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(isSelected ? AppTheme.accent : AppTheme.pageBackground)
                                            .foregroundStyle(isSelected ? .white : .primary)
                                            .clipShape(Capsule())
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(isSelected ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                }
                            }
                        }
                    }

                    Divider()

                    inputRow(
                        title: isRU ? "Мощность Q₀" : "Capacity Q₀",
                        unit: isRU ? "кВт" : "kW",
                        text: $capacityText,
                        help: EngineeringHelpCatalog.coolingCapacity,
                        isRU: isRU
                    )
                    Divider()
                    inputRow(
                        title: isRU ? "Кипение t₀ (роса)" : "Evaporating t₀ (dew)",
                        unit: "°C",
                        text: $evapTempText,
                        help: EngineeringHelpCatalog.evaporatingTemp,
                        isRU: isRU
                    )
                    Divider()
                    inputRow(
                        title: isRU ? "Конденс. tc (роса)" : "Cond. tc (dew)",
                        unit: "°C",
                        text: $condTempText,
                        help: EngineeringHelpCatalog.condensingTemp,
                        isRU: isRU
                    )

                    if isDetailed {
                        Divider()
                        inputRow(
                            title: isRU ? "Перегрев SH" : "Superheat SH",
                            unit: isRU ? "К" : "ΔK",
                            text: $superheatText,
                            help: EngineeringHelpCatalog.superheat,
                            isRU: isRU
                        )
                        Divider()
                        inputRow(
                            title: isRU ? "Переохлаждение SC" : "Subcooling SC",
                            unit: isRU ? "К" : "ΔK",
                            text: $subcoolingText,
                            help: EngineeringHelpCatalog.subcooling,
                            isRU: isRU
                        )
                        Divider()
                        Picker(isRU ? "Тип" : "Type", selection: $typeFilter) {
                            ForEach(TypeFilter.allCases) { f in
                                Text(f.label(isRU: isRU)).tag(f)
                            }
                        }
                        .pickerStyle(.segmented)
                        Divider()
                        HStack {
                            Text(isRU ? "Сеть" : "Frequency")
                                .font(.subheadline)
                            HelpInfoButton(
                                title: isRU ? "Частота сети 50 / 60 Гц" : "Supply Frequency 50 / 60 Hz",
                                summary: isRU
                                    ? "В РФ и Европе стандарт 50 Гц (1450 об/мин). Для 60 Гц отбираются только модели с подтверждённой каталожной подачей."
                                    : "Standard in RF/EU is 50 Hz. For 60 Hz, only models with verified 60 Hz displacement are matched."
                            )
                            Spacer()
                            Picker("", selection: $frequencyHz) {
                                Text(isRU ? "50 Гц" : "50 Hz").tag(50)
                                Text(isRU ? "60 Гц" : "60 Hz").tag(60)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 150)
                        }
                        Divider()
                        HStack {
                            Text(isRU ? "Бренд" : "Brand")
                                .font(.subheadline)
                            Spacer()
                            Picker("", selection: $manufacturerFilter) {
                                Text(isRU ? "Все" : "All").tag("all")
                                Text("BITZER").tag("BITZER")
                                Text("Dorin").tag("Dorin")
                                Text("Frascold").tag("Frascold")
                                Text("Copeland").tag("Copeland")
                            }
                            .pickerStyle(.menu)
                            .tint(AppTheme.accent)
                        }
                        Divider()
                        Stepper(
                            isRU ? "В параллели: \(parallelCount) шт." : "Parallel units: \(parallelCount)",
                            value: $parallelCount,
                            in: 1...4
                        )
                        .font(.subheadline)
                    }
                }
                .engineeringCard()

                // Primary Action Button
                Button {
                    AppHaptics.impactLight()
                    reportExportError = nil
                    outcome = Self.evaluate(
                        env: env,
                        refrigerant: refrigerant,
                        capacityText: capacityText,
                        evapTempText: evapTempText,
                        condTempText: condTempText,
                        superheatText: superheatText,
                        subcoolingText: subcoolingText,
                        typeFilter: typeFilter,
                        frequencyHz: frequencyHz,
                        manufacturerFilter: manufacturerFilter,
                        parallelCount: parallelCount,
                        isRU: isRU
                    )
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                        Text(isRU ? "Подобрать варианты" : "Screen Compressors")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(AppTheme.accent)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                // Results
                if let outcome {
                    resultView(outcome: outcome, isRU: isRU)
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .background(AppTheme.pageBackground)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Подбор компрессора" : "Compressor Selector")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppHaptics.selection()
                    resetToDefaults()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .accessibilityLabel(isRU ? "Сбросить параметры подбора" : "Reset compressor selector inputs")
            }
        }
        .onAppear {
            if autoEvaluate && outcome == nil {
                outcome = Self.evaluate(
                    env: env,
                    refrigerant: refrigerant,
                    capacityText: capacityText,
                    evapTempText: evapTempText,
                    condTempText: condTempText,
                    superheatText: superheatText,
                    subcoolingText: subcoolingText,
                    typeFilter: typeFilter,
                    frequencyHz: frequencyHz,
                    manufacturerFilter: manufacturerFilter,
                    parallelCount: parallelCount,
                    isRU: isRU
                )
            }
        }
        .sheet(isPresented: $showReportExportSheet) {
            if let sec = exportedSection {
                DiagnosticReportExportSheet(section: sec)
            }
        }
    }

    private func resetToDefaults() {
        isDetailed = false
        refrigerant = .R448A
        capacityText = "10.0"
        evapTempText = "-10"
        condTempText = "40"
        superheatText = "7"
        subcoolingText = "3"
        typeFilter = .all
        frequencyHz = 50
        manufacturerFilter = "all"
        parallelCount = 1
        outcome = nil
        exportedSection = nil
        reportExportError = nil
    }

    private func buildM01ReportSection(
        from cycleResult: CalculationResult<M01CycleOutput>,
        isRU: Bool
    ) throws -> ReportSourceSection {
        try ReportSectionAdapter.adaptM01(
            cycleResult,
            sectionId: "sec-quick-selector-m01",
            title: isRU ? "Подбор компрессора — цикл M01" : "Compressor Screening — M01 Cycle",
            atmosphericReference: env.unitPreferences.atmosphericReference
        )
    }

    @ViewBuilder
    private func presetChip(title: String, t0: String, tc: String) -> some View {
        let isActive = evapTempText == t0 && condTempText == tc
        Button {
            AppHaptics.selection()
            evapTempText = t0
            condTempText = tc
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isActive ? AppTheme.accent : AppTheme.cardBackground)
                .foregroundStyle(isActive ? .white : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(isActive ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    @ViewBuilder
    private func inputRow(
        title: String,
        unit: String,
        text: Binding<String>,
        help: ParameterHelp? = nil,
        isRU: Bool = true
    ) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline)
            if let help {
                HelpInfoButton(help: help, isRU: isRU)
            }
            Spacer()
            TextField("0", text: text)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 88)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(unit)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)
        }
    }

    @ViewBuilder
    private func resultView(outcome: SelectionOutcome, isRU: Bool) -> some View {
        if let err = outcome.errorMessage {
            Label(err, systemImage: "xmark.octagon.fill")
                .font(.subheadline)
                .foregroundStyle(AppTheme.statusBlocked)
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()
        } else if let res = outcome.cycleResult, res.status == .blocked || res.output == nil {
            VStack(alignment: .leading, spacing: 6) {
                Label(
                    isRU ? "Расчёт заблокирован — проверьте режим" : "Calculation blocked — check operating point",
                    systemImage: "xmark.octagon.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.statusBlocked)
                ForEach(res.blockers.indices, id: \.self) { idx in
                    Text("• \(res.blockers[idx].code): \(res.blockers[idx].message)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .engineeringCard()
        } else if let res = outcome.cycleResult, let out = res.output {
            // 3-Column KPI Strip (strictly M01 outputs — zero invented ηᵥ!)
            let lang: ReportLanguage = isRU ? .ru : .en
            HStack(spacing: 10) {
                kpiTile(
                    title: isRU ? "Объём пара" : "Suction Flow",
                    value: outcome.suctionFlowM3H.map { EngineeringFormatting.formatNumber($0, decimals: 1, language: lang) } ?? "—",
                    unit: isRU ? "м³/ч" : "m³/h"
                )
                kpiTile(
                    title: "COP",
                    value: out.copEffective.map { EngineeringFormatting.formatNumber($0.rawValue, decimals: 2, language: lang) } ?? "—",
                    unit: "",
                    help: EngineeringHelpCatalog.cop,
                    isRU: isRU
                )
                kpiTile(
                    title: isRU ? "Сброс тепла" : "Cond. Heat",
                    value: out.condenserHeatRejection.map { EngineeringFormatting.formatNumber($0.value(in: .kilowatt), decimals: 1, language: lang) } ?? "—",
                    unit: isRU ? "кВт" : "kW"
                )
            }

            // Screened Candidates
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        isRU
                            ? "Подходят по расходу (\(outcome.matches.count))"
                            : "Matched by Flow (\(outcome.matches.count))"
                    )
                    .font(.headline)
                    Text(
                        isRU
                            ? "Предварительный отбор по объёму всасывания — точный КПД и конверт проверяйте по каталогу."
                            : "Preliminary screening by swept volume — verify exact capacity & envelope against catalog."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                if outcome.noSeriesForRefrigerant {
                    Text(
                        isRU
                            ? "В загруженном каталоге нет верифицированных серий для \(refrigerant.rawValue)."
                            : "No verified catalog series are bundled for \(refrigerant.rawValue)."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .engineeringCard()
                } else if outcome.matches.isEmpty {
                    Text(
                        isRU
                            ? "Нет одиночной совместимой модели с Vₕ ≥ V_suc. Рассмотрите параллельную централь."
                            : "No single compatible model satisfies Vₕ ≥ V_suc. Consider a parallel rack."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .engineeringCard()
                } else {
                    ForEach(outcome.matches) { item in
                        compressorCard(item: item, isRU: isRU)
                    }
                }
            }

            if let cycleResult = outcome.cycleResult {
                Button {
                    reportExportError = nil
                    do {
                        exportedSection = try buildM01ReportSection(from: cycleResult, isRU: isRU)
                        showReportExportSheet = true
                    } catch {
                        let message = EngineeringFormatting.localizedError(error, isRU: isRU)
                        reportExportError = isRU
                            ? "Не удалось подготовить отчёт: \(message)"
                            : "Failed to prepare report: \(message)"
                    }
                } label: {
                    Label(
                        isRU ? "Экспорт отчёта (PDF / HTML / JSON)" : "Export Report (PDF / HTML / JSON)",
                        systemImage: "doc.richtext"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)

                if let exportErr = reportExportError {
                    Label(exportErr, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusBlocked)
                }
            }

            // Share Calculation Summary
            ShareLink(
                item: shareText(outcome: outcome, out: out, isRU: isRU)
            ) {
                Label(
                    isRU ? "Поделиться расчётом" : "Share Summary",
                    systemImage: "square.and.arrow.up"
                )
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(AppTheme.cardBackground)
                .foregroundStyle(AppTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
                )
            }

            // Transparent Assumptions & Sources (AGENTS.md §2.2 & §2.6)
            DisclosureGroup(isRU ? "Допущения и источники" : "Assumptions & Sources") {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(outcome.assumptionsList.indices, id: \.self) { idx in
                        Text("• \(outcome.assumptionsList[idx])")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(res.trace.sources.indices, id: \.self) { idx in
                        let s = res.trace.sources[idx]
                        Text("• \(s.documentCode) (\(s.sourceId))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 6)
            }
            .font(.caption.weight(.medium))
            .tint(.secondary)
            .engineeringCard()
        }
    }

    @ViewBuilder
    private func kpiTile(
        title: String,
        value: String,
        unit: String,
        help: ParameterHelp? = nil,
        isRU: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let help {
                    HelpInfoButton(help: help, isRU: isRU)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.title3.monospacedDigit().bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func compressorCard(item: MatchedCompressor, isRU: Bool) -> some View {
        let rec = item.record
        let lang: ReportLanguage = isRU ? .ru : .en
        let ratioStr = EngineeringFormatting.formatNumber(item.ratio, decimals: 2, language: lang)
        let ratioLabel = isRU ? "Запас подачи \(ratioStr)×" : "Vₕ/Vₛ \(ratioStr)×"
        let vhStr = EngineeringFormatting.formatNumber(item.displacementM3H, decimals: 1, language: lang)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(rec.manufacturer.rawValue) \(rec.model)")
                        .font(.headline)
                    Text(rec.series)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(ratioLabel)
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppTheme.accent.opacity(0.12))
                    .foregroundStyle(AppTheme.accent)
                    .clipShape(Capsule())
            }

            HStack(spacing: 14) {
                specPill(
                    label: isRU ? "Подача Vₕ" : "Swept Vₕ",
                    value: isRU ? "\(vhStr) м³/ч" : "\(vhStr) m³/h"
                )
                if let iMax = rec.maxOperatingCurrent {
                    let iMaxStr = EngineeringFormatting.formatNumber(iMax.value(in: .ampere), decimals: 1, language: lang)
                    specPill(
                        label: isRU ? "Макс. ток" : "I_max",
                        value: isRU ? "\(iMaxStr) А" : "\(iMaxStr) A"
                    )
                }
                if let oil = rec.oilType {
                    specPill(label: isRU ? "Масло" : "Oil", value: oil)
                }
                if let wt = rec.weight {
                    let wtStr = EngineeringFormatting.formatNumber(wt.value(in: .kilogram), decimals: 0, language: lang)
                    specPill(
                        label: isRU ? "Масса" : "Mass",
                        value: isRU ? "\(wtStr) кг" : "\(wtStr) kg"
                    )
                }
            }

            if let rating = item.bitzerGridRating {
                let q0Str = EngineeringFormatting.formatNumber(rating.coolingCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                let pelStr = EngineeringFormatting.formatNumber(rating.powerInput.value(in: .kilowatt), decimals: 2, language: lang)
                let copStr = EngineeringFormatting.formatNumber(rating.cop.rawValue, decimals: 2, language: lang)
                HStack(spacing: 14) {
                    specPill(
                        label: isRU ? "Холод Q₀" : "Q₀",
                        value: isRU ? "\(q0Str) кВт" : "\(q0Str) kW"
                    )
                    specPill(
                        label: isRU ? "Эл. мощность" : "P_el",
                        value: isRU ? "\(pelStr) кВт" : "\(pelStr) kW"
                    )
                    specPill(label: "COP", value: copStr)
                }
                Text(
                    isRU
                        ? "Сетка BITZER KP-101-2-RUS (подтверждено, без экстраполяции)"
                        : "BITZER KP-101-2-RUS grid (verified, no extrapolation)"
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.statusValid)
            }

            Text(
                item.envelopeVerified
                    ? (isRU ? "Границы сетки: подтверждены (\(item.sourceId), с. \(item.sourcePage))" : "Grid bounds: verified (\(item.sourceId), p. \(item.sourcePage))")
                    : (isRU ? "Конверт: не верифицирован (\(item.sourceId), с. \(item.sourcePage))" : "Envelope: not verified (\(item.sourceId), p. \(item.sourcePage))")
            )
                .font(.caption2)
                .foregroundStyle(item.envelopeVerified ? AppTheme.statusValid : .secondary)
        }
        .engineeringCard()
    }

    @ViewBuilder
    private func specPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Calculation & Screening Helpers (outside @ViewBuilder)

    private static func evaluate(
        env: AppEnvironment,
        refrigerant: Refrigerant,
        capacityText: String,
        evapTempText: String,
        condTempText: String,
        superheatText: String,
        subcoolingText: String,
        typeFilter: TypeFilter,
        frequencyHz: Int,
        manufacturerFilter: String,
        parallelCount: Int,
        isRU: Bool
    ) -> SelectionOutcome {
        guard let qVal = parseDouble(capacityText), qVal > 0, qVal.isFinite,
              let t0Val = parseDouble(evapTempText), t0Val.isFinite,
              let tcVal = parseDouble(condTempText), tcVal.isFinite,
              tcVal > t0Val,
              let shVal = parseDouble(superheatText), shVal >= 0, shVal.isFinite,
              let scVal = parseDouble(subcoolingText), scVal >= 0, scVal.isFinite else {
            return SelectionOutcome(
                cycleResult: nil,
                suctionFlowM3H: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                assumptionsList: [],
                errorMessage: isRU ? "Проверьте значения: Q₀ > 0, tc должно быть выше t₀, SH и SC ≥ 0." : "Check numeric inputs: Q₀ > 0, tc must be above t₀, SH/SC ≥ 0."
            )
        }

        do {
            let input = M01CycleInput(
                mode: .fast,
                refrigerant: refrigerant,
                evaporationSpec: .temperature(try Temperature.celsius(t0Val), reference: .dewPoint),
                condensationSpec: .temperature(try Temperature.celsius(tcVal), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(shVal),
                subcooling: try TemperatureDelta.kelvinDelta(scVal),
                targetCoolingCapacity: try ThermalPower.kW(qVal),
                isentropicEfficiency: try Percentage(percent: 70.0),
                electromechanicalEfficiency: try Percentage(percent: 90.0),
                atmosphericReference: env.unitPreferences.atmosphericReference
            )
            let cycleRes = M01CycleCalculator.calculate(input: input, thermo: env.thermo)
            guard cycleRes.status != .blocked, let out = cycleRes.output, let vSuc = out.suctionVolumeFlow else {
                return SelectionOutcome(
                    cycleResult: cycleRes,
                    suctionFlowM3H: nil,
                    matches: [],
                    noSeriesForRefrigerant: false,
                    assumptionsList: [],
                    errorMessage: nil
                )
            }
            let vSucM3H = vSuc.value(in: .cubicMetersPerHour)
            let perUnitFlow = vSucM3H / Double(max(1, parallelCount))
            let hasApprovedSeries = env.seriesApprovalsLoader?.hasAnyApprovedSeries(for: refrigerant.rawValue) ?? false
            let matches = matchCompressors(
                env: env,
                refrigerant: refrigerant,
                tEvapC: t0Val,
                tCondC: tcVal,
                suctionVolumeM3H: perUnitFlow,
                typeFilter: typeFilter,
                frequencyHz: frequencyHz,
                manufacturerFilter: manufacturerFilter
            )
            let assumptions = isRU ? [
                "Точка привязки насыщения: dew point (для зеотропных смесей учитывается глайд).",
                "Принято в быстром режиме M01: η_is = 70 %, η_em = 90 %, SH = \(shVal) ΔK, SC = \(scVal) ΔK.",
                "Допуски серий и границы загружены из compressor_series_approvals_v1.json.",
                "Отбор выполнен строго по геометрической подаче Vₕ ≥ V_suc (\(frequencyHz) Гц\(parallelCount > 1 ? ", \(parallelCount) компр. в параллели" : "")) без подстановки произвольного ηᵥ.",
                "Финальную точку и рабочий конверт подтверждайте полиномами производителя."
            ] : [
                "Saturation reference: dew point (glide accounted for in zeotropic blends).",
                "M01 fast-mode parameters: η_is = 70%, η_em = 90%, SH = \(shVal) ΔK, SC = \(scVal) ΔK.",
                "Series approvals and bounds loaded from compressor_series_approvals_v1.json.",
                "Screened strictly by geometric displacement Vₕ ≥ V_suc (\(frequencyHz) Hz\(parallelCount > 1 ? ", \(parallelCount) parallel units" : "")) without invented ηᵥ.",
                "Always confirm final duty and operating envelope with manufacturer polynomials."
            ]
            return SelectionOutcome(
                cycleResult: cycleRes,
                suctionFlowM3H: vSucM3H,
                matches: matches,
                noSeriesForRefrigerant: !hasApprovedSeries,
                assumptionsList: assumptions,
                errorMessage: nil
            )
        } catch {
            return SelectionOutcome(
                cycleResult: nil,
                suctionFlowM3H: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                assumptionsList: [],
                errorMessage: EngineeringFormatting.localizedError(error, isRU: isRU)
            )
        }
    }

    static func matchCompressors(
        env: AppEnvironment,
        refrigerant: Refrigerant,
        tEvapC: Double,
        tCondC: Double,
        suctionVolumeM3H: Double,
        typeFilter: TypeFilter = .all,
        frequencyHz: Int = 50,
        manufacturerFilter: String = "all"
    ) -> [MatchedCompressor] {
        guard let queryService = env.compressorQueryService,
              let approvals = env.seriesApprovalsLoader,
              let tEvap = try? Temperature.celsius(tEvapC),
              let tCond = try? Temperature.celsius(tCondC) else { return [] }

        let candidates = queryService.records.filter { rec in
            if manufacturerFilter != "all", rec.manufacturer.rawValue.caseInsensitiveCompare(manufacturerFilter) != .orderedSame {
                return false
            }
            switch typeFilter {
            case .all:
                return true
            case .reciprocating:
                return rec.compressorType == .reciprocatingSemihermetic || rec.compressorType == .reciprocatingOpen || rec.compressorType == .twoStageReciprocating
            case .screw:
                return rec.compressorType == .screwSemihermetic || rec.compressorType == .screwOpen
            }
        }

        var scored: [MatchedCompressor] = []
        for rec in candidates {
            let check = approvals.check(
                manufacturer: rec.manufacturer,
                series: rec.series,
                refrigerantCode: refrigerant.rawValue,
                tEvap: tEvap,
                tCond: tCond
            )
            let isVerifiedBounds: Bool
            let srcId: String
            let srcPage: Int
            switch check {
            case .approvedVerifiedBounds(let sid, let pg):
                isVerifiedBounds = true
                srcId = sid
                srcPage = pg
            case .approvedEnvelopeUnverified(let sid, let pg):
                isVerifiedBounds = false
                srcId = sid
                srcPage = pg
            case .outOfEnvelope, .unsupportedRefrigerant:
                continue
            }
            let dispOpt: VolumeFlow? = (frequencyHz == 60 ? rec.displacement60Hz : rec.displacement50Hz)
            guard let disp = dispOpt else { continue }
            let dispM3H = disp.value(in: .cubicMetersPerHour)
            guard dispM3H >= suctionVolumeM3H else { continue }
            let ratio = dispM3H / suctionVolumeM3H
            let gridRating: BitzerRatingGridEvaluationResult? = (refrigerant == .R410A && rec.manufacturer == .bitzer)
                ? (try? env.bitzerR410AEvaluator?.evaluate(
                    model: rec.model,
                    refrigerant: .r410A,
                    frequency: Frequency(value: Double(frequencyHz), unit: .hertz),
                    evaporatingTemp: tEvap,
                    condensingTemp: tCond
                ))
                : nil
            scored.append(
                MatchedCompressor(
                    id: rec.compressorId,
                    record: rec,
                    requiredFlowM3H: suctionVolumeM3H,
                    displacementM3H: dispM3H,
                    ratio: ratio,
                    envelopeVerified: isVerifiedBounds || gridRating != nil,
                    sourceId: srcId,
                    sourcePage: srcPage,
                    bitzerGridRating: gridRating
                )
            )
        }
        return Array(scored.sorted {
            if $0.envelopeVerified != $1.envelopeVerified { return $0.envelopeVerified && !$1.envelopeVerified }
            return $0.ratio < $1.ratio
        }.prefix(8))
    }

    private func shareText(outcome: SelectionOutcome, out: M01CycleOutput, isRU: Bool) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let pUnit = isRU ? "кВт" : "kW"
        let flowUnit = isRU ? "м³/ч" : "m³/h"
        let freqUnit = isRU ? "Гц" : "Hz"
        let qk = out.condenserHeatRejection.map { "\(EngineeringFormatting.formatNumber($0.value(in: .kilowatt), decimals: 1, language: lang)) \(pUnit)" } ?? "—"
        let cop = out.copEffective.map { EngineeringFormatting.formatNumber($0.rawValue, decimals: 2, language: lang) } ?? "—"
        let flow = outcome.suctionFlowM3H.map { "\(EngineeringFormatting.formatNumber($0, decimals: 1, language: lang)) \(flowUnit)" } ?? "—"
        let header = isRU ? "Refrigeration Toolbox — Подбор компрессора" : "Refrigeration Toolbox — Compressor Selection"
        let refTag = isRU ? "роса" : "dew"
        var lines = [
            header,
            "\(refrigerant.rawValue) | Q₀ = \(capacityText) \(pUnit) | t₀ = \(evapTempText) °C (\(refTag)) | tc = \(condTempText) °C (\(refTag))",
            "\(frequencyHz) \(freqUnit) | \(parallelCount)x | V_suc = \(flow) | COP = \(cop) | Qk = \(qk)"
        ]
        if !outcome.matches.isEmpty {
            lines.append(isRU ? "Кандидаты (запас подачи Vₕ ≥ V_suc):" : "Matched candidates (Vₕ ≥ V_suc):")
            for item in outcome.matches.prefix(5) {
                let tag = item.envelopeVerified ? (isRU ? "границы подтверждены" : "verified bounds") : (isRU ? "конверт не верифицирован" : "envelope unverified")
                let ratingSuffix: String
                if let r = item.bitzerGridRating {
                    let q0Str = EngineeringFormatting.formatNumber(r.coolingCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                    let pelStr = EngineeringFormatting.formatNumber(r.powerInput.value(in: .kilowatt), decimals: 2, language: lang)
                    let copStr = EngineeringFormatting.formatNumber(r.cop.rawValue, decimals: 2, language: lang)
                    ratingSuffix = isRU
                        ? " | Холод Q₀ \(q0Str) кВт, Эл. мощность \(pelStr) кВт, COP \(copStr)"
                        : " | Q₀ \(q0Str) kW, P_el \(pelStr) kW, COP \(copStr)"
                } else {
                    ratingSuffix = ""
                }
                let vhStr = EngineeringFormatting.formatNumber(item.displacementM3H, decimals: 1, language: lang)
                lines.append("• \(item.record.manufacturer.rawValue) \(item.record.model) — Vₕ \(vhStr) \(flowUnit) (\(tag))\(ratingSuffix)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func parseDouble(_ raw: String) -> Double? {
        Double(raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}
