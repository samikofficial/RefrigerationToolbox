import CoreUnits
import Foundation

// MARK: - TXV / EEV Flow Coefficient Types (Zero Bare Double)

/// Typed liquid flow coefficient `Kv` (`m³/h` of water at `ΔP = 1 bar`).
public struct ValveFlowCoefficientKv: Sendable, Hashable, Codable, Comparable {
    public let rawValue: Double

    public init(rawValue: Double) throws {
        guard rawValue.isFinite && rawValue > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "ValveFlowCoefficientKv", value: rawValue)
        }
        self.rawValue = rawValue
    }

    public static func < (lhs: ValveFlowCoefficientKv, rhs: ValveFlowCoefficientKv) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct EvaporatorValveSizingInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let massFlow: MassFlow
    public let liquidDensity: Density
    public let inletPressure: AbsolutePressure
    public let outletPressure: AbsolutePressure

    public init(
        mode: CalculationMode = .detailed,
        massFlow: MassFlow,
        liquidDensity: Density,
        inletPressure: AbsolutePressure,
        outletPressure: AbsolutePressure
    ) {
        self.mode = mode
        self.massFlow = massFlow
        self.liquidDensity = liquidDensity
        self.inletPressure = inletPressure
        self.outletPressure = outletPressure
    }
}

public struct EvaporatorValveSizingOutput: Sendable, Hashable, Codable {
    public let pressureDrop: PressureDelta
    public let volumetricFlow: VolumeFlow
    public let kv: ValveFlowCoefficientKv

    public init(
        pressureDrop: PressureDelta,
        volumetricFlow: VolumeFlow,
        kv: ValveFlowCoefficientKv
    ) {
        self.pressureDrop = pressureDrop
        self.volumetricFlow = volumetricFlow
        self.kv = kv
    }
}

// MARK: - TXV / EEV Sizing Estimator (IEC 60534-2-1)

/// Pure, deterministic, `Sendable` TXV/EEV incompressible liquid orifice `Kv` estimator
/// using strictly typed `CoreUnits` (IEC 60534-2-1 / EN 12284).
public struct EvaporatorSuperheatValveSizingEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "iec-60534-2-1-kv-liquid",
        documentCode: "IEC 60534-2-1 — Control Valve Sizing Equations (Liquid)",
        version: "Kv = Q * sqrt((rho / 1000) / dP_bar)",
        sectionOrPage: "Incompressible Fluid Flow Coefficient"
    )

    public init() {}

    public func estimate(input: EvaporatorValveSizingInput) -> CalculationResult<EvaporatorValveSizingOutput> {
        var blockers: [CalculationWarning] = []
        let warnings: [CalculationWarning] = []

        let mDot = input.massFlow.value(in: .kgPerSecond)
        let rho = input.liquidDensity.value(in: .kgPerCubicMeter)
        let pInBar = input.inletPressure.value(in: .bar)
        let pOutBar = input.outletPressure.value(in: .bar)

        if !(mDot.isFinite && mDot > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TXV_INVALID_MASS_FLOW",
                    message: "Refrigerant mass flow must be strictly positive.",
                    affectedParameter: "massFlow"
                )
            )
        }
        if !(rho.isFinite && rho > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TXV_INVALID_DENSITY",
                    message: "Liquid density must be strictly positive.",
                    affectedParameter: "liquidDensity"
                )
            )
        }
        if !(pInBar.isFinite && pInBar > 0.0 && pOutBar.isFinite && pOutBar > 0.0 && pInBar > pOutBar) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TXV_INVALID_PRESSURE_DROP",
                    message: "Valve inlet pressure must strictly exceed outlet pressure (P_in > P_out > 0).",
                    affectedParameter: "outletPressure"
                )
            )
        }

        if !blockers.isEmpty {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let dPBar = pInBar - pOutBar
        let vDotM3H = (mDot / rho) * 3600.0
        let kvValue = vDotM3H * sqrt((rho / 1000.0) / dPBar)

        do {
            let output = EvaporatorValveSizingOutput(
                pressureDrop: try PressureDelta(value: dPBar, unit: .bar),
                volumetricFlow: try VolumeFlow(value: vDotM3H, unit: .cubicMetersPerHour),
                kv: try ValveFlowCoefficientKv(rawValue: kvValue)
            )
            let steps = [
                TraceStep(
                    formulaId: "txv-1",
                    description: "IEC 60534-2-1 liquid flow coefficient Kv",
                    equation: "Q = (m_dot / rho) * 3600; Kv = Q * sqrt((rho / 1000) / dP_bar)",
                    resultDisplay: String(format: "Q=%.4f m3/h, dP=%.3f bar, Kv=%.4f m3/h", vDotM3H, dPBar, kvValue),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: .valid,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "massFlow", label: "Mass flow", valueDisplay: String(format: "%.4f kg/s", mDot)),
                        TracedInput(key: "liquidDensity", label: "Liquid density", valueDisplay: String(format: "%.1f kg/m³", rho)),
                        TracedInput(key: "inletPressure", label: "Inlet pressure", valueDisplay: String(format: "%.3f bar(a)", pInBar)),
                        TracedInput(key: "outletPressure", label: "Outlet pressure", valueDisplay: String(format: "%.3f bar(a)", pOutBar))
                    ],
                    assumptions: [],
                    steps: steps,
                    warnings: warnings,
                    blockers: [],
                    sources: [Self.sourceCitation]
                )
            )
        } catch {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "TXV_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
