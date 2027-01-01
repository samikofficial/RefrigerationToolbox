import CalculationCore
import CoreUnits
import Foundation
import Observation
import ReportEngine
import SwiftUI
import ThermoEngine
#if canImport(UIKit)
import UIKit
#endif

/// `@MainActor @Observable` view model for the interactive Refrigerant P/T Table & Field Ruler.
/// Delegates 100% of saturation lookups to `M11RefrigerantPTCalculator` / `ThermoProvider`
/// (zero thermodynamic formulas in UI).
@MainActor
@Observable
public final class PTTableViewModel {
    public var refrigerant: Refrigerant = .R404A
    public var tempReference: TemperatureReference = .dewPoint
    public var stepKelvin: Double = 5.0
    public var startTempC: String = "-40.0"
    public var endTempC: String = "60.0"
    public var filterText: String = ""

    // Live interactive P/T field ruler slider & SH/SC check
    public var sliderTempC: Double = -10.0
    public var measuredPipeTempText: String = "-3.0"
    public var liveCheckMode: Int = 0 // 0: SH (dew), 1: SC (bubble)

    public var isLoading: Bool = false
    public var result: CalculationResult<M11Output>?
    public var errorMessage: String?

    public init() {}

    private struct Snapshot: Sendable {
        let refrigerant: Refrigerant
        let tempReference: TemperatureReference
        let stepKelvin: Double
        let startTempC: String
        let endTempC: String
    }

    public func loadTable(env: AppEnvironment) {
        errorMessage = nil
        let isRU = env.unitPreferences.isRU
        let thermo = env.thermo
        let atm = env.unitPreferences.atmosphericReference
        let snapshot = Snapshot(
            refrigerant: refrigerant,
            tempReference: tempReference,
            stepKelvin: stepKelvin,
            startTempC: startTempC,
            endTempC: endTempC
        )

        isLoading = true
        Task { [weak self] in
            guard let self else { return }
            let outcome: Result<CalculationResult<M11Output>, Error> = await Task.detached(priority: .userInitiated) {
                guard let tStart = Double(snapshot.startTempC.replacingOccurrences(of: ",", with: ".")),
                      let tEnd = Double(snapshot.endTempC.replacingOccurrences(of: ",", with: ".")),
                      tStart.isFinite, tEnd.isFinite, tEnd > tStart else {
                    throw UnitError.nonFiniteValue(quantity: "Temperature range (start < end required)")
                }
                let op = M11Operation.saturationTable(
                    startTemp: try Temperature.celsius(tStart),
                    endTemp: try Temperature.celsius(tEnd),
                    step: try TemperatureDelta.kelvinDelta(snapshot.stepKelvin),
                    reference: snapshot.tempReference,
                    atmosphericReference: atm
                )
                let input = M11Input(mode: .fast, refrigerant: snapshot.refrigerant, operation: op)
                return M11RefrigerantPTCalculator().calculate(input: input, thermo: thermo)
            }.result

            self.isLoading = false
            switch outcome {
            case .success(let res):
                self.result = res
            case .failure(let err):
                self.errorMessage = EngineeringFormatting.localizedError(err, isRU: isRU)
                self.result = nil
            }
        }
    }

    public func livePoint(env: AppEnvironment) -> (bubbleC: Double, dewC: Double, glideK: Double, pAbsBar: Double, pGaugeBar: Double)? {
        guard let tSat = try? Temperature.celsius(sliderTempC),
              let pair = try? env.thermo.saturationPressures(refrigerant: refrigerant, at: tSat, reference: tempReference) else {
            return nil
        }
        let pAbs = pair.pressure
        let pGauge = pAbs.gauge(relativeTo: env.unitPreferences.atmosphericReference)
        return (
            pair.bubbleTemp.value(in: .celsius),
            pair.dewTemp.value(in: .celsius),
            pair.glide.value(in: .kelvinDelta),
            pAbs.value(in: .bar),
            pGauge.value(in: .bar)
        )
    }

