import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import Observation
import ReportEngine
import SwiftUI
import ThermoEngine

/// Explicit EN 12900 plant comparison preset (user-triggered, zero silent substitution).
public struct ScenarioPreset: Identifiable, Sendable {
    public let id: String
    public let titleRU: String
    public let titleEN: String
    public let baselineRefrigerant: Refrigerant
    public let alt1Refrigerant: Refrigerant
    public let alt1CapexDeltaText: String
    public let alt2Refrigerant: Refrigerant
    public let alt2CapexDeltaText: String
    public let coolingLoadKWText: String
    public let evapTempText: String
    public let condTempText: String
    public let superheatText: String
    public let subcoolingText: String
    public let annualHoursText: String
    public let tariffRUBPerKWhText: String
    public let tempReference: TemperatureReference
}

/// `@MainActor @Observable` coordinator for refrigerant plant scenario comparison.
/// Captures a `Sendable` snapshot on `@MainActor`, runs `M01CycleCalculator` and
/// `PlantScenarioComparator` on `Task.detached`, and enforces `.blocked` zero-number guards
/// (zero engineering formulas or hidden refrigerant substitutions in UI).
@MainActor
@Observable
public final class ScenarioComparisonViewModel {
    public var baselineRefrigerant: Refrigerant = .R404A

    public var alt1Enabled: Bool = true
    public var alt1Refrigerant: Refrigerant = .R448A
    public var alt1CapexDeltaText: String = "0"

    public var alt2Enabled: Bool = true
    public var alt2Refrigerant: Refrigerant = .R290
    public var alt2CapexDeltaText: String = "150000"

    public var coolingLoadKWText: String = "15.0"
    public var evapTempText: String = "-10.0"
    public var condTempText: String = "40.0"
    public var superheatText: String = "10.0"
    public var subcoolingText: String = "2.0"
    public var isentropicEffText: String = "70.0"
    public var electromechanicalEffText: String = "90.0"

    public var annualHoursText: String = "6000.0"
    public var tariffRUBPerKWhText: String = "7.50"
    public var tempReference: TemperatureReference = .dewPoint

    public var isRunning: Bool = false
    public var comparisonResult: CalculationResult<PlantScenarioComparisonOutput>?
    public var baselineSnapshot: PlantScenarioSnapshot?
    public var scenarioBlockers: [CalculationWarning] = []
    public var errorMessage: String?

    public init() {}

    public func applyPreset(_ preset: ScenarioPreset) {
        baselineRefrigerant = preset.baselineRefrigerant
        alt1Enabled = true
        alt1Refrigerant = preset.alt1Refrigerant
        alt1CapexDeltaText = preset.alt1CapexDeltaText
        alt2Enabled = true
        alt2Refrigerant = preset.alt2Refrigerant
        alt2CapexDeltaText = preset.alt2CapexDeltaText
        coolingLoadKWText = preset.coolingLoadKWText
        evapTempText = preset.evapTempText
        condTempText = preset.condTempText
        superheatText = preset.superheatText
        subcoolingText = preset.subcoolingText
        annualHoursText = preset.annualHoursText
        tariffRUBPerKWhText = preset.tariffRUBPerKWhText
        tempReference = preset.tempReference
        comparisonResult = nil
        baselineSnapshot = nil
        scenarioBlockers = []
        errorMessage = nil
    }

    public func matchesPreset(_ preset: ScenarioPreset) -> Bool {
        baselineRefrigerant == preset.baselineRefrigerant
            && alt1Enabled
            && alt1Refrigerant == preset.alt1Refrigerant
            && alt1CapexDeltaText == preset.alt1CapexDeltaText
            && alt2Enabled
            && alt2Refrigerant == preset.alt2Refrigerant
            && alt2CapexDeltaText == preset.alt2CapexDeltaText
            && coolingLoadKWText == preset.coolingLoadKWText
            && evapTempText == preset.evapTempText
            && condTempText == preset.condTempText
            && superheatText == preset.superheatText
            && subcoolingText == preset.subcoolingText
            && annualHoursText == preset.annualHoursText
            && tariffRUBPerKWhText == preset.tariffRUBPerKWhText
            && tempReference == preset.tempReference
    }

