import CalculationCore
import CoreUnits
import Foundation
import Observation
import ReportEngine
import SwiftUI
import ThermoEngine

/// Explicit EN 12900 / ASHRAE retrofit operating-point preset.
/// Populates form fields only when tapped by the user (zero silent substitution).
public struct RetrofitPreset: Identifiable, Sendable {
    public let id: String
    public let titleRU: String
    public let titleEN: String
    public let currentRefrigerant: Refrigerant
    public let targetRefrigerant: Refrigerant
    public let baselineOil: M08OilType
    public let candidateOil: M08OilType
    public let pipingMaterial: M08PipingMaterial
    public let tempReference: TemperatureReference
    public let evapTempText: String
    public let condTempText: String
    public let superheatText: String
    public let subcoolingText: String
}

/// `@MainActor @Observable` coordinator for side-by-side refrigerant & retrofit comparison.
/// Delegates 100% of physics and compatibility checks to `M08ChargeAndRetrofitCalculator` / `M01CycleCalculator`
/// (zero engineering formulas in UI).
@MainActor
@Observable
public final class RetrofitComparisonViewModel {
    public var currentRefrigerant: Refrigerant = .R404A
    public var targetRefrigerant: Refrigerant = .R448A
    public var baselineOil: M08OilType = .poe
    public var candidateOil: M08OilType = .poe
    public var pipingMaterial: M08PipingMaterial = .copper
    public var tempReference: TemperatureReference = .dewPoint

    public var evapTempText: String = "-10.0"
    public var condTempText: String = "40.0"
    public var superheatText: String = "10.0"
    public var subcoolingText: String = "2.0"

    public var isRunning: Bool = false
    public var result: CalculationResult<M08Output>?
    public var errorMessage: String?

    public init() {}

    public func applyPreset(_ preset: RetrofitPreset) {
        currentRefrigerant = preset.currentRefrigerant
        targetRefrigerant = preset.targetRefrigerant
        baselineOil = preset.baselineOil
        candidateOil = preset.candidateOil
        pipingMaterial = preset.pipingMaterial
        tempReference = preset.tempReference
        evapTempText = preset.evapTempText
        condTempText = preset.condTempText
        superheatText = preset.superheatText
        subcoolingText = preset.subcoolingText
        result = nil
        errorMessage = nil
    }

    public func matchesPreset(_ preset: RetrofitPreset) -> Bool {
        currentRefrigerant == preset.currentRefrigerant
            && targetRefrigerant == preset.targetRefrigerant
            && baselineOil == preset.baselineOil
            && candidateOil == preset.candidateOil
            && pipingMaterial == preset.pipingMaterial
            && tempReference == preset.tempReference
            && evapTempText == preset.evapTempText
            && condTempText == preset.condTempText
            && superheatText == preset.superheatText
            && subcoolingText == preset.subcoolingText
    }

    private struct Snapshot: Sendable {
        let currentRefrigerant: Refrigerant
        let targetRefrigerant: Refrigerant
        let baselineOil: M08OilType
        let candidateOil: M08OilType
        let pipingMaterial: M08PipingMaterial
        let tempReference: TemperatureReference
        let evapTempText: String
        let condTempText: String
        let superheatText: String
        let subcoolingText: String
    }

