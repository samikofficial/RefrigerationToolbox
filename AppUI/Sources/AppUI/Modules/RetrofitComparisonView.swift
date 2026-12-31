import CalculationCore
import CoreUnits
import Foundation
import Observation
import SwiftUI
import ThermoEngine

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
                        LabeledContent(
                            isRU ? "Δ Объемн. Q₀" : "Δ Volumetric Q₀",
                            value: String(format: "%+.1f %%", retro.volumetricCapacityChangeFraction.rawRatio * 100.0)
                        )
                        .monospacedDigit()
                        LabeledContent(
                            "Δ COP_theo",
                            value: String(format: "%+.1f %%", retro.copChangeFraction.rawRatio * 100.0)
                        )
                        .monospacedDigit()
                        LabeledContent(
                            isRU ? "Масло совместимо" : "Oil Compatible",
                            value: retro.oilCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Проверить / заменить" : "CHECK / CHANGE")
                        )
                        .foregroundStyle(retro.oilCompatible ? .green : .orange)
                        LabeledContent(
                            isRU ? "Медь совместима" : "Copper Compatible",
                            value: retro.copperCompatible ? (isRU ? "Норма" : "PASS") : (isRU ? "Запрещено" : "PROHIBITED")
                        )
                        .foregroundStyle(retro.copperCompatible ? .green : .red)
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
        .navigationTitle(isRU ? "Сравнение и ретрофит" : "Retrofit Comparison")
        .navigationBarTitleDisplayMode(.inline)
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
    }
}