    private struct AlternativeSpec: Sendable {
        let id: String
        let refrigerant: Refrigerant
        let capexDeltaText: String
    }

    private struct Snapshot: Sendable {
        let baselineRefrigerant: Refrigerant
        let alternatives: [AlternativeSpec]
        let coolingLoadKWText: String
        let evapTempText: String
        let condTempText: String
        let superheatText: String
        let subcoolingText: String
        let isentropicEffText: String
        let electromechanicalEffText: String
        let annualHoursText: String
        let tariffRUBPerKWhText: String
        let tempReference: TemperatureReference
        let atmosphericReference: AtmosphericReference
    }

    private struct RunOutcome: Sendable {
        let baseline: PlantScenarioSnapshot?
        let comparison: CalculationResult<PlantScenarioComparisonOutput>?
        let blockers: [CalculationWarning]
    }

    private nonisolated static func parseFinite(_ text: String, label: String) throws -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: label)
        }
        return value
    }

    private struct SnapshotBlockersError: Error {
        let warnings: [CalculationWarning]
    }

    private nonisolated static func buildSnapshot(
        id: String,
        refrigerant: Refrigerant,
        capexRUB: Double,
        loadKW: ThermalPower,
        t0: Temperature,
        tc: Temperature,
        sh: TemperatureDelta,
        sc: TemperatureDelta,
        etaIs: Percentage,
        etaEm: Percentage,
        annualHours: TimeDuration,
        tariffRUBPerKWh: Double,
        tempReference: TemperatureReference,
        atm: AtmosphericReference,
        thermo: any ThermoProvider
    ) -> Result<PlantScenarioSnapshot, SnapshotBlockersError> {
        let input = M01CycleInput(
            mode: .fast,
            refrigerant: refrigerant,
            evaporationSpec: .temperature(t0, reference: tempReference),
            condensationSpec: .temperature(tc, reference: tempReference),
            usefulSuperheat: sh,
            subcooling: sc,
            targetCoolingCapacity: loadKW,
            isentropicEfficiency: etaIs,
            electromechanicalEfficiency: etaEm,
            atmosphericReference: atm
        )
        let cycleResult = M01CycleCalculator.calculate(input: input, thermo: thermo)
        guard cycleResult.status != .blocked, let output = cycleResult.output else {
            return .failure(SnapshotBlockersError(warnings: cycleResult.blockers.isEmpty
                ? [CalculationWarning(severity: .blocker, code: "M01_BLOCKED", message: "M01 cycle calculation blocked for \(refrigerant.rawValue).", affectedParameter: id)]
                : cycleResult.blockers))
        }

        guard let pEl = output.electricalPowerInput, let cop = output.copEffective else {
            return .failure(SnapshotBlockersError(warnings: [
                CalculationWarning(
                    severity: .blocker,
                    code: "M01_MISSING_ELECTRICAL_POWER",
                    message: "Missing electrical power or effective COP from M01 for \(refrigerant.rawValue).",
                    affectedParameter: id
                )
            ]))
        }

        let annualKWhValue = pEl.value(in: .kilowatt) * annualHours.value(in: .hour)
        let annualCostValue = annualKWhValue * tariffRUBPerKWh
        guard let annualEnergy = try? ElectricalEnergy.kWh(annualKWhValue),
              let annualCost = try? CurrencyAmount(amount: annualCostValue, currency: .rub),
              let capex = try? CurrencyAmount(amount: capexRUB, currency: .rub) else {
            return .failure(SnapshotBlockersError(warnings: [
                CalculationWarning(
                    severity: .blocker,
                    code: "SCENARIO_NUMERICAL_ERROR",
                    message: "Non-finite energy or currency value for \(refrigerant.rawValue).",
                    affectedParameter: id
                )
            ]))
        }

        return .success(
            PlantScenarioSnapshot(
                id: id,
                name: refrigerant.rawValue,
                refrigerant: refrigerant,
                coolingCapacity: loadKW,
                electricalPower: pEl,
                cop: cop,
                annualEnergy: annualEnergy,
                annualOperatingCost: annualCost,
                capex: capex,
                en378SafetyStatus: nil,
                sources: cycleResult.trace.sources
            )
        )
    }

    public func runComparison(env: AppEnvironment) {
        errorMessage = nil
        comparisonResult = nil
        baselineSnapshot = nil
        scenarioBlockers = []

        var alts: [AlternativeSpec] = []
        if alt1Enabled {
            alts.append(AlternativeSpec(id: "alt-1", refrigerant: alt1Refrigerant, capexDeltaText: alt1CapexDeltaText))
        }
        if alt2Enabled {
            alts.append(AlternativeSpec(id: "alt-2", refrigerant: alt2Refrigerant, capexDeltaText: alt2CapexDeltaText))
        }

        let isRU = env.unitPreferences.isRU
        let thermo = env.thermo
        let snapshot = Snapshot(
            baselineRefrigerant: baselineRefrigerant,
            alternatives: alts,
            coolingLoadKWText: coolingLoadKWText,
            evapTempText: evapTempText,
            condTempText: condTempText,
            superheatText: superheatText,
            subcoolingText: subcoolingText,
            isentropicEffText: isentropicEffText,
            electromechanicalEffText: electromechanicalEffText,
            annualHoursText: annualHoursText,
            tariffRUBPerKWhText: tariffRUBPerKWhText,
            tempReference: tempReference,
            atmosphericReference: env.unitPreferences.atmosphericReference
        )

        isRunning = true
        Task { [weak self] in
            guard let self else { return }
            let outcome: Result<RunOutcome, Error> = await Task.detached(priority: .userInitiated) {
                let q0 = try ThermalPower.kW(Self.parseFinite(snapshot.coolingLoadKWText, label: "Q0 (kW)"))
                let t0 = try Temperature.celsius(Self.parseFinite(snapshot.evapTempText, label: "T0 (°C)"))
                let tc = try Temperature.celsius(Self.parseFinite(snapshot.condTempText, label: "Tc (°C)"))
                let sh = try TemperatureDelta.kelvinDelta(Self.parseFinite(snapshot.superheatText, label: "SH (ΔK)"))
                let sc = try TemperatureDelta.kelvinDelta(Self.parseFinite(snapshot.subcoolingText, label: "SC (ΔK)"))
                let etaIs = try Percentage(percent: Self.parseFinite(snapshot.isentropicEffText, label: "η_is (%)"))
                let etaEm = try Percentage(percent: Self.parseFinite(snapshot.electromechanicalEffText, label: "η_em (%)"))
                let hours = try TimeDuration.hours(Self.parseFinite(snapshot.annualHoursText, label: "Operating hours"))
                let tariff = try Self.parseFinite(snapshot.tariffRUBPerKWhText, label: "Electricity tariff (RUB/kWh)")

                guard !snapshot.alternatives.isEmpty else {
                    return RunOutcome(
                        baseline: nil,
                        comparison: nil,
                        blockers: [
                            CalculationWarning(
                                severity: .blocker,
                                code: "SCENARIO_NO_ALTERNATIVES",
                                message: "Enable at least one alternative scenario.",
                                affectedParameter: "alternatives"
                            )
                        ]
                    )
                }

                let baseRes = Self.buildSnapshot(
                    id: "baseline",
                    refrigerant: snapshot.baselineRefrigerant,
                    capexRUB: 0.0,
                    loadKW: q0,
                    t0: t0,
                    tc: tc,
                    sh: sh,
                    sc: sc,
                    etaIs: etaIs,
                    etaEm: etaEm,
                    annualHours: hours,
                    tariffRUBPerKWh: tariff,
                    tempReference: snapshot.tempReference,
                    atm: snapshot.atmosphericReference,
                    thermo: thermo
                )

                guard case .success(let baseSnap) = baseRes else {
                    if case .failure(let err) = baseRes {
                        return RunOutcome(baseline: nil, comparison: nil, blockers: err.warnings)
                    }
                    return RunOutcome(baseline: nil, comparison: nil, blockers: [])
                }

                var altSnaps: [PlantScenarioSnapshot] = []
                var collectedBlockers: [CalculationWarning] = []

                for spec in snapshot.alternatives {
                    let capexDelta = try Self.parseFinite(spec.capexDeltaText, label: "ΔCAPEX (\(spec.refrigerant.rawValue))")
                    let altRes = Self.buildSnapshot(
                        id: spec.id,
                        refrigerant: spec.refrigerant,
                        capexRUB: capexDelta,
                        loadKW: q0,
                        t0: t0,
                        tc: tc,
                        sh: sh,
                        sc: sc,
                        etaIs: etaIs,
                        etaEm: etaEm,
                        annualHours: hours,
                        tariffRUBPerKWh: tariff,
                        tempReference: snapshot.tempReference,
                        atm: snapshot.atmosphericReference,
                        thermo: thermo
                    )
                    switch altRes {
                    case .success(let snap):
                        altSnaps.append(snap)
                    case .failure(let err):
                        collectedBlockers.append(contentsOf: err.warnings)
                    }
                }

                guard collectedBlockers.isEmpty else {
                    return RunOutcome(baseline: baseSnap, comparison: nil, blockers: collectedBlockers)
                }

                let comparison = PlantScenarioComparator().compare(baseline: baseSnap, alternatives: altSnaps)
                return RunOutcome(baseline: baseSnap, comparison: comparison, blockers: [])
            }.result

            self.isRunning = false
            switch outcome {
            case .success(let run):
                self.baselineSnapshot = run.baseline
                self.comparisonResult = run.comparison
                self.scenarioBlockers = run.blockers
            case .failure(let err):
                self.errorMessage = EngineeringFormatting.localizedError(err, isRU: isRU)
            }
        }
    }
}