    public func runComparison(env: AppEnvironment) {
        errorMessage = nil
        result = nil
        let isRU = env.unitPreferences.isRU
        let thermo = env.thermo
        let snapshot = Snapshot(
            currentRefrigerant: currentRefrigerant,
            targetRefrigerant: targetRefrigerant,
            baselineOil: baselineOil,
            candidateOil: candidateOil,
            pipingMaterial: pipingMaterial,
            tempReference: tempReference,
            evapTempText: evapTempText,
            condTempText: condTempText,
            superheatText: superheatText,
            subcoolingText: subcoolingText
        )

        isRunning = true
        Task { [weak self] in
            guard let self else { return }
            let outcome: Result<CalculationResult<M08Output>, Error> = await Task.detached(priority: .userInitiated) {
                guard let t0 = Double(snapshot.evapTempText.replacingOccurrences(of: ",", with: ".")),
                      let tc = Double(snapshot.condTempText.replacingOccurrences(of: ",", with: ".")),
                      let sh = Double(snapshot.superheatText.replacingOccurrences(of: ",", with: ".")),
                      let sc = Double(snapshot.subcoolingText.replacingOccurrences(of: ",", with: ".")),
                      t0.isFinite, tc.isFinite, sh.isFinite, sc.isFinite else {
                    throw UnitError.nonFiniteValue(quantity: "Retrofit operating parameters")
                }

                let spec = M08RetrofitSpec(
                    baselineRefrigerant: snapshot.currentRefrigerant,
                    candidateRefrigerant: snapshot.targetRefrigerant,
                    evaporatingTemp: try Temperature.celsius(t0),
                    condensingTemp: try Temperature.celsius(tc),
                    evapTempReference: snapshot.tempReference,
                    condTempReference: snapshot.tempReference,
                    usefulSuperheat: try TemperatureDelta.kelvinDelta(sh),
                    subcooling: try TemperatureDelta.kelvinDelta(sc),
                    baselineOil: snapshot.baselineOil,
                    candidateOil: snapshot.candidateOil,
                    pipingMaterial: snapshot.pipingMaterial
                )
                return M08ChargeAndRetrofitCalculator.calculate(
                    input: M08Input(mode: .fast, retrofitSpec: spec),
                    thermo: thermo
                )
            }.result

            self.isRunning = false
            switch outcome {
            case .success(let res):
                self.result = res
            case .failure(let err):
                self.errorMessage = EngineeringFormatting.localizedError(err, isRU: isRU)
            }
        }
    }
}

/// Side-by-side refrigerant & retrofit comparison screen linked from `M08` / `M11`.
public struct RetrofitComparisonView: View {
    public static let quickPresets: [RetrofitPreset] = [
        RetrofitPreset(
            id: "r404a-r448a-mt",
            titleRU: "R404A → R448A (СТ)",
            titleEN: "R404A → R448A (MT)",
            currentRefrigerant: .R404A,
            targetRefrigerant: .R448A,
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper,
            tempReference: .dewPoint,
            evapTempText: "-10.0",
            condTempText: "40.0",
            superheatText: "10.0",
            subcoolingText: "2.0"
        ),
        RetrofitPreset(
            id: "r404a-r449a-lt",
            titleRU: "R404A → R449A (НТ)",
            titleEN: "R404A → R449A (LT)",
            currentRefrigerant: .R404A,
            targetRefrigerant: .R449A,
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper,
            tempReference: .dewPoint,
            evapTempText: "-35.0",
            condTempText: "40.0",
            superheatText: "10.0",
            subcoolingText: "2.0"
        ),
        RetrofitPreset(
            id: "r410a-r32-ac",
            titleRU: "R410A → R32 (Конд.)",
            titleEN: "R410A → R32 (AC)",
            currentRefrigerant: .R410A,
            targetRefrigerant: .R32,
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper,
            tempReference: .dewPoint,
            evapTempText: "5.0",
            condTempText: "45.0",
            superheatText: "10.0",
            subcoolingText: "2.0"
        ),
        RetrofitPreset(
            id: "r404a-r290-mt",
            titleRU: "R404A → R290 (СТ)",
            titleEN: "R404A → R290 (MT)",
            currentRefrigerant: .R404A,
            targetRefrigerant: .R290,
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper,
            tempReference: .dewPoint,
            evapTempText: "-10.0",
            condTempText: "40.0",
            superheatText: "10.0",
            subcoolingText: "2.0"
        ),
    ]

