import CalculationCore
import CoreUnits
import EquipmentDatabase
import SwiftUI
import ThermoEngine

/// BITZER Software-style guided compressor selector:
/// user enters cooling capacity `Q₀`, evaporating temp `t₀`, condensing temp `tc`, and refrigerant,
/// and receives ranked verified catalog compressors covering the required swept volume `V_h`.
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
        public let requiredSweptM3H: Double
        public let displacementM3H: Double
        public let reservePercent: Double
        public let assumedEtaV: Double
    }

    private struct SelectionOutcome {
        let cycleResult: CalculationResult<M01CycleOutput>?
        let requiredSweptM3H: Double?
        let matches: [MatchedCompressor]
        let errorMessage: String?
    }

    @Environment(AppEnvironment.self) private var env

    @State private var isDetailed: Bool = false
    @State private var refrigerant: Refrigerant = .R404A
    @State private var capacityText: String = "10.0"
    @State private var evapTempText: String = "-10"
    @State private var condTempText: String = "40"
    @State private var superheatText: String = "7"
    @State private var subcoolingText: String = "3"
    @State private var typeFilter: TypeFilter = .all

    @State private var outcome: SelectionOutcome?

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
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

                    Divider()

                    inputRow(title: isRU ? "Холодопроизводительность Q₀" : "Cooling Capacity Q₀", unit: isRU ? "кВт" : "kW", text: $capacityText)
                    Divider()
                    inputRow(title: isRU ? "Температура кипения t₀" : "Evaporating Temp t₀", unit: "°C", text: $evapTempText)
                    Divider()
                    inputRow(title: isRU ? "Температура конденсации tc" : "Condensing Temp tc", unit: "°C", text: $condTempText)

                    if isDetailed {
                        Divider()
                        inputRow(title: isRU ? "Перегрев SH" : "Superheat SH", unit: "ΔK", text: $superheatText)
                        Divider()
                        inputRow(title: isRU ? "Переохлаждение SC" : "Subcooling SC", unit: "ΔK", text: $subcoolingText)
                        Divider()
                        Picker(isRU ? "Тип" : "Type", selection: $typeFilter) {
                            ForEach(TypeFilter.allCases) { f in
                                Text(f.label(isRU: isRU)).tag(f)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .engineeringCard()

                // Primary Action Button
                Button {
                    outcome = Self.evaluate(
                        env: env,
                        refrigerant: refrigerant,
                        capacityText: capacityText,
                        evapTempText: evapTempText,
                        condTempText: condTempText,
                        superheatText: superheatText,
                        subcoolingText: subcoolingText,
                        typeFilter: typeFilter,
                        isRU: isRU
                    )
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                        Text(isRU ? "Подобрать компрессоры" : "Find Compressors")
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
        .navigationTitle(isRU ? "Подбор компрессора" : "Compressor Selector")
        .navigationBarTitleDisplayMode(.large)
    }

    @ViewBuilder
    private func inputRow(title: String, unit: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline)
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
                    isRU ? "Подбор невозможен — проверьте режим" : "Selection blocked — check operating point",
                    systemImage: "xmark.octagon.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.statusBlocked)
                ForEach(res.blockers.indices, id: \.self) { idx in
                    Text(res.blockers[idx].message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .engineeringCard()
        } else if let res = outcome.cycleResult, let out = res.output {
            // 3-Column KPI Strip
            HStack(spacing: 10) {
                kpiTile(
                    title: isRU ? "Треб. Vₕ" : "Req. Vₕ",
                    value: outcome.requiredSweptM3H.map { String(format: "%.1f", $0) } ?? "—",
                    unit: "m³/h"
                )
                kpiTile(
                    title: "COP",
                    value: out.copEffective.map { String(format: "%.2f", $0.rawValue) } ?? "—",
                    unit: "eff"
                )
                kpiTile(
                    title: isRU ? "Конденс. Qk" : "Cond. Qk",
                    value: out.condenserHeatRejection.map { String(format: "%.1f", $0.value(in: .kilowatt)) } ?? "—",
                    unit: isRU ? "кВт" : "kW"
                )
            }

            // Matched Models
            VStack(alignment: .leading, spacing: 10) {
                Text(
                    isRU
                        ? "Подходящие модели BITZER (\(outcome.matches.count))"
                        : "Matching BITZER Models (\(outcome.matches.count))"
                )
                .font(.headline)

                if outcome.matches.isEmpty {
                    Text(
                        isRU
                            ? "В загруженном каталоге нет одиночных моделей под заданную производительность. Увеличьте число параллельных компрессоров или проверьте режим."
                            : "No single catalog compressor covers this duty. Consider a parallel rack or adjust the duty."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .engineeringCard()
                } else {
                    ForEach(outcome.matches) { item in
                        compressorCard(item: item, isRU: isRU)
                    }
                }
            }

            // Calm expandable assumptions & provenance (AGENTS.md §2.2 & §2.6)
            DisclosureGroup(isRU ? "Допущения и источники" : "Assumptions & Sources") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(
                        isRU
                            ? "• Подбор выполнен по расчётной объёмной подаче M01 с оценочным ηᵥ = 0.78 (поршневые) / 0.85 (винтовые) на 50 Гц."
                            : "• Ranked by M01 suction volume flow with ηᵥ = 0.78 (reciprocating) / 0.85 (screw) at 50 Hz."
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    Text(
                        isRU
                            ? "• Финальную точку, рабочий конверт и перегрев обязательно подтверждайте полиномами производителя."
                            : "• Always confirm final operating envelope and superheat with manufacturer polynomials."
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
    private func kpiTile(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.title3.monospacedDigit().bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
                Text(String(format: "+%.0f%%", item.reservePercent))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppTheme.accent.opacity(0.12))
                    .foregroundStyle(AppTheme.accent)
                    .clipShape(Capsule())
            }

            HStack(spacing: 16) {
                specPill(label: isRU ? "Подача" : "Swept", value: String(format: "%.1f m³/h", item.displacementM3H))
                if let iMax = rec.maxOperatingCurrent {
                    specPill(label: "I_max", value: String(format: "%.1f A", iMax.value(in: .ampere)))
                }
                if let oil = rec.oilType {
                    specPill(label: isRU ? "Масло" : "Oil", value: oil)
                }
                if let wt = rec.weight {
                    specPill(label: isRU ? "Масса" : "Mass", value: String(format: "%.0f kg", wt.value(in: .kilogram)))
                }
            }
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
    }

    // MARK: - Calculation Helper (outside @ViewBuilder)

    private static func evaluate(
        env: AppEnvironment,
        refrigerant: Refrigerant,
        capacityText: String,
        evapTempText: String,
        condTempText: String,
        superheatText: String,
        subcoolingText: String,
        typeFilter: TypeFilter,
        isRU: Bool
    ) -> SelectionOutcome {
        guard let qVal = parseDouble(capacityText), qVal > 0,
              let t0Val = parseDouble(evapTempText),
              let tcVal = parseDouble(condTempText),
              let shVal = parseDouble(superheatText), shVal >= 0,
              let scVal = parseDouble(subcoolingText), scVal >= 0 else {
            return SelectionOutcome(
                cycleResult: nil,
                requiredSweptM3H: nil,
                matches: [],
                errorMessage: isRU ? "Проверьте числовые значения (Q₀ > 0, SH/SC ≥ 0)." : "Check numeric inputs (Q₀ > 0, SH/SC ≥ 0)."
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
                return SelectionOutcome(cycleResult: cycleRes, requiredSweptM3H: nil, matches: [], errorMessage: nil)
            }
            let vSucM3H = vSuc.value(in: .cubicMetersPerHour)
            let matches = matchCompressors(
                env: env,
                suctionVolumeM3H: vSucM3H,
                typeFilter: typeFilter
            )
            return SelectionOutcome(
                cycleResult: cycleRes,
                requiredSweptM3H: vSucM3H / 0.78,
                matches: matches,
                errorMessage: nil
            )
        } catch {
            return SelectionOutcome(cycleResult: nil, requiredSweptM3H: nil, matches: [], errorMessage: error.localizedDescription)
        }
    }

    static func matchCompressors(
        env: AppEnvironment,
        suctionVolumeM3H: Double,
        typeFilter: TypeFilter = .all
    ) -> [MatchedCompressor] {
        guard let queryService = env.compressorQueryService else { return [] }
        let candidates = queryService.records.filter { rec in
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
            guard let disp = rec.displacement50Hz else { continue }
            let dispM3H = disp.value(in: .cubicMetersPerHour)
            let isScrew = rec.compressorType == .screwSemihermetic || rec.compressorType == .screwOpen
            let etaV = isScrew ? 0.85 : 0.78
            let reqVH = suctionVolumeM3H / etaV
            guard dispM3H >= reqVH * 0.98 else { continue }
            let reserve = ((dispM3H / reqVH) - 1.0) * 100.0
            guard reserve <= 65.0 else { continue }
            scored.append(
                MatchedCompressor(
                    id: rec.compressorId,
                    record: rec,
                    requiredSweptM3H: reqVH,
                    displacementM3H: dispM3H,
                    reservePercent: max(0.0, reserve),
                    assumedEtaV: etaV
                )
            )
        }
        return Array(scored.sorted { $0.reservePercent < $1.reservePercent }.prefix(8))
    }

    private static func parseDouble(_ raw: String) -> Double? {
        Double(raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}