/// Interactive refrigerant plant scenario comparison screen powered by `M01CycleCalculator`
/// and `PlantScenarioComparator`. Enforces strict `.blocked` zero-number guards.
public struct ScenarioComparisonView: View {
    public static let quickPresets: [ScenarioPreset] = [
        ScenarioPreset(
            id: "mt-retail",
            titleRU: "СТ Магазин (−10/40 °C)",
            titleEN: "MT Retail (−10/40 °C)",
            baselineRefrigerant: .R404A,
            alt1Refrigerant: .R448A,
            alt1CapexDeltaText: "0",
            alt2Refrigerant: .R290,
            alt2CapexDeltaText: "150000",
            coolingLoadKWText: "15.0",
            evapTempText: "-10.0",
            condTempText: "40.0",
            superheatText: "10.0",
            subcoolingText: "2.0",
            annualHoursText: "6000.0",
            tariffRUBPerKWhText: "7.50",
            tempReference: .dewPoint
        ),
        ScenarioPreset(
            id: "lt-freezer",
            titleRU: "НТ Морозилка (−35/40 °C)",
            titleEN: "LT Freezer (−35/40 °C)",
            baselineRefrigerant: .R404A,
            alt1Refrigerant: .R449A,
            alt1CapexDeltaText: "0",
            alt2Refrigerant: .R717,
            alt2CapexDeltaText: "350000",
            coolingLoadKWText: "25.0",
            evapTempText: "-35.0",
            condTempText: "40.0",
            superheatText: "10.0",
            subcoolingText: "2.0",
            annualHoursText: "6500.0",
            tariffRUBPerKWhText: "7.50",
            tempReference: .dewPoint
        ),
        ScenarioPreset(
            id: "ac-chiller",
            titleRU: "Кондиционирование (+5/45 °C)",
            titleEN: "AC / Chiller (+5/45 °C)",
            baselineRefrigerant: .R410A,
            alt1Refrigerant: .R32,
            alt1CapexDeltaText: "0",
            alt2Refrigerant: .R134a,
            alt2CapexDeltaText: "80000",
            coolingLoadKWText: "30.0",
            evapTempText: "5.0",
            condTempText: "45.0",
            superheatText: "10.0",
            subcoolingText: "2.0",
            annualHoursText: "2500.0",
            tariffRUBPerKWhText: "7.50",
            tempReference: .dewPoint
        ),
    ]