    public static func formatShareText(
        result: CalculationResult<M08Output>,
        pressureScale: PressureDisplayScale,
        atmosphericReference: AtmosphericReference,
        language: ReportLanguage,
        isRU: Bool
    ) -> String? {
        guard result.status != .blocked, let retro = result.output?.retrofit else {
            return nil
        }
        let header = isRU
            ? "Refrigeration Toolbox — Сравнение и ретрофит"
            : "Refrigeration Toolbox — Retrofit Comparison"
        var lines: [String] = [
            header,
            "\(retro.baselineRefrigerant.rawValue) → \(retro.candidateRefrigerant.rawValue)",
            "",
            "• P_evap: \(EngineeringFormatting.pressure(.absolute(retro.baselineCycle.evapSaturation.pressure), preferredScale: pressureScale, atmosphericReference: atmosphericReference, language: language)) → \(EngineeringFormatting.pressure(.absolute(retro.candidateCycle.evapSaturation.pressure), preferredScale: pressureScale, atmosphericReference: atmosphericReference, language: language))",
            "• P_cond: \(EngineeringFormatting.pressure(.absolute(retro.baselineCycle.condSaturation.pressure), preferredScale: pressureScale, atmosphericReference: atmosphericReference, language: language)) → \(EngineeringFormatting.pressure(.absolute(retro.candidateCycle.condSaturation.pressure), preferredScale: pressureScale, atmosphericReference: atmosphericReference, language: language))",
            "• \(isRU ? "Глайд T₀" : "Evap Glide"): \(EngineeringFormatting.temperatureDelta(retro.baselineEvapGlide, language: language)) → \(EngineeringFormatting.temperatureDelta(retro.candidateEvapGlide, language: language))",
            "• T₂ (discharge): \(EngineeringFormatting.temperature(retro.baselineCycle.actualDischargeState.temperature, language: language)) → \(EngineeringFormatting.temperature(retro.candidateCycle.actualDischargeState.temperature, language: language))",
            "• COP_theo: \(EngineeringFormatting.cop(retro.baselineCycle.copTheoretical, language: language)) → \(EngineeringFormatting.cop(retro.candidateCycle.copTheoretical, language: language))",
            "• \(isRU ? "Δ Объемн. Q₀" : "Δ Volumetric Q₀"): \(retro.volumetricCapacityChangeFraction.rawRatio >= 0 ? "+" : "")\(EngineeringFormatting.formatNumber(retro.volumetricCapacityChangeFraction.rawRatio * 100.0, decimals: 1, language: language)) %",
            "• Δ COP_theo: \(retro.copChangeFraction.rawRatio >= 0 ? "+" : "")\(EngineeringFormatting.formatNumber(retro.copChangeFraction.rawRatio * 100.0, decimals: 1, language: language)) %",
            "• \(isRU ? "Масло совместимо" : "Oil Compatible"): \(retro.oilCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Проверить / заменить" : "CHECK / CHANGE"))",
            "• \(isRU ? "Медь совместима" : "Copper Compatible"): \(retro.copperCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Запрещено" : "PROHIBITED"))"
        ]
        if !result.warnings.isEmpty {
            lines.append("")
            lines.append(isRU ? "Предупреждения:" : "Warnings:")
            for w in result.warnings {
                lines.append("• [\(w.code)] \(w.message)")
            }
        }
        if !result.trace.sources.isEmpty {
            lines.append("")
            lines.append(isRU ? "Источники:" : "Sources:")
            for src in result.trace.sources {
                lines.append("• \(src.documentCode) [\(src.sourceId)]")
            }
        }
        return lines.joined(separator: "\n")
    }

    @Environment(AppEnvironment.self) private var env
    @State private var vm = RetrofitComparisonViewModel()
    @State private var showTraceSheet: Bool = false

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language
        let scale = env.unitPreferences.pressureScale
        let atm = env.unitPreferences.atmosphericReference

        Form {
            Section(isRU ? "Типовые сценарии ретрофита (EN 12900)" : "Common Retrofit Scenarios (EN 12900)") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.quickPresets) { preset in
                            let isActive = vm.matchesPreset(preset)
                            Button {
                                AppHaptics.selection()
                                vm.applyPreset(preset)
                            } label: {
                                Text(isRU ? preset.titleRU : preset.titleEN)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(isActive ? AppTheme.accent : AppTheme.pageBackground)
                                    .foregroundStyle(isActive ? .white : .primary)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(isActive ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isActive ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            Section(isRU ? "Пара хладагентов и совместимость" : "Refrigerant Pair & Compatibility") {
                HStack {
                    Picker(isRU ? "Текущий хладагент" : "Current Refrigerant", selection: $vm.currentRefrigerant) {
                        ForEach(Refrigerant.allCases, id: \.self) { ref in
                            Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                        }
                    }
                    HelpInfoButton(help: EngineeringHelpCatalog.en378Safety, isRU: isRU)
                }
                HStack {
                    Picker(isRU ? "Целевой хладагент" : "Target Refrigerant", selection: $vm.targetRefrigerant) {
                        ForEach(Refrigerant.allCases, id: \.self) { ref in
                            Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                        }
                    }
                    HelpInfoButton(help: EngineeringHelpCatalog.en378Safety, isRU: isRU)
                }
                Picker(isRU ? "Масло (текущее)" : "Baseline Oil", selection: $vm.baselineOil) {
                    ForEach(M08OilType.allCases, id: \.self) { oil in
                        Text(oil.rawValue).tag(oil)
                    }
                }
                Picker(isRU ? "Масло (целевое)" : "Candidate Oil", selection: $vm.candidateOil) {
                    ForEach(M08OilType.allCases, id: \.self) { oil in
                        Text(oil.rawValue).tag(oil)
                    }
                }
                Picker(isRU ? "Материал труб" : "Piping Material", selection: $vm.pipingMaterial) {
                    ForEach(M08PipingMaterial.allCases, id: \.self) { mat in
                        Text(mat.rawValue).tag(mat)
                    }
                }
            }

            Section(isRU ? "Режим работы цикла" : "Cycle Operating Point") {
                TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.targetRefrigerant, isRU: isRU)
                NumericQuantityField(
                    label: "T₀",
                    unit: "°C",
                    text: $vm.evapTempText,
                    help: EngineeringHelpCatalog.evaporatingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: "Tc",
                    unit: "°C",
                    text: $vm.condTempText,
                    help: EngineeringHelpCatalog.condensingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: "SH (dew)",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.superheatText,
                    help: EngineeringHelpCatalog.superheat,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: "SC (bubble)",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.subcoolingText,
                    help: EngineeringHelpCatalog.subcooling,
                    isRU: isRU
                )

                Button {
                    AppHaptics.impactLight()
                    vm.runComparison(env: env)
                } label: {
                    HStack {
                        Spacer()
                        if vm.isRunning { ProgressView().padding(.trailing, 6) }
                        Text(isRU ? "Сравнить хладагенты" : "Compare Refrigerants")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(vm.isRunning)
            }

            if let errorMessage = vm.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.statusBlocked)
                }
            }

            if let res = vm.result {
                Section(isRU ? "Статус и диагностика" : "Status & Diagnostics") {
                    HStack {
                        Label(
                            res.status.rawValue.uppercased(),
                            systemImage: res.status == .blocked ? "xmark.octagon.fill" : (res.status == .warning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        )
                        .foregroundStyle(AppTheme.color(for: res.status))
                        .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button(isRU ? "Источники" : "Sources") {
                            showTraceSheet = true
                        }
                        .font(.caption.weight(.semibold))
                    }

                    ForEach(res.blockers.indices, id: \.self) { idx in
                        let b = res.blockers[idx]
                        Text("[\(b.code)] \(b.message)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusBlocked)
                    }

                    ForEach(res.warnings.indices, id: \.self) { idx in
                        let w = res.warnings[idx]
                        Text("[\(w.code)] \(w.message)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusWarning)
                    }
                }

                // ZERO-NUMBER GUARD: never display numbers when blocked or output == nil
                if res.status != .blocked, let retro = res.output?.retrofit {
                    Section(isRU ? "Сравнение: \(retro.baselineRefrigerant.rawValue) vs \(retro.candidateRefrigerant.rawValue)" : "Comparison: \(retro.baselineRefrigerant.rawValue) vs \(retro.candidateRefrigerant.rawValue)") {
                        comparisonRow(
                            label: "P_evap",
                            left: EngineeringFormatting.pressure(.absolute(retro.baselineCycle.evapSaturation.pressure), preferredScale: scale, atmosphericReference: atm, language: lang),
                            right: EngineeringFormatting.pressure(.absolute(retro.candidateCycle.evapSaturation.pressure), preferredScale: scale, atmosphericReference: atm, language: lang)
                        )
                        comparisonRow(
                            label: "P_cond",
                            left: EngineeringFormatting.pressure(.absolute(retro.baselineCycle.condSaturation.pressure), preferredScale: scale, atmosphericReference: atm, language: lang),
                            right: EngineeringFormatting.pressure(.absolute(retro.candidateCycle.condSaturation.pressure), preferredScale: scale, atmosphericReference: atm, language: lang)
                        )
                        comparisonRow(
                            label: isRU ? "Глайд T₀" : "Evap Glide",
                            left: EngineeringFormatting.temperatureDelta(retro.baselineEvapGlide, language: lang),
                            right: EngineeringFormatting.temperatureDelta(retro.candidateEvapGlide, language: lang)
                        )
                        comparisonRow(
                            label: "T₂ (discharge)",
                            left: EngineeringFormatting.temperature(retro.baselineCycle.actualDischargeState.temperature, language: lang),
                            right: EngineeringFormatting.temperature(retro.candidateCycle.actualDischargeState.temperature, language: lang)
                        )
                        comparisonRow(
                            label: "COP_theo",
                            left: EngineeringFormatting.cop(retro.baselineCycle.copTheoretical, language: lang),
                            right: EngineeringFormatting.cop(retro.candidateCycle.copTheoretical, language: lang)
                        )
                    }

                    Section(isRU ? "Относительные изменения и совместимость" : "Deltas & Compatibility") {
                        let volPct = retro.volumetricCapacityChangeFraction.rawRatio * 100.0
                        let volStr = (volPct >= 0 ? "+" : "") + EngineeringFormatting.formatNumber(volPct, decimals: 1, language: lang) + " %"
                        let copPct = retro.copChangeFraction.rawRatio * 100.0
                        let copStr = (copPct >= 0 ? "+" : "") + EngineeringFormatting.formatNumber(copPct, decimals: 1, language: lang) + " %"
                        LabeledContent(
                            isRU ? "Δ Объемн. Q₀" : "Δ Volumetric Q₀",
                            value: volStr
                        )
                        .monospacedDigit()
                        LabeledContent(
                            "Δ COP_theo",
                            value: copStr
                        )
                        .monospacedDigit()
                        LabeledContent(
                            isRU ? "Масло совместимо" : "Oil Compatible",
                            value: retro.oilCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Проверить / заменить" : "CHECK / CHANGE")
                        )
                        .foregroundStyle(retro.oilCompatible ? AppTheme.statusValid : AppTheme.statusWarning)
                        LabeledContent(
                            isRU ? "Медь совместима" : "Copper Compatible",
                            value: retro.copperCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Запрещено" : "PROHIBITED")
                        )
                        .foregroundStyle(retro.copperCompatible ? AppTheme.statusValid : AppTheme.statusBlocked)
                    }

                    Section(isRU ? "Источники данных" : "Source Citations") {
                        ForEach(res.trace.sources.indices, id: \.self) { idx in
                            let src = res.trace.sources[idx]
                            VStack(alignment: .leading, spacing: 2) {
                                Text(src.sourceId).font(.caption.monospaced().bold())
                                Text(src.documentCode).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Сравнение и ретрофит" : "Retrofit Comparison")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let res = vm.result,
               let shareText = Self.formatShareText(
                   result: res,
                   pressureScale: scale,
                   atmosphericReference: atm,
                   language: lang,
                   isRU: isRU
               ) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareText) {
                        Label(isRU ? "Поделиться" : "Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(isPresented: $showTraceSheet) {
            if let trace = vm.result?.trace {
                CalculationTraceSheet(trace: trace, isRU: isRU)
            }
        }
    }

    @ViewBuilder
    private func comparisonRow(label: String, left: String, right: String) -> some View {
        HStack {
            Text(label)
                .font(.caption.weight(.medium))
                .frame(width: 92, alignment: .leading)
            Spacer()
            Text(left)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Text("→")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Text(right)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }
}
