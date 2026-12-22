import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Scenario Snapshot & Comparison Output (Zero Bare Double)

public struct PlantScenarioSnapshot: Sendable, Hashable, Codable {
    public let id: String
    public let name: String
    public let refrigerant: Refrigerant
    public let coolingCapacity: ThermalPower
    public let electricalPower: ElectricalPower
    public let cop: COP
    public let annualEnergy: ElectricalEnergy?
    public let annualOperatingCost: CurrencyAmount?
    public let capex: CurrencyAmount?
    public let en378SafetyStatus: CalculationStatus?
    public let sources: [SourceCitation]

    public init(
        id: String,
        name: String,
        refrigerant: Refrigerant,
        coolingCapacity: ThermalPower,
        electricalPower: ElectricalPower,
        cop: COP,
        annualEnergy: ElectricalEnergy? = nil,
        annualOperatingCost: CurrencyAmount? = nil,
        capex: CurrencyAmount? = nil,
        en378SafetyStatus: CalculationStatus? = nil,
        sources: [SourceCitation] = []
    ) {
        self.id = id
        self.name = name
        self.refrigerant = refrigerant
        self.coolingCapacity = coolingCapacity
        self.electricalPower = electricalPower
        self.cop = cop
        self.annualEnergy = annualEnergy
        self.annualOperatingCost = annualOperatingCost
        self.capex = capex
        self.en378SafetyStatus = en378SafetyStatus
        self.sources = sources
    }
}

public struct PlantScenarioDelta: Sendable, Hashable, Codable {
    public let scenarioId: String
    public let scenarioName: String
    public let refrigerant: Refrigerant
    /// `alternative.cop - baseline.cop` (positive = alternative more efficient).
    public let copDelta: DimensionlessRatio
    /// Relative COP change fraction `(alt - base) / base`.
    public let copChangePercent: DimensionlessRatio
    /// Signed electrical power savings `baseline.P_el - alternative.P_el` (kW; positive = savings).
    public let electricalPowerSavingsRatio: DimensionlessRatio
    public let electricalPowerSavings: ElectricalPower?
    public let annualEnergySavings: ElectricalEnergy?
    /// Positive = alternative costs less per year than baseline.
    public let annualCostSavings: CurrencyAmount?
    /// Positive = alternative requires more upfront CAPEX than baseline.
    public let capexDelta: CurrencyAmount?
    /// Computed strictly when `capexDelta > 0 && annualCostSavings > 0` with identical `CurrencyCode`.
    public let simplePaybackDuration: TimeDuration?
    public let en378SafetyStatus: CalculationStatus?
    public let rank: Int

    public init(
        scenarioId: String,
        scenarioName: String,
        refrigerant: Refrigerant,
        copDelta: DimensionlessRatio,
        copChangePercent: DimensionlessRatio,
        electricalPowerSavingsRatio: DimensionlessRatio,
        electricalPowerSavings: ElectricalPower?,
        annualEnergySavings: ElectricalEnergy?,
        annualCostSavings: CurrencyAmount?,
        capexDelta: CurrencyAmount?,
        simplePaybackDuration: TimeDuration?,
        en378SafetyStatus: CalculationStatus?,
        rank: Int
    ) {
        self.scenarioId = scenarioId
        self.scenarioName = scenarioName
        self.refrigerant = refrigerant
        self.copDelta = copDelta
        self.copChangePercent = copChangePercent
        self.electricalPowerSavingsRatio = electricalPowerSavingsRatio
        self.electricalPowerSavings = electricalPowerSavings
        self.annualEnergySavings = annualEnergySavings
        self.annualCostSavings = annualCostSavings
        self.capexDelta = capexDelta
        self.simplePaybackDuration = simplePaybackDuration
        self.en378SafetyStatus = en378SafetyStatus
        self.rank = rank
    }
}

public struct PlantScenarioComparisonOutput: Sendable, Hashable, Codable {
    public let baselineId: String
    public let baselineName: String
    public let baselineRefrigerant: Refrigerant
    public let baselineCOP: COP
    public let rankedAlternatives: [PlantScenarioDelta]

    public init(
        baselineId: String,
        baselineName: String,
        baselineRefrigerant: Refrigerant,
        baselineCOP: COP,
        rankedAlternatives: [PlantScenarioDelta]
    ) {
        self.baselineId = baselineId
        self.baselineName = baselineName
        self.baselineRefrigerant = baselineRefrigerant
        self.baselineCOP = baselineCOP
        self.rankedAlternatives = rankedAlternatives
    }
}

