import CoreUnits
import Foundation

// MARK: - Typed Power Penalty Sensitivity (Zero Bare Double)

/// Explicit compressor electrical power sensitivity to condensing temperature rise (`% / ΔK`).
public struct PowerPenaltySensitivity: Sendable, Hashable, Codable {
    public let percentPerKelvinDelta: Double

    public init(percentPerKelvinDelta: Double) throws {
        guard percentPerKelvinDelta.isFinite, percentPerKelvinDelta > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "PowerPenaltySensitivity", value: percentPerKelvinDelta)
        }
        self.percentPerKelvinDelta = percentPerKelvinDelta
    }
}

// MARK: - Condenser Fouling Impact Input & Output

public struct CondenserFoulingImpactInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let cleanOverallU: HeatTransferCoeff
    public let foulingResistance: ThermalResistance
    public let cleanLMTD: TemperatureDelta
    /// Explicit compressor power sensitivity (`% / ΔK`, zero hidden defaults).
    public let powerPenaltySensitivity: PowerPenaltySensitivity
    public let cleanCompressorPower: ElectricalPower

    public init(
        mode: CalculationMode = .detailed,
        cleanOverallU: HeatTransferCoeff,
        foulingResistance: ThermalResistance,
        cleanLMTD: TemperatureDelta,
        powerPenaltySensitivity: PowerPenaltySensitivity,
        cleanCompressorPower: ElectricalPower
    ) {
        self.mode = mode
        self.cleanOverallU = cleanOverallU
        self.foulingResistance = foulingResistance
        self.cleanLMTD = cleanLMTD
        self.powerPenaltySensitivity = powerPenaltySensitivity
        self.cleanCompressorPower = cleanCompressorPower
    }
}

public struct CondenserFoulingImpactOutput: Sendable, Hashable, Codable {
    public let cleanOverallU: HeatTransferCoeff
    public let fouledOverallU: HeatTransferCoeff
    public let cleanLMTD: TemperatureDelta
    public let fouledLMTD: TemperatureDelta
    public let condensingTempRise: TemperatureDelta
    public let capacityFactor: DimensionlessRatio
    public let powerPenaltyPercent: Percentage
    public let fouledCompressorPower: ElectricalPower
    public let additionalCompressorPower: ElectricalPower
}

// MARK: - Estimator

/// Deterministic clean-vs-fouled condenser thermal & power penalty estimator (TEMA / AHRI 450):
/// - `U_dirty = 1 / (1 / U_clean + R_foul)`
/// - `LMTD_dirty = LMTD_clean * (U_clean / U_dirty)`
/// - `dT_cond = LMTD_dirty - LMTD_clean`
/// - `penalty% = dT_cond * sensitivity(%/ΔK)`
public struct CondenserFoulingImpactEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "tema-ahri-450-fouling-impact",
        documentCode: "TEMA Standards / AHRI 450",
        version: "Steady-state fouling resistance",
        sectionOrPage: "U_dirty = 1/(1/U_clean + R_foul); LMTD_dirty = LMTD_clean * (U_clean/U_dirty)"
    )

    public init() {}

    public func estimate(input: CondenserFoulingImpactInput) -> CalculationResult<CondenserFoulingImpactOutput> {
        var trace = TraceBuilder(moduleId: .m04, mode: input.mode)
        trace.addInput("cleanOverallU", label: "Clean U", value: String(format: "%.2f W/(m²·K)", input.cleanOverallU.value(in: .wPerM2K)))
        trace.addInput("foulingResistance", label: "Fouling Resistance (R_f)", value: String(format: "%.6f m²·K/W", input.foulingResistance.value(in: .squareMeterKelvinPerWatt)))
        trace.addInput("cleanLMTD", label: "Clean LMTD", value: String(format: "%.2f ΔK", input.cleanLMTD.value(in: .kelvinDelta)))
        trace.addInput("sensitivity", label: "Power Sensitivity", value: String(format: "%.2f %%/ΔK", input.powerPenaltySensitivity.percentPerKelvinDelta))
        trace.addInput("cleanPower", label: "Clean Compressor Power", value: String(format: "%.3f kW", input.cleanCompressorPower.value(in: .kilowatt)))
        trace.addSource(Self.sourceCitation)

        let uClean = input.cleanOverallU.value(in: .wPerM2K)
        guard uClean.isFinite, uClean > 0.0 else {
            trace.addBlocker(code: "FOUL_NON_POSITIVE_U", message: "cleanOverallU must be finite and > 0 W/(m²·K).")
            return trace.build(output: nil)
        }

        let rFoul = input.foulingResistance.value(in: .squareMeterKelvinPerWatt)
        guard rFoul.isFinite, rFoul >= 0.0 else {
            trace.addBlocker(code: "FOUL_NEGATIVE_RESISTANCE", message: "foulingResistance must be finite and >= 0 m²·K/W.")
            return trace.build(output: nil)
        }

        let lmtdClean = input.cleanLMTD.value(in: .kelvinDelta)
        guard lmtdClean.isFinite, lmtdClean > 0.0 else {
            trace.addBlocker(code: "FOUL_NON_POSITIVE_LMTD", message: "cleanLMTD must be finite and > 0 ΔK.")
            return trace.build(output: nil)
        }

        let pCleanKW = input.cleanCompressorPower.value(in: .kilowatt)
        guard pCleanKW.isFinite, pCleanKW > 0.0 else {
            trace.addBlocker(code: "FOUL_NON_POSITIVE_POWER", message: "cleanCompressorPower must be finite and > 0 kW.")
            return trace.build(output: nil)
        }

        let sens = input.powerPenaltySensitivity.percentPerKelvinDelta
        let uDirty = 1.0 / ((1.0 / uClean) + rFoul)
        let capFactor = uDirty / uClean
        let lmtdDirty = lmtdClean * (uClean / uDirty)
        let dTCond = lmtdDirty - lmtdClean
        let penaltyPct = dTCond * sens
        let addPowerKW = pCleanKW * (penaltyPct / 100.0)
        let pDirtyKW = pCleanKW + addPowerKW

        if dTCond >= 5.0 {
            trace.addWarning(
                code: "FOUL_HIGH_CONDENSING_RISE",
                message: String(format: "Condenser fouling raises condensing temperature by %.2f ΔK (>= 5.0 ΔK); cleaning recommended.", dTCond)
            )
        }

        do {
            let output = CondenserFoulingImpactOutput(
                cleanOverallU: input.cleanOverallU,
                fouledOverallU: try HeatTransferCoeff.wPerM2K(uDirty),
                cleanLMTD: input.cleanLMTD,
                fouledLMTD: try TemperatureDelta.kelvinDelta(lmtdDirty),
                condensingTempRise: try TemperatureDelta.kelvinDelta(dTCond),
                capacityFactor: try DimensionlessRatio(rawRatio: capFactor),
                powerPenaltyPercent: try Percentage(percent: penaltyPct),
                fouledCompressorPower: try ElectricalPower.kW(pDirtyKW),
                additionalCompressorPower: try ElectricalPower.kW(addPowerKW)
            )

            trace.addStep(
                id: "condenser-fouling-impact",
                description: "Compute fouled condenser U, required LMTD rise, and compressor electrical power penalty",
                equation: "U_dirty = 1/(1/U_clean + R_f); LMTD_dirty = LMTD_clean*(U_clean/U_dirty); penalty% = dT*sens",
                result: String(format: "U_dirty=%.2f W/m²K, dT=%.2f ΔK, penalty=%.2f%% (+%.3f kW)", uDirty, dTCond, penaltyPct, addPowerKW),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "FOUL_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
