import CalculationCore
import CoreUnits
import Foundation
import Observation
import SwiftUI
import ThermoEngine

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
                self.errorMessage = err.localizedDescription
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
            let tB = String(format: "%.1f", row.bubbleTemp.value(in: .celsius))
            let tD = String(format: "%.1f", row.dewTemp.value(in: .celsius))
            let pA = String(format: "%.2f", row.pressureAbs.value(in: .bar))
            let pG = String(format: "%.2f", row.pressureGauge.value(in: .bar))
            return tB.contains(q) || tD.contains(q) || pA.contains(q) || pG.contains(q)
        }
    }
}

/// Interactive Refrigerant P/T Table & Field Ruler (`M11`).
public struct PTTableView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var vm = PTTableViewModel()

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language
        let atm = env.unitPreferences.atmosphericReference

        List {
            // Live Danfoss Ref Tools-style interactive P/T Slider & Instant SH/SC
            Section(isRU ? "Живая линейка P/T" : "Live P/T Field Ruler") {
                VStack(alignment: .leading, spacing: 10) {
                    if let live = vm.livePoint(env: env) {
                        HStack(spacing: 8) {
                            liveMetricBox(title: "P bar(g)", value: EngineeringFormatting.formatNumber(live.pGaugeBar, decimals: 2, language: lang), color: AppTheme.accentTeal)
                            liveMetricBox(title: "P bar(a)", value: EngineeringFormatting.formatNumber(live.pAbsBar, decimals: 2, language: lang), color: AppTheme.accent)
                            liveMetricBox(title: isRU ? "Глайд" : "Glide", value: EngineeringFormatting.formatNumber(live.glideK, decimals: 2, language: lang) + " K", color: live.glideK > 0.05 ? .orange : .secondary)
                        }
                        HStack(spacing: 12) {
                            Text("T_bub: \(EngineeringFormatting.formatNumber(live.bubbleC, decimals: 1, language: lang)) °C")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("T_dew: \(EngineeringFormatting.formatNumber(live.dewC, decimals: 1, language: lang)) °C")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text(
                            isRU
                                ? "Температура \(String(format: "%.1f", vm.sliderTempC)) °C вне диапазона таблиц \(vm.refrigerant.rawValue)."
                                : "Temperature \(String(format: "%.1f", vm.sliderTempC)) °C is outside \(vm.refrigerant.rawValue) table bounds."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Slider(value: $vm.sliderTempC, in: -45...65, step: 0.5)
                        .tint(AppTheme.accent)

                    if let live = vm.livePoint(env: env) {
                        Divider()

                        Picker("", selection: $vm.liveCheckMode) {
                            Text(isRU ? "Перегрев SH" : "Superheat SH").tag(0)
                            Text(isRU ? "Переохлаждение SC" : "Subcooling SC").tag(1)
                        }
                        .pickerStyle(.segmented)

                        HStack {
                            NumericQuantityField(label: isRU ? "Т трубы" : "Pipe T", unit: "°C", text: $vm.measuredPipeTempText)
                            if let delta = vm.liveSHSC(live: live) {
                                Text(String(format: "%.1f K", delta))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(delta < 0 ? AppTheme.statusBlocked : AppTheme.statusValid)
                                    .frame(minWidth: 66, alignment: .trailing)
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

                Text(
                    String(
                        format: "P_atm = %.5f bar(a) • %@",
                        atm.pressure.value(in: .bar),
                        env.unitPreferences.atmosphericStationLabel
                    )
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)

                Button {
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
                        .foregroundStyle(.red)
                }
            }

            if let res = vm.result {
                if res.status == .blocked {
                    Section(isRU ? "Блокировка" : "Blocked") {
                        ForEach(res.blockers.indices, id: \.self) { idx in
                            let b = res.blockers[idx]
                            Text("[\(b.code)] \(b.message)")
                                .font(.caption)
                                .foregroundStyle(.red)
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
                            Text("T_bub").frame(maxWidth: .infinity, alignment: .leading)
                            Text("T_dew").frame(maxWidth: .infinity, alignment: .leading)
                            Text("ΔT").frame(width: 44, alignment: .trailing)
                            Text("bar(a)").frame(width: 58, alignment: .trailing)
                            Text("bar(g)").frame(width: 58, alignment: .trailing)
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
                                    .foregroundStyle(pt.glide.value(in: .kelvinDelta) > 0.05 ? .orange : .secondary)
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
        .navigationTitle(isRU ? "Линейка P/T" : "P/T Field Ruler")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if vm.result == nil {
                vm.loadTable(env: env)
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
    }
}
