import CoreUnits
import Foundation

// MARK: - Cylindrical Insulated Pipe Heat Gain/Loss Estimator (Zero Bare Double)

public struct PipeHeatGainInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let pipeOuterRadius: Length
    public let insulationOuterRadius: Length
    public let pipeLength: Length
    public let fluidTemp: Temperature
    public let ambientTemp: Temperature
    /// Explicit insulation thermal conductivity `k` (W/(m·K)), no hidden defaults.
    public let insulationConductivity: ThermalConductivity
    /// Explicit external convective+radiative heat transfer coefficient `h_out` (W/(m²·K)), no hidden defaults.
    public let externalHeatTransferCoeff: HeatTransferCoeff

    public init(
        mode: CalculationMode = .detailed,
        pipeOuterRadius: Length,
        insulationOuterRadius: Length,
        pipeLength: Length,
        fluidTemp: Temperature,
        ambientTemp: Temperature,
        insulationConductivity: ThermalConductivity,
        externalHeatTransferCoeff: HeatTransferCoeff
    ) {
        self.mode = mode
        self.pipeOuterRadius = pipeOuterRadius
        self.insulationOuterRadius = insulationOuterRadius
        self.pipeLength = pipeLength
        self.fluidTemp = fluidTemp
        self.ambientTemp = ambientTemp
        self.insulationConductivity = insulationConductivity
        self.externalHeatTransferCoeff = externalHeatTransferCoeff
    }
}

public struct PipeHeatGainOutput: Sendable, Hashable, Codable {
    public let insulationThickness: Length
    /// Total heat transfer into the pipe (`+` = heat gain into cold pipe, `-` = heat loss from hot pipe).
    public let totalHeatGain: ThermalPower
    /// Heat transfer per unit length (`q' = Q / L`), represented as `ThermalPower` per 1 m reference segment.
    public let heatGainPerMeter: ThermalPower
    public let outerSurfaceTemp: Temperature
}

// MARK: - Estimator

/// Deterministic steady-state 1D cylindrical insulated pipe heat transfer estimator (ISO 12241):
/// `Q/L = 2*pi*(T_amb - T_fluid) / (ln(r_o/r_i)/k + 1/(r_o*h_out))`.
public struct PipeHeatGainEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "iso-12241-cylindrical-pipe",
        documentCode: "ISO 12241 / ASHRAE Fundamentals Ch. 23",
        version: "Cylindrical steady-state",
        sectionOrPage: "Heat transfer and outer surface temperature of insulated cylindrical pipes"
    )

    public init() {}

    public func estimate(input: PipeHeatGainInput) -> CalculationResult<PipeHeatGainOutput> {
        var trace = TraceBuilder(moduleId: .m05, mode: input.mode)
        trace.addInput("pipeOuterRadius", label: "Pipe Outer Radius (r_i)", value: String(format: "%.2f mm", input.pipeOuterRadius.value(in: .millimeter)))
        trace.addInput("insulationOuterRadius", label: "Insulation Outer Radius (r_o)", value: String(format: "%.2f mm", input.insulationOuterRadius.value(in: .millimeter)))
        trace.addInput("pipeLength", label: "Pipe Length", value: String(format: "%.2f m", input.pipeLength.value(in: .meter)))
        trace.addInput("fluidTemp", label: "Fluid Temp", value: String(format: "%.2f °C", input.fluidTemp.value(in: .celsius)))
        trace.addInput("ambientTemp", label: "Ambient Temp", value: String(format: "%.2f °C", input.ambientTemp.value(in: .celsius)))
        trace.addInput("k", label: "Insulation k", value: String(format: "%.4f W/(m·K)", input.insulationConductivity.value(in: .wPerMK)))
        trace.addInput("hOut", label: "External h_out", value: String(format: "%.2f W/(m²·K)", input.externalHeatTransferCoeff.value(in: .wPerM2K)))
        trace.addSource(Self.sourceCitation)

        let rI = input.pipeOuterRadius.value(in: .meter)
        let rO = input.insulationOuterRadius.value(in: .meter)
        let lenM = input.pipeLength.value(in: .meter)
        let k = input.insulationConductivity.value(in: .wPerMK)
        let hOut = input.externalHeatTransferCoeff.value(in: .wPerM2K)

        guard rI.isFinite, rI > 0.0 else {
            trace.addBlocker(code: "PIPE_HG_NON_POSITIVE_INNER_RADIUS", message: "pipeOuterRadius (r_i) must be finite and > 0 m.")
            return trace.build(output: nil)
        }
        guard rO.isFinite, rO > rI else {
            trace.addBlocker(code: "PIPE_HG_INVALID_OUTER_RADIUS", message: "insulationOuterRadius (r_o) must be strictly greater than pipeOuterRadius (r_i).")
            return trace.build(output: nil)
        }
        guard lenM.isFinite, lenM > 0.0 else {
            trace.addBlocker(code: "PIPE_HG_NON_POSITIVE_LENGTH", message: "pipeLength must be finite and > 0 m.")
            return trace.build(output: nil)
        }
        guard k.isFinite, k > 0.0 else {
            trace.addBlocker(code: "PIPE_HG_NON_POSITIVE_K", message: "insulationConductivity must be finite and > 0 W/(m·K).")
            return trace.build(output: nil)
        }
        guard hOut.isFinite, hOut > 0.0 else {
            trace.addBlocker(code: "PIPE_HG_NON_POSITIVE_H", message: "externalHeatTransferCoeff must be finite and > 0 W/(m²·K).")
            return trace.build(output: nil)
        }

        let tAmbC = input.ambientTemp.value(in: .celsius)
        let tFluidC = input.fluidTemp.value(in: .celsius)

        let denom = (log(rO / rI) / k) + (1.0 / (rO * hOut))
        let qPerMW = (2.0 * Double.pi * (tAmbC - tFluidC)) / denom
        let qTotalW = qPerMW * lenM
        let rConv = 1.0 / (2.0 * Double.pi * rO * hOut)
        let tSurfaceC = tAmbC - qPerMW * rConv

        do {
            let output = PipeHeatGainOutput(
                insulationThickness: try Length(value: rO - rI, unit: .meter),
                totalHeatGain: try ThermalPower(value: qTotalW, unit: .watt),
                heatGainPerMeter: try ThermalPower(value: qPerMW, unit: .watt),
                outerSurfaceTemp: try Temperature.celsius(tSurfaceC)
            )

            trace.addStep(
                id: "pipe-cylindrical-heat-gain",
                description: "Compute cylindrical insulated pipe heat gain/loss and outer surface temperature",
                equation: "Q/L = 2*pi*(T_amb - T_fluid) / (ln(r_o/r_i)/k + 1/(r_o*h_out))",
                result: String(format: "q'=%.2f W/m, Q=%.2f W, T_surf=%.2f °C", qPerMW, qTotalW, tSurfaceC),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "PIPE_HG_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
