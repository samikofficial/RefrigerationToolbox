import CoreUnits
import Foundation

// MARK: - Cooling Tower Evaporation, Blowdown & Make-Up Estimator (Zero Bare Double)

public struct CoolingWaterBlowdownInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let heatRejection: ThermalPower
    /// Explicit latent heat of vaporization `h_fg` (`kJ/kg`, zero hidden defaults).
    public let latentHeatOfVaporization: Enthalpy
    /// Explicit cycles of concentration `COC` (must be strictly `> 1.0`, zero hidden defaults).
    public let cyclesOfConcentration: DimensionlessRatio
    /// Explicit drift loss mass flow rate (`>= 0 kg/s`, zero hidden defaults).
    public let driftLossRate: MassFlow

    public init(
        mode: CalculationMode = .detailed,
        heatRejection: ThermalPower,
        latentHeatOfVaporization: Enthalpy,
        cyclesOfConcentration: DimensionlessRatio,
        driftLossRate: MassFlow
    ) {
        self.mode = mode
        self.heatRejection = heatRejection
        self.latentHeatOfVaporization = latentHeatOfVaporization
        self.cyclesOfConcentration = cyclesOfConcentration
        self.driftLossRate = driftLossRate
    }
}

public struct CoolingWaterBlowdownOutput: Sendable, Hashable, Codable {
    public let evaporationRate: MassFlow
    public let blowdownRate: MassFlow
    public let driftLossRate: MassFlow
    public let makeupWaterRate: MassFlow
}

// MARK: - Estimator

/// Deterministic cooling-tower water mass balance estimator (ASHRAE HVAC Systems & Equipment Ch. 40):
/// - `m_evap = Q / h_fg`
/// - `m_bd = m_evap / (COC - 1)`
/// - `m_mu = m_evap + m_bd + m_drift`
public struct CoolingWaterBlowdownEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-cooling-tower-water-balance",
        documentCode: "ASHRAE Handbook — HVAC Systems & Equipment, Ch. 40",
        version: "Mass balance",
        sectionOrPage: "Evaporation, blowdown, drift, and make-up water rates"
    )

    public init() {}

    public func estimate(input: CoolingWaterBlowdownInput) -> CalculationResult<CoolingWaterBlowdownOutput> {
        var trace = TraceBuilder(moduleId: .m04, mode: input.mode)
        trace.addInput("heatRejection", label: "Heat Rejection (Q)", value: String(format: "%.2f kW", input.heatRejection.value(in: .kilowatt)))
        trace.addInput("h_fg", label: "Latent Heat (h_fg)", value: String(format: "%.1f kJ/kg", input.latentHeatOfVaporization.value(in: .kilojoulePerKg)))
        trace.addInput("COC", label: "Cycles of Concentration", value: String(format: "%.2f", input.cyclesOfConcentration.rawRatio))
        trace.addInput("driftLoss", label: "Drift Loss Rate", value: String(format: "%.5f kg/s", input.driftLossRate.value(in: .kgPerSecond)))
        trace.addSource(Self.sourceCitation)

        let qKW = input.heatRejection.value(in: .kilowatt)
        guard qKW.isFinite, qKW > 0.0 else {
            trace.addBlocker(code: "CW_NON_POSITIVE_HEAT", message: "heatRejection must be finite and > 0 kW.")
            return trace.build(output: nil)
        }

        let hfgKJkg = input.latentHeatOfVaporization.value(in: .kilojoulePerKg)
        guard hfgKJkg.isFinite, hfgKJkg > 0.0 else {
            trace.addBlocker(code: "CW_NON_POSITIVE_HFG", message: "latentHeatOfVaporization must be finite and > 0 kJ/kg.")
            return trace.build(output: nil)
        }

        let coc = input.cyclesOfConcentration.rawRatio
        guard coc.isFinite, coc > 1.0 else {
            trace.addBlocker(
                code: "CW_INVALID_COC",
                message: String(format: "cyclesOfConcentration %.3f must be strictly > 1.0.", coc)
            )
            return trace.build(output: nil)
        }

        let driftKgS = input.driftLossRate.value(in: .kgPerSecond)
        guard driftKgS.isFinite, driftKgS >= 0.0 else {
            trace.addBlocker(code: "CW_NEGATIVE_DRIFT", message: "driftLossRate must be finite and >= 0 kg/s.")
            return trace.build(output: nil)
        }

        let evapKgS = qKW / hfgKJkg
        let blowdownKgS = evapKgS / (coc - 1.0)
        let makeupKgS = evapKgS + blowdownKgS + driftKgS

        do {
            let output = CoolingWaterBlowdownOutput(
                evaporationRate: try MassFlow(value: evapKgS, unit: .kgPerSecond),
                blowdownRate: try MassFlow(value: blowdownKgS, unit: .kgPerSecond),
                driftLossRate: input.driftLossRate,
                makeupWaterRate: try MassFlow(value: makeupKgS, unit: .kgPerSecond)
            )

            trace.addStep(
                id: "cw-water-balance",
                description: "Compute cooling tower evaporation, blowdown, and total make-up water rates",
                equation: "m_evap = Q / h_fg; m_bd = m_evap / (COC - 1); m_mu = m_evap + m_bd + m_drift",
                result: String(format: "m_evap=%.4f, m_bd=%.4f, m_mu=%.4f kg/s", evapKgS, blowdownKgS, makeupKgS),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "CW_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