    public func liveSHSC(live: (bubbleC: Double, dewC: Double, glideK: Double, pAbsBar: Double, pGaugeBar: Double)) -> Double? {
        guard let pipeC = Double(measuredPipeTempText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")),
              pipeC.isFinite else { return nil }
        return liveCheckMode == 0 ? (pipeC - live.dewC) : (live.bubbleC - pipeC)
    }

    public func filteredRows(from rows: [M11SaturationPoint]) -> [M11SaturationPoint] {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !q.isEmpty else { return rows }
        return rows.filter { row in
            let tB = EngineeringFormatting.formatNumber(row.bubbleTemp.value(in: .celsius), decimals: 1, language: .en)
            let tD = EngineeringFormatting.formatNumber(row.dewTemp.value(in: .celsius), decimals: 1, language: .en)
            let pA = EngineeringFormatting.formatNumber(row.pressureAbs.value(in: .bar), decimals: 2, language: .en)
            let pG = EngineeringFormatting.formatNumber(row.pressureGauge.value(in: .bar), decimals: 2, language: .en)
            return tB.contains(q) || tD.contains(q) || pA.contains(q) || pG.contains(q)
        }
    }
}

/// Interactive Refrigerant P/T Table & Field Ruler (`M11`).
public struct PTTableView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var vm = PTTableViewModel()
    #if canImport(UIKit)
    @State private var copiedLiveReadout: Bool = false
    @State private var copyResetTask: Task<Void, Never>? = nil
    #endif

    public init() {}

    public static func formatLiveReadout(
        refrigerant: Refrigerant,
        pGaugeBar: Double,
        pAbsBar: Double,
        bubbleC: Double,
        dewC: Double,
        glideK: Double,
        shscDeltaK: Double?,
        isSuperheat: Bool,
        isRU: Bool
    ) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let pG = EngineeringFormatting.formatNumber(pGaugeBar, decimals: 2, language: lang)
        let pA = EngineeringFormatting.formatNumber(pAbsBar, decimals: 2, language: lang)
        let b = EngineeringFormatting.formatNumber(bubbleC, decimals: 1, language: lang)
        let d = EngineeringFormatting.formatNumber(dewC, decimals: 1, language: lang)
        let g = EngineeringFormatting.formatNumber(glideK, decimals: 2, language: lang)

        var lines: [String] = isRU
            ? [
                "\(refrigerant.rawValue) • \(pG) бар(и) / \(pA) бар(а)",
                "Кипение (bubble): \(b) °C • Роса (dew): \(d) °C • Глайд: \(g) К"
            ]
            : [
                "\(refrigerant.rawValue) • \(pG) bar(g) / \(pA) bar(a)",
                "Bubble: \(b) °C • Dew: \(d) °C • Glide: \(g) K"
            ]

        if let delta = shscDeltaK {
            let deltaStr = EngineeringFormatting.formatNumber(delta, decimals: 1, language: lang)
            if isRU {
                lines.append(isSuperheat ? "Перегрев (SH): \(deltaStr) К" : "Переохлаждение (SC): \(deltaStr) К")
            } else {
                lines.append(isSuperheat ? "Superheat (SH): \(deltaStr) K" : "Subcooling (SC): \(deltaStr) K")
            }
        }
        return lines.joined(separator: "\n")
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language

        List {
            // Live Danfoss Ref Tools-style interactive P/T Slider & Instant SH/SC
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text(isRU ? "Живая линейка давления и температуры" : "Live P/T Field Ruler")
                            .font(.subheadline.weight(.semibold))
                        HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
                        Spacer()
                        Text("\(vm.refrigerant.rawValue)")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(AppTheme.accent.opacity(0.12))
                            .foregroundStyle(AppTheme.accent)
                            .clipShape(Capsule())
                    }