// MARK: - Pure Deterministic Comparator

/// Compares a baseline refrigeration plant scenario against 1+ alternative scenarios
/// using strictly typed `CoreUnits` quantities and `CurrencyCode` validation.
public struct PlantScenarioComparator: Sendable {
    private static let secondsPerJulianYear: Double = 365.25 * 24.0 * 3600.0

    public init() {}

    public func compare(
        baseline: PlantScenarioSnapshot,
        alternatives: [PlantScenarioSnapshot]
    ) -> CalculationResult<PlantScenarioComparisonOutput> {
        var trace = TraceBuilder(moduleId: .m10, mode: .detailed)
        trace.addInput("baseline", label: "Baseline Scenario", value: "\(baseline.name) (\(baseline.refrigerant.rawValue))")
        for s in baseline.sources { trace.addSource(s) }

        guard !alternatives.isEmpty else {
            trace.addBlocker(code: "SCENARIO_NO_ALTERNATIVES", message: "At least one alternative scenario is required for comparison.", parameter: "alternatives")
            return trace.build(output: nil)
        }

        guard baseline.coolingCapacity.value(in: .watt) > 0.0,
              baseline.electricalPower.value(in: .watt) > 0.0,
              baseline.cop.rawValue > 0.0 else {
            trace.addBlocker(code: "SCENARIO_INVALID_BASELINE", message: "Baseline coolingCapacity, electricalPower, and COP must be strictly positive.", parameter: "baseline")
            return trace.build(output: nil)
        }

        var unranked: [PlantScenarioDelta] = []
        unranked.reserveCapacity(alternatives.count)

        for alt in alternatives {
            for s in alt.sources { trace.addSource(s) }

            guard alt.coolingCapacity.value(in: .watt) > 0.0,
                  alt.electricalPower.value(in: .watt) > 0.0,
                  alt.cop.rawValue > 0.0 else {
                trace.addBlocker(
                    code: "SCENARIO_INVALID_ALTERNATIVE",
                    message: "Alternative '\(alt.name)' coolingCapacity, electricalPower, and COP must be strictly positive.",
                    parameter: alt.id
                )
                return trace.build(output: nil)
            }

            // Currency consistency checks (operating cost & CAPEX)
            var annualCostSavings: CurrencyAmount? = nil
            if let baseCost = baseline.annualOperatingCost, let altCost = alt.annualOperatingCost {
                guard baseCost.currency == altCost.currency else {
                    trace.addBlocker(
                        code: "SCENARIO_CURRENCY_MISMATCH",
                        message: "Annual operating cost currency mismatch between baseline (\(baseCost.currency.rawValue)) and '\(alt.name)' (\(altCost.currency.rawValue)).",
                        parameter: "annualOperatingCost"
                    )
                    return trace.build(output: nil)
                }
                annualCostSavings = try? CurrencyAmount(amount: baseCost.amount - altCost.amount, currency: baseCost.currency)
            }

            var capexDelta: CurrencyAmount? = nil
            if let baseCapex = baseline.capex, let altCapex = alt.capex {
                guard baseCapex.currency == altCapex.currency else {
                    trace.addBlocker(
                        code: "SCENARIO_CURRENCY_MISMATCH",
                        message: "CAPEX currency mismatch between baseline (\(baseCapex.currency.rawValue)) and '\(alt.name)' (\(altCapex.currency.rawValue)).",
                        parameter: "capex"
                    )
                    return trace.build(output: nil)
                }
                capexDelta = try? CurrencyAmount(amount: altCapex.amount - baseCapex.amount, currency: baseCapex.currency)
            }

            // COP & electrical power deltas
            let copDiff = alt.cop.rawValue - baseline.cop.rawValue
            let copPct = (copDiff / baseline.cop.rawValue) * 100.0
            let pBaseW = baseline.electricalPower.value(in: .watt)
            let pAltW = alt.electricalPower.value(in: .watt)
            let pSavingsW = pBaseW - pAltW
            let pSavingsRatio = pSavingsW / pBaseW

            let pSavings: ElectricalPower? = pSavingsW >= 0.0
                ? (try? ElectricalPower(value: pSavingsW, unit: .watt))
                : nil

            var energySavings: ElectricalEnergy? = nil
            if let baseE = baseline.annualEnergy, let altE = alt.annualEnergy {
                let diffKWh = baseE.value(in: .kilowattHour) - altE.value(in: .kilowattHour)
                if diffKWh >= 0.0 {
                    energySavings = try? ElectricalEnergy(value: diffKWh, unit: .kilowattHour)
                }
            }

            // Simple payback strictly when capexDelta > 0 and annualCostSavings > 0 with identical currency
            var payback: TimeDuration? = nil
            if let dCapex = capexDelta, let savings = annualCostSavings {
                guard dCapex.currency == savings.currency else {
                    trace.addBlocker(
                        code: "SCENARIO_CURRENCY_MISMATCH",
                        message: "Cannot compute payback for '\(alt.name)': CAPEX currency (\(dCapex.currency.rawValue)) differs from annual operating cost currency (\(savings.currency.rawValue)).",
                        parameter: "capex"
                    )
                    return trace.build(output: nil)
                }
                if dCapex.amount > 0.0 {
                    if savings.amount > 0.0 {
                        let years = dCapex.amount / savings.amount
                        payback = try? TimeDuration.seconds(years * Self.secondsPerJulianYear)
                    } else {
                        trace.addWarning(
                            code: "SCENARIO_NON_RECOVERABLE_PAYBACK",
                            message: "Scenario '\(alt.name)' increases CAPEX with zero or negative annual cost savings; simple payback is non-recoverable.",
                            parameter: alt.id
                        )
                    }
                }
            }

            if alt.en378SafetyStatus == .blocked {
                trace.addWarning(
                    code: "SCENARIO_SAFETY_BLOCKED",
                    message: "Scenario '\(alt.name)' (\(alt.refrigerant.rawValue)) is blocked by EN 378 safety checks.",
                    parameter: alt.id
                )
            }

            guard let copDeltaObj = try? DimensionlessRatio(rawRatio: copDiff),
                  let copPctObj = try? DimensionlessRatio(rawRatio: copPct),
                  let pRatioObj = try? DimensionlessRatio(rawRatio: pSavingsRatio) else {
                trace.addBlocker(code: "SCENARIO_NUMERICAL_ERROR", message: "Non-finite comparison delta for '\(alt.name)'.")
                return trace.build(output: nil)
            }

            unranked.append(
                PlantScenarioDelta(
                    scenarioId: alt.id,
                    scenarioName: alt.name,
                    refrigerant: alt.refrigerant,
                    copDelta: copDeltaObj,
                    copChangePercent: copPctObj,
                    electricalPowerSavingsRatio: pRatioObj,
                    electricalPowerSavings: pSavings,
                    annualEnergySavings: energySavings,
                    annualCostSavings: annualCostSavings,
                    capexDelta: capexDelta,
                    simplePaybackDuration: payback,
                    en378SafetyStatus: alt.en378SafetyStatus,
                    rank: 0
                )
            )
        }

        // Deterministic ranking: highest COP improvement first, then id tie-break
        let sorted = unranked.sorted { lhs, rhs in
            if lhs.copDelta != rhs.copDelta {
                return lhs.copDelta > rhs.copDelta
            }
            return lhs.scenarioId < rhs.scenarioId
        }
        let ranked = sorted.enumerated().map { idx, d in
            PlantScenarioDelta(
                scenarioId: d.scenarioId,
                scenarioName: d.scenarioName,
                refrigerant: d.refrigerant,
                copDelta: d.copDelta,
                copChangePercent: d.copChangePercent,
                electricalPowerSavingsRatio: d.electricalPowerSavingsRatio,
                electricalPowerSavings: d.electricalPowerSavings,
                annualEnergySavings: d.annualEnergySavings,
                annualCostSavings: d.annualCostSavings,
                capexDelta: d.capexDelta,
                simplePaybackDuration: d.simplePaybackDuration,
                en378SafetyStatus: d.en378SafetyStatus,
                rank: idx + 1
            )
        }

        trace.addStep(
            id: "SCENARIO-COMPARE",
            description: "Ranked \(ranked.count) alternative scenarios against baseline '\(baseline.name)'",
            equation: "ΔCOP = COP_alt - COP_base; Payback = ΔCAPEX / AnnualSavings",
            result: ranked.map { "#\($0.rank) \($0.scenarioName) (ΔCOP=\(String(format: "%+.3f", $0.copDelta.rawRatio)))" }.joined(separator: "; "),
            sourceRef: "PlantScenarioComparator"
        )

        let output = PlantScenarioComparisonOutput(
            baselineId: baseline.id,
            baselineName: baseline.name,
            baselineRefrigerant: baseline.refrigerant,
            baselineCOP: baseline.cop,
            rankedAlternatives: ranked
        )
        return trace.build(output: output)
    }
}
