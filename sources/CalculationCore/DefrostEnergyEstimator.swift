import CoreUnits
import Foundation

// MARK: - Cold-Room Defrost Energy & Heat Load Estimator (Zero Bare Double)

public enum DefrostMethodKind: String, Sendable, Hashable, Codable, CaseIterable {
    case electric
    case hotGas
    case offCycle
}

public struct DefrostEnergyInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let method: DefrostMethodKind
    /// Defrost power input (electric heater power, hot-gas equivalent heat input, or fan/ambient input).
    public let defrostPower: ElectricalPower
    /// Number of defrost cycles per 24-hour day (must be > 0).
    public let cyclesPerDay: Int
    /// Duration of a single defrost cycle.
    public let cycleDuration: TimeDuration
    /// Explicit fraction of defrost heat leaving via condensate drain in `[0, 1)` (no hidden defaults).
    public let drainLossFraction: DimensionlessRatio

    public init(
        mode: CalculationMode = .detailed,
        method: DefrostMethodKind,
        defrostPower: ElectricalPower,
        cyclesPerDay: Int,
        cycleDuration: TimeDuration,
        drainLossFraction: DimensionlessRatio
    ) {
        self.mode = mode
        self.method = method
        self.defrostPower = defrostPower
        self.cyclesPerDay = cyclesPerDay
        self.cycleDuration = cycleDuration
        self.drainLossFraction = drainLossFraction
    }
}

public struct DefrostEnergyOutput: Sendable, Hashable, Codable {
    public let method: DefrostMethodKind
    public let totalDailyDuration: TimeDuration
    public let dailyElectricalEnergy: ElectricalEnergy
    public let dailyHeatAddedToRoom: ThermalEnergy
    public let equivalentAverageCoolingLoad: ThermalPower
}

// MARK: - Estimator

/// Deterministic daily defrost energy and cold-room thermal load estimator:
/// - `t_total = cyclesPerDay * cycleDuration`
/// - `E_defrost = P_defrost * t_total`
/// - `Q_room = P_defrost * t_total * (1 - drainLossFraction)`
/// - `Q_avg = Q_room / 24 h`
public struct DefrostEnergyEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-defrost-load-method",
        documentCode: "ASHRAE Handbook — Refrigeration, Ch. 16",
        version: "Defrost heat load",
        sectionOrPage: "Equipment-related heat gain from periodic defrost"
    )

    public init() {}

    public func estimate(input: DefrostEnergyInput) -> CalculationResult<DefrostEnergyOutput> {
        var trace = TraceBuilder(moduleId: .m02, mode: input.mode)
        trace.addInput("method", label: "Defrost Method", value: input.method.rawValue)
        trace.addInput("defrostPower", label: "Defrost Power", value: String(format: "%.3f kW", input.defrostPower.value(in: .kilowatt)))
        trace.addInput("cyclesPerDay", label: "Cycles Per Day", value: "\(input.cyclesPerDay)")
        trace.addInput("cycleDuration", label: "Cycle Duration", value: String(format: "%.1f min", input.cycleDuration.value(in: .minute)))
        trace.addInput("drainLossFraction", label: "Drain Loss Fraction", value: String(format: "%.3f", input.drainLossFraction.rawRatio))
        trace.addSource(Self.sourceCitation)

        let pKW = input.defrostPower.value(in: .kilowatt)
        guard pKW.isFinite, pKW > 0.0 else {
            trace.addBlocker(
                code: "DEFROST_NON_POSITIVE_POWER",
                message: "defrostPower must be finite and strictly positive (> 0 kW)."
            )
            return trace.build(output: nil)
        }

        guard input.cyclesPerDay > 0 else {
            trace.addBlocker(
                code: "DEFROST_NON_POSITIVE_CYCLES",
                message: "cyclesPerDay must be strictly positive (> 0)."
            )
            return trace.build(output: nil)
        }

        let cycleMin = input.cycleDuration.value(in: .minute)
        guard cycleMin.isFinite, cycleMin > 0.0 else {
            trace.addBlocker(
                code: "DEFROST_NON_POSITIVE_DURATION",
                message: "cycleDuration must be finite and strictly positive (> 0 min)."
            )
            return trace.build(output: nil)
        }

        let drainFrac = input.drainLossFraction.rawRatio
        guard drainFrac.isFinite, drainFrac >= 0.0, drainFrac < 1.0 else {
            trace.addBlocker(
                code: "DEFROST_INVALID_DRAIN_LOSS",
                message: String(format: "drainLossFraction %.4f must be in [0, 1).", drainFrac)
            )
            return trace.build(output: nil)
        }

        let totalHours = (Double(input.cyclesPerDay) * cycleMin) / 60.0
        guard totalHours.isFinite, totalHours < 24.0 else {
            trace.addBlocker(
                code: "DEFROST_DURATION_EXCEEDS_DAY",
                message: String(format: "Total daily defrost duration %.2f h must be strictly less than 24.0 h.", totalHours)
            )
            return trace.build(output: nil)
        }

        let dailyElecKWh = pKW * totalHours
        let dailyHeatKJ = dailyElecKWh * 3600.0 * (1.0 - drainFrac)
        let avgLoadKW = (dailyElecKWh * (1.0 - drainFrac)) / 24.0

        do {
            let output = DefrostEnergyOutput(
                method: input.method,
                totalDailyDuration: try TimeDuration(value: totalHours, unit: .hour),
                dailyElectricalEnergy: try ElectricalEnergy(value: dailyElecKWh, unit: .kilowattHour),
                dailyHeatAddedToRoom: try ThermalEnergy(value: dailyHeatKJ, unit: .kilojoule),
                equivalentAverageCoolingLoad: try ThermalPower.kW(avgLoadKW)
            )

            trace.addStep(
                id: "defrost-energy-balance",
                description: "Compute daily defrost energy, room heat addition, and 24-hour equivalent average load",
                equation: "E = P*t_total; Q_room = P*t_total*(1 - f_drain); Q_avg = Q_room / 24h",
                result: String(format: "t=%.2f h, E=%.3f kWh/d, Q_room=%.1f kJ/d, Q_avg=%.3f kW", totalHours, dailyElecKWh, dailyHeatKJ, avgLoadKW),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "DEFROST_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