                    if !env.unitPreferences.favoriteRefrigerants.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(env.unitPreferences.favoriteRefrigerants, id: \.self) { ref in
                                    let isSelected = (vm.refrigerant == ref)
                                    Button {
                                        AppHaptics.selection()
                                        vm.refrigerant = ref
                                        vm.loadTable(env: env)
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

                    if let live = vm.livePoint(env: env) {
                        HStack(spacing: 8) {
                            liveMetricBox(
                                title: isRU ? "Манометр (изб.)" : "Gauge bar(g)",
                                value: "\(EngineeringFormatting.formatNumber(live.pGaugeBar, decimals: 2, language: lang)) \(isRU ? "бар" : "bar")",
                                color: AppTheme.accentTeal
                            )
                            liveMetricBox(
                                title: isRU ? "Абсолютное" : "Absolute bar(a)",
                                value: "\(EngineeringFormatting.formatNumber(live.pAbsBar, decimals: 2, language: lang)) \(isRU ? "бар" : "bar")",
                                color: AppTheme.accent
                            )
                            liveMetricBox(
                                title: isRU ? "Глайд" : "Glide",
                                value: "\(EngineeringFormatting.formatNumber(live.glideK, decimals: 2, language: lang)) \(isRU ? "К" : "K")",
                                color: live.glideK > 0.05 ? AppTheme.statusWarning : .secondary
                            )
                        }
                        HStack(spacing: 10) {
                            Text(
                                isRU
                                    ? "Жидкость (кипение): \(EngineeringFormatting.formatNumber(live.bubbleC, decimals: 1, language: lang)) °C"
                                    : "Bubble (liquid): \(EngineeringFormatting.formatNumber(live.bubbleC, decimals: 1, language: lang)) °C"
                            )
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            Spacer()
                            Text(
                                isRU
                                    ? "Пар (роса): \(EngineeringFormatting.formatNumber(live.dewC, decimals: 1, language: lang)) °C"
                                    : "Dew (vapor): \(EngineeringFormatting.formatNumber(live.dewC, decimals: 1, language: lang)) °C"
                            )
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                        #if canImport(UIKit)
                        Button {
                            UIPasteboard.general.string = Self.formatLiveReadout(
                                refrigerant: vm.refrigerant,
                                pGaugeBar: live.pGaugeBar,
                                pAbsBar: live.pAbsBar,
                                bubbleC: live.bubbleC,
                                dewC: live.dewC,
                                glideK: live.glideK,
                                shscDeltaK: vm.liveSHSC(live: live),
                                isSuperheat: vm.liveCheckMode == 0,
                                isRU: isRU
                            )
                            AppHaptics.selection()
                            copiedLiveReadout = true
                            copyResetTask?.cancel()
                            copyResetTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                guard !Task.isCancelled else { return }
                                copiedLiveReadout = false
                            }
                        } label: {
                            Label(
                                copiedLiveReadout
                                    ? (isRU ? "Скопировано" : "Copied")
                                    : (isRU ? "Скопировать P/T" : "Copy P/T"),
                                systemImage: copiedLiveReadout ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(copiedLiveReadout ? AppTheme.statusValid : AppTheme.accent)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            copiedLiveReadout
                                ? (isRU ? "Показания P/T скопированы" : "Live P/T readout copied")
                                : (isRU ? "Скопировать текущие показания давления и температуры" : "Copy live pressure and temperature readout")
                        )
                        #endif
                    } else {
                        let sliderStr = EngineeringFormatting.formatNumber(vm.sliderTempC, decimals: 1, language: lang)
                        Text(
                            isRU
                                ? "Температура \(sliderStr) °C вне диапазона таблиц \(vm.refrigerant.rawValue)."
                                : "Temperature \(sliderStr) °C is outside \(vm.refrigerant.rawValue) table bounds."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Slider(value: $vm.sliderTempC, in: -45...65, step: 0.5)
                        .tint(AppTheme.accent)
                        .onChange(of: vm.sliderTempC) { oldValue, newValue in
                            if (oldValue < 0 && newValue >= 0) || (oldValue > 0 && newValue <= 0) {
                                AppHaptics.impactLight()
                            }
                        }

                    if let live = vm.livePoint(env: env) {
                        Divider()

                        HStack(spacing: 6) {
                            Picker("", selection: $vm.liveCheckMode) {
                                Text(isRU ? "Перегрев (SH)" : "Superheat (SH)").tag(0)
                                Text(isRU ? "Переохлаждение (SC)" : "Subcooling (SC)").tag(1)
                            }
                            .pickerStyle(.segmented)
                            HelpInfoButton(
                                help: vm.liveCheckMode == 0 ? EngineeringHelpCatalog.superheat : EngineeringHelpCatalog.subcooling,
                                isRU: isRU
                            )
                        }

                        NumericQuantityField(
                            label: isRU ? "Темп. трубы (датчик)" : "Pipe Temp (sensor)",
                            unit: "°C",
                            text: $vm.measuredPipeTempText,
                            subtitle: vm.liveCheckMode == 0
                                ? (isRU ? "На выходе испарителя (от пара dew)" : "At evaporator outlet (from dew)")
                                : (isRU ? "На выходе конденсатора (от жидкости bubble)" : "At condenser outlet (from bubble)"),
                            isRU: isRU
                        )

                        if let delta = vm.liveSHSC(live: live) {
                            let diag = shscDiagnosis(value: delta, isSuperheat: vm.liveCheckMode == 0, isRU: isRU)
                            HStack(spacing: 8) {
                                Text("\(EngineeringFormatting.formatNumber(delta, decimals: 1, language: lang)) \(isRU ? "К" : "K")")
                                    .font(.title3.monospacedDigit().weight(.bold))
                                    .foregroundStyle(diag.color)
                                Text(diag.message)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(diag.color)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(diag.color.opacity(0.12))
                                    .clipShape(Capsule())
                                Spacer()
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section(isRU ? "Параметры таблицы P/T" : "P/T Table Parameters") {
                Picker(isRU ? "Хладагент" : "Refrigerant", selection: $vm.refrigerant) {
                    ForEach(Refrigerant.allCases, id: \.self) { ref in
                        Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                    }
                }

                TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)

                Picker(isRU ? "Шаг температуры" : "Temperature Step", selection: $vm.stepKelvin) {
                    Text("2 K").tag(2.0)
                    Text("5 K").tag(5.0)
                }
                .pickerStyle(.segmented)

                HStack {
                    NumericQuantityField(label: isRU ? "От" : "From", unit: "°C", text: $vm.startTempC)
                    NumericQuantityField(label: isRU ? "До" : "To", unit: "°C", text: $vm.endTempC)
                }

                Text(env.unitPreferences.atmosphericStationLabel)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button {
                    AppHaptics.impactLight()
                    vm.loadTable(env: env)
                } label: {
                    HStack {
                        Spacer()
                        if vm.isLoading { ProgressView().padding(.trailing, 6) }
                        Text(isRU ? "Построить таблицу" : "Generate Table")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(vm.isLoading)
            }

            if let errorMessage = vm.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.statusBlocked)
                }
            }

            if let res = vm.result {
                if res.status == .blocked {
                    Section(isRU ? "Блокировка" : "Blocked") {
                        ForEach(res.blockers.indices, id: \.self) { idx in
                            let b = res.blockers[idx]
                            Text("[\(b.code)] \(b.message)")
                                .font(.caption)
                                .foregroundStyle(AppTheme.statusBlocked)
                        }
                    }
                } else if let rows = res.output?.tableRows {
                    let shown = vm.filteredRows(from: rows)
                    Section(
                        isRU
                            ? "Таблица \(vm.refrigerant.rawValue) (\(shown.count) строк)"
                            : "\(vm.refrigerant.rawValue) Table (\(shown.count) rows)"
                    ) {
                        HStack {
                            Text(isRU ? "Жидк." : "T_bub").frame(maxWidth: .infinity, alignment: .leading)
                            Text(isRU ? "Пар" : "T_dew").frame(maxWidth: .infinity, alignment: .leading)
                            Text(isRU ? "Глайд" : "ΔT").frame(width: 44, alignment: .trailing)
                            Text(isRU ? "абс." : "bar(a)").frame(width: 58, alignment: .trailing)
                            Text(isRU ? "изб." : "bar(g)").frame(width: 58, alignment: .trailing)
                        }
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)

                        ForEach(shown.indices, id: \.self) { idx in
                            let pt = shown[idx]
                            HStack {
                                Text(EngineeringFormatting.formatNumber(pt.bubbleTemp.value(in: .celsius), decimals: 1, language: lang))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(EngineeringFormatting.formatNumber(pt.dewTemp.value(in: .celsius), decimals: 1, language: lang))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(EngineeringFormatting.formatNumber(pt.glide.value(in: .kelvinDelta), decimals: 2, language: lang))
                                    .foregroundStyle(pt.glide.value(in: .kelvinDelta) > 0.05 ? AppTheme.statusWarning : .secondary)
                                    .frame(width: 44, alignment: .trailing)
                                Text(EngineeringFormatting.formatNumber(pt.pressureAbs.value(in: .bar), decimals: 2, language: lang))
                                    .foregroundStyle(.blue)
                                    .frame(width: 58, alignment: .trailing)
                                Text(EngineeringFormatting.formatNumber(pt.pressureGauge.value(in: .bar), decimals: 2, language: lang))
                                    .foregroundStyle(.teal)
                                    .frame(width: 58, alignment: .trailing)
                            }
                            .font(.caption.monospacedDigit())
                        }
                    }
                }
            }
        }
        .searchable(
            text: $vm.filterText,
            prompt: isRU ? "Фильтр по T (°C) или P (bar)" : "Filter by T (°C) or P (bar)"
        )
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Линейка P/T" : "P/T Field Ruler")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let live = vm.livePoint(env: env) {
                    let isSH = vm.liveCheckMode == 0
                    let shsc = vm.liveSHSC(live: live)
                    let diag = shsc.map { shscDiagnosis(value: $0, isSuperheat: isSH, isRU: isRU).message }
                    ShareLink(
                        item: Self.formatLivePointShareText(
                            refrigerant: vm.refrigerant,
                            bubbleC: live.bubbleC,
                            dewC: live.dewC,
                            glideK: live.glideK,
                            pAbsBar: live.pAbsBar,
                            pGaugeBar: live.pGaugeBar,
                            stationLabel: env.unitPreferences.atmosphericStationLabel,
                            shscValueK: shsc,
                            isSuperheat: isSH,
                            diagnosis: diag,
                            isRU: isRU
                        )
                    ) {
                        Label(isRU ? "Поделиться" : "Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .onAppear {
            if vm.result == nil {
                vm.loadTable(env: env)
            }
        }
    }

    /// Formats the active P/T field-ruler reading as deterministic RU/EN plain text for one-tap sharing.
    public static func formatLivePointShareText(
        refrigerant: Refrigerant,
        bubbleC: Double,
        dewC: Double,
        glideK: Double,
        pAbsBar: Double,
        pGaugeBar: Double,
        stationLabel: String,
        shscValueK: Double?,
        isSuperheat: Bool,
        diagnosis: String?,
        isRU: Bool
    ) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        var lines: [String] = []
        lines.append(isRU ? "Линейка P/T — \(refrigerant.rawValue)" : "P/T Field Ruler — \(refrigerant.rawValue)")
        lines.append(
            (isRU ? "T_bub (жидкость): " : "T_bub (liquid): ")
                + EngineeringFormatting.formatNumber(bubbleC, decimals: 1, language: lang) + " °C"
        )
        lines.append(
            (isRU ? "T_dew (пар): " : "T_dew (vapor): ")
                + EngineeringFormatting.formatNumber(dewC, decimals: 1, language: lang) + " °C"
        )
        if glideK > 0.05 {
            lines.append(
                (isRU ? "Глайд ΔT: " : "Glide ΔT: ")
                    + EngineeringFormatting.formatNumber(glideK, decimals: 2, language: lang) + " K"
            )
        }
        lines.append(
            "P_abs: "
                + EngineeringFormatting.formatNumber(pAbsBar, decimals: 2, language: lang)
                + (isRU ? " бар(а)" : " bar(a)")
        )
        lines.append(
            "P_gauge: "
                + EngineeringFormatting.formatNumber(pGaugeBar, decimals: 2, language: lang)
                + (isRU ? " бар(и)" : " bar(g)")
        )
        if let shscValueK {
            let label = isSuperheat
                ? (isRU ? "Перегрев (SH): " : "Superheat (SH): ")
                : (isRU ? "Переохлаждение (SC): " : "Subcooling (SC): ")
            var line = label + EngineeringFormatting.formatNumber(shscValueK, decimals: 1, language: lang) + " K"
            if let diagnosis, !diagnosis.isEmpty {
                line += " — \(diagnosis)"
            }
            lines.append(line)
        }
        lines.append(stationLabel)
        return lines.joined(separator: "\n")
    }

    private func shscDiagnosis(value: Double, isSuperheat: Bool, isRU: Bool) -> (message: String, color: Color) {
        if isSuperheat {
            if value < 3.0 {
                return (isRU ? "Опасно: риск гидроудара" : "Danger: floodback risk", AppTheme.statusBlocked)
            } else if value < 5.0 {
                return (isRU ? "Низкий перегрев" : "Low superheat", AppTheme.statusWarning)
            } else if value <= 8.0 {
                return (isRU ? "Норма (5–8 К)" : "Normal (5–8 K)", AppTheme.statusValid)
            } else if value <= 12.0 {
                return (isRU ? "Повышенный" : "Elevated", AppTheme.statusWarning)
            } else {
                return (isRU ? "Высокий — проверьте ТРВ / заправку" : "High — check TXV / charge", AppTheme.statusBlocked)
            }
        } else {
            if value < 1.0 {
                return (isRU ? "Риск вскипания перед ТРВ" : "Flash gas risk before TXV", AppTheme.statusBlocked)
            } else if value < 2.0 {
                return (isRU ? "Низкое переохлаждение" : "Low subcooling", AppTheme.statusWarning)
            } else if value <= 5.0 {
                return (isRU ? "Норма (2–5 К)" : "Normal (2–5 K)", AppTheme.statusValid)
            } else if value <= 8.0 {
                return (isRU ? "Повышенное" : "Elevated", AppTheme.statusWarning)
            } else {
                return (isRU ? "Высокое — возможна перезаправка" : "High — possible overcharge", AppTheme.statusWarning)
            }
        }
    }

    @ViewBuilder
    private func liveMetricBox(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(AppTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