    public static func formatQuickSummaryText(
        result: CalculationResult<PlantScenarioComparisonOutput>,
        baselineSnapshot: PlantScenarioSnapshot?,
        language: ReportLanguage,
        isRU: Bool
    ) -> String? {
        guard result.status != .blocked, let output = result.output else {
            return nil
        }
        let header = isRU
            ? "Refrigeration Toolbox — Сравнение сценариев"
            : "Refrigeration Toolbox — Scenario Comparison"
        var lines: [String] = [
            header,
            "\(isRU ? "База" : "Baseline"): \(output.baselineName)",
            "• \(isRU ? "Базовый COP" : "COP (base)"): \(EngineeringFormatting.cop(output.baselineCOP, language: language))"
        ]
        if let base = baselineSnapshot {
            lines.append("• \(isRU ? "Базовая эл. мощность" : "P_el (base)"): \(EngineeringFormatting.electricalPower(base.electricalPower, language: language))")
        }
        if !output.rankedAlternatives.isEmpty {
            lines.append("")
            lines.append(isRU ? "Ранжированные альтернативы:" : "Ranked Alternatives:")
            for delta in output.rankedAlternatives {
                let dCOP = signedFormatted(delta.copDelta.rawRatio, decimals: 3, lang: language)
                let dCOPPct = signedFormatted(delta.copChangePercent.rawRatio, decimals: 1, lang: language)
                lines.append("#\(delta.rank) \(delta.scenarioName) [\(delta.refrigerant.ashraeSafetyClass.rawValue)]")
                lines.append("• \(isRU ? "Изм. COP" : "ΔCOP"): \(dCOP) (\(dCOPPct) %)")
                if let pSavings = delta.electricalPowerSavings {
                    lines.append("• \(isRU ? "Изм. эл. мощности" : "ΔP_el"): \(EngineeringFormatting.electricalPower(pSavings, language: language))")
                } else {
                    lines.append("• \(isRU ? "Изм. эл. мощности" : "ΔP_el"): \(signedFormatted(delta.electricalPowerSavingsRatio.rawRatio * 100.0, decimals: 1, lang: language)) %")
                }
                if let eSavings = delta.annualEnergySavings {
                    lines.append("• \(isRU ? "Экономия э/э / год" : "Annual Energy Savings"): \(EngineeringFormatting.formatNumber(eSavings.value(in: .kilowattHour), decimals: 0, language: language)) \(isRU ? "кВт·ч" : "kWh")")
                }
                if let costSavings = delta.annualCostSavings {
                    lines.append("• \(isRU ? "Экономия / год" : "Annual Cost Savings"): \(signedFormatted(costSavings.amount, decimals: 0, lang: language)) \(costSavings.currency.rawValue)")
                }
                if let payback = delta.simplePaybackDuration {
                    let years = payback.value(in: .second) / (365.25 * 24.0 * 3600.0)
                    lines.append("• \(isRU ? "Окупаемость" : "Simple Payback"): \(EngineeringFormatting.formatNumber(years, decimals: 2, language: language)) \(isRU ? "лет" : "yr")")
                } else if let capexDelta = delta.capexDelta, capexDelta.amount > 0.0 {
                    lines.append("• \(isRU ? "Окупаемость" : "Simple Payback"): \(isRU ? "Не окупается" : "Non-recoverable")")
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func signedFormatted(_ value: Double, decimals: Int, lang: ReportLanguage) -> String {
        let sign = value > 0 ? "+" : ""
        return sign + EngineeringFormatting.formatNumber(value, decimals: decimals, language: lang)
    }

    @Environment(AppEnvironment.self) private var env
    @State private var vm = ScenarioComparisonViewModel()
    @State private var showTraceSheet: Bool = false

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language

        Form {
            Section(isRU ? "Типовые стартовые сценарии" : "Starter Scenarios") {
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

            Section(isRU ? "Базовый сценарий" : "Baseline Scenario") {
                Picker(isRU ? "Базовый хладагент" : "Baseline Refrigerant", selection: $vm.baselineRefrigerant) {
                    ForEach(Refrigerant.allCases, id: \.self) { ref in
                        Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                    }
                }
            }

            Section(isRU ? "Альтернативы (1–2 сценария)" : "Alternatives (1–2 Scenarios)") {
                Toggle(isRU ? "Альтернатива 1" : "Alternative 1", isOn: $vm.alt1Enabled)
                if vm.alt1Enabled {
                    Picker(isRU ? "Хладагент 1" : "Refrigerant 1", selection: $vm.alt1Refrigerant) {
                        ForEach(Refrigerant.allCases, id: \.self) { ref in
                            Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                        }
                    }
                    NumericQuantityField(label: isRU ? "ΔCAPEX (1)" : "ΔCAPEX (1)", unit: isRU ? "₽" : "RUB", text: $vm.alt1CapexDeltaText, isRU: isRU)
                }

                Toggle(isRU ? "Альтернатива 2" : "Alternative 2", isOn: $vm.alt2Enabled)
                if vm.alt2Enabled {
                    Picker(isRU ? "Хладагент 2" : "Refrigerant 2", selection: $vm.alt2Refrigerant) {
                        ForEach(Refrigerant.allCases, id: \.self) { ref in
                            Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
                        }
                    }
                    NumericQuantityField(label: isRU ? "ΔCAPEX (2)" : "ΔCAPEX (2)", unit: isRU ? "₽" : "RUB", text: $vm.alt2CapexDeltaText, isRU: isRU)
                }
            }

            Section(isRU ? "Режим и экономические параметры" : "Operating Point & Economics") {
                TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.baselineRefrigerant, isRU: isRU)
                NumericQuantityField(
                    label: isRU ? "Холодопроизводительность (Q₀)" : "Cooling Capacity (Q₀)",
                    unit: isRU ? "кВт" : "kW",
                    text: $vm.coolingLoadKWText,
                    subtitle: isRU ? "Требуемая нагрузка установки" : "Target plant cooling load",
                    help: EngineeringHelpCatalog.coolingCapacity,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Кипение (t₀)" : "Evaporating (t₀)",
                    unit: "°C",
                    text: $vm.evapTempText,
                    subtitle: isRU ? "Температура кипения в испарителе" : "Evaporator saturation temperature",
                    help: EngineeringHelpCatalog.evaporatingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Конденсация (tc)" : "Condensing (tc)",
                    unit: "°C",
                    text: $vm.condTempText,
                    subtitle: isRU ? "Температура конденсации" : "Condenser saturation temperature",
                    help: EngineeringHelpCatalog.condensingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Перегрев (SH)" : "Superheat (SH)",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.superheatText,
                    subtitle: isRU ? "От насыщенного пара (dew)" : "Referenced to dew point",
                    help: EngineeringHelpCatalog.superheat,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Переохлаждение (SC)" : "Subcooling (SC)",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.subcoolingText,
                    subtitle: isRU ? "От насыщенной жидкости (bubble)" : "Referenced to bubble point",
                    help: EngineeringHelpCatalog.subcooling,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Изоэнтропный КПД (ηᵢ)" : "Isentropic Efficiency (ηᵢ)",
                    unit: "%",
                    text: $vm.isentropicEffText,
                    subtitle: isRU ? "Эффективность сжатия" : "Compression efficiency",
                    help: EngineeringHelpCatalog.isentropicEfficiency,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Электромех. КПД (ηₑₘ)" : "Electromech. Efficiency (ηₑₘ)",
                    unit: "%",
                    text: $vm.electromechanicalEffText,
                    subtitle: isRU ? "Потери двигателя и механики" : "Motor and mechanical losses",
                    help: EngineeringHelpCatalog.electromechanicalEfficiency,
                    isRU: isRU
                )
                NumericQuantityField(label: isRU ? "Часы работы / год" : "Operating Hours / yr", unit: isRU ? "ч" : "h", text: $vm.annualHoursText, isRU: isRU)
                NumericQuantityField(label: isRU ? "Тариф э/э" : "Electricity Tariff", unit: isRU ? "₽/кВт·ч" : "RUB/kWh", text: $vm.tariffRUBPerKWhText, isRU: isRU)

                Button {
                    AppHaptics.impactLight()
                    vm.runComparison(env: env)
                } label: {
                    HStack {
                        Spacer()
                        if vm.isRunning { ProgressView().padding(.trailing, 6) }
                        Text(isRU ? "Сравнить сценарии" : "Compare Scenarios")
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

            if !vm.scenarioBlockers.isEmpty {
                Section(isRU ? "Блокировки расчёта" : "Calculation Blockers") {
                    ForEach(vm.scenarioBlockers.indices, id: \.self) { idx in
                        let b = vm.scenarioBlockers[idx]
                        Text("[\(b.code)] \(b.message)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusBlocked)
                    }
                }
            }

            if let res = vm.comparisonResult {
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

                    if res.status != .blocked, res.output != nil {
                        if let jsonData = try? CanonicalJSON.encode(res, pretty: true),
                           let jsonURL = writeTempFile(data: jsonData, filename: "ScenarioComparison.json") {
                            ShareLink(item: jsonURL) {
                                Label(
                                    isRU ? "Поделиться сравнением (JSON)" : "Share Comparison (JSON)",
                                    systemImage: "square.and.arrow.up"
                                )
                                .font(.subheadline.weight(.semibold))
                            }
                        }
                        if let htmlURL = writeTempFile(
                            data: ScenarioComparisonHTMLExporter.export(res, language: lang),
                            filename: "ScenarioComparison.html"
                        ) {
                            ShareLink(item: htmlURL) {
                                Label(
                                    isRU ? "Поделиться сравнением (HTML)" : "Share Comparison (HTML)",
                                    systemImage: "doc.richtext"
                                )
                                .font(.subheadline)
                            }
                        }
                        if let csvURL = writeTempFile(
                            data: ScenarioComparisonCSVExporter.export(res, dialect: isRU ? .excelRU : .rfc4180),
                            filename: isRU ? "ScenarioComparison_ru.csv" : "ScenarioComparison.csv"
                        ) {
                            ShareLink(item: csvURL) {
                                Label(
                                    isRU ? "Поделиться сравнением (CSV Excel-RU)" : "Share Comparison (CSV)",
                                    systemImage: "tablecells"
                                )
                                .font(.subheadline)
                            }
                        }
                    } else if res.status == .blocked {
                        Label(
                            isRU ? "Экспорт заблокирован (статус BLOCKED)" : "Export disabled (BLOCKED status)",
                            systemImage: "square.and.arrow.up"
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }

                // ZERO-NUMBER GUARD: never display numbers when blocked or output == nil
                if res.status != .blocked, let output = res.output {
                    Section(isRU ? "База: \(output.baselineName)" : "Baseline: \(output.baselineName)") {
                        metricRow(
                            label: isRU ? "Базовый COP" : "COP (base)",
                            value: EngineeringFormatting.cop(output.baselineCOP, language: lang)
                        )
                        if let base = vm.baselineSnapshot {
                            metricRow(
                                label: isRU ? "Базовая эл. мощность" : "P_el (base)",
                                value: EngineeringFormatting.electricalPower(base.electricalPower, language: lang)
                            )
                        }
                    }

                    Section(isRU ? "Ранжированные альтернативы" : "Ranked Alternatives") {
                        ForEach(output.rankedAlternatives, id: \.scenarioId) { delta in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("#\(delta.rank) \(delta.scenarioName)")
                                        .font(.headline)
                                    Spacer()
                                    Text(delta.refrigerant.ashraeSafetyClass.rawValue)
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.16))
                                        .clipShape(Capsule())
                                }

                                metricRow(
                                    label: isRU ? "Изм. COP" : "ΔCOP",
                                    value: "\(signedNumber(delta.copDelta.rawRatio, decimals: 3, lang: lang)) (\(signedNumber(delta.copChangePercent.rawRatio, decimals: 1, lang: lang)) %)"
                                )

                                if let pSavings = delta.electricalPowerSavings {
                                    metricRow(
                                        label: isRU ? "Изм. эл. мощности" : "ΔP_el",
                                        value: EngineeringFormatting.electricalPower(pSavings, language: lang)
                                    )
                                } else {
                                    metricRow(
                                        label: isRU ? "Изм. эл. мощности" : "ΔP_el",
                                        value: "\(signedNumber(delta.electricalPowerSavingsRatio.rawRatio * 100.0, decimals: 1, lang: lang)) %"
                                    )
                                }

                                if let eSavings = delta.annualEnergySavings {
                                    metricRow(
                                        label: isRU ? "Экономия э/э / год" : "Annual Energy Savings",
                                        value: "\(EngineeringFormatting.formatNumber(eSavings.value(in: .kilowattHour), decimals: 0, language: lang)) \(isRU ? "кВт·ч" : "kWh")"
                                    )
                                }

                                if let costSavings = delta.annualCostSavings {
                                    metricRow(
                                        label: isRU ? "Экономия / год" : "Annual Cost Savings",
                                        value: "\(signedNumber(costSavings.amount, decimals: 0, lang: lang)) \(costSavings.currency.rawValue)"
                                    )
                                }

                                if let payback = delta.simplePaybackDuration {
                                    let years = payback.value(in: .second) / (365.25 * 24.0 * 3600.0)
                                    metricRow(
                                        label: isRU ? "Окупаемость" : "Simple Payback",
                                        value: "\(EngineeringFormatting.formatNumber(years, decimals: 2, language: lang)) \(isRU ? "лет" : "yr")"
                                    )
                                } else if let capexDelta = delta.capexDelta, capexDelta.amount > 0.0 {
                                    metricRow(
                                        label: isRU ? "Окупаемость" : "Simple Payback",
                                        value: isRU ? "Не окупается" : "Non-recoverable"
                                    )
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Сравнение сценариев" : "Scenario Comparison")
        .toolbar {
            if let res = vm.comparisonResult,
               let summary = Self.formatQuickSummaryText(
                   result: res,
                   baselineSnapshot: vm.baselineSnapshot,
                   language: lang,
                   isRU: isRU
               ) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: summary) {
                        Label(isRU ? "Поделиться" : "Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(isPresented: $showTraceSheet) {
            if let trace = vm.comparisonResult?.trace {
                CalculationTraceSheet(trace: trace, isRU: isRU)
            }
        }
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    private func signedNumber(_ value: Double, decimals: Int, lang: ReportLanguage) -> String {
        Self.signedFormatted(value, decimals: decimals, lang: lang)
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
