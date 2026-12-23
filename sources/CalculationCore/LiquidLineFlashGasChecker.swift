import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Liquid-Line Flash Gas Checker (Zero Bare Double)

public struct LiquidLineFlashGasInput: Sendable, Hashable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let condenserOutletPressure: AbsolutePressure
    public let liquidTempAtValve: Temperature
    public let liquidDensity: Density
    public let frictionPressureDrop: PressureDelta
    /// Upward vertical rise from receiver/condenser outlet to expansion valve inlet.
    public let verticalRise: Length
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode = .detailed,
        refrigerant: Refrigerant,
        condenserOutletPressure: AbsolutePressure,
        liquidTempAtValve: Temperature,
        liquidDensity: Density,
        frictionPressureDrop: PressureDelta,
        verticalRise: Length,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.condenserOutletPressure = condenserOutletPressure
        self.liquidTempAtValve = liquidTempAtValve
        self.liquidDensity = liquidDensity
        self.frictionPressureDrop = frictionPressureDrop
        self.verticalRise = verticalRise
        self.atmosphericReference = atmosphericReference
    }
}

public struct LiquidLineFlashGasOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let frictionPressureDrop: PressureDelta
    public let staticHeadPressureDrop: PressureDelta
    public let valveInletPressure: AbsolutePressure
    public let bubbleTempAtValve: Temperature
    public let liquidTempAtValve: Temperature
    /// `T_bubble(P_valve) - T_liquid`. Negative or zero indicates flash gas formation.
    public let subcoolingMarginAtValve: TemperatureDelta
    public let hasFlashGas: Bool
}

// MARK: - Checker

/// Reuses `M11RefrigerantPTCalculator` to evaluate liquid-line friction + static head pressure drop
/// against `T_bubble(P_valve)`. Flags flash gas whenever `T_liquid >= T_bubble(P_valve)`.
public struct LiquidLineFlashGasChecker: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-liquid-line-flash-gas",
        documentCode: "ASHRAE Handbook — Refrigeration, Ch. 2",
        version: "Liquid-line hydraulics",
        sectionOrPage: "Static head & friction loss vs bubble-point saturation temperature"
    )

    public init() {}

    public func check(
        input: LiquidLineFlashGasInput,
        thermo: ThermoProvider
    ) -> CalculationResult<LiquidLineFlashGasOutput> {
        var trace = TraceBuilder(moduleId: .m05, mode: input.mode, thermoBackend: thermo.backendIdentifier)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("condenserOutletP", label: "Condenser Outlet P", value: String(format: "%.3f bar(a)", input.condenserOutletPressure.value(in: .bar)))
        trace.addInput("liquidTemp", label: "Liquid Temp", value: String(format: "%.2f °C", input.liquidTempAtValve.value(in: .celsius)))
        trace.addInput("liquidDensity", label: "Liquid Density", value: String(format: "%.1f kg/m³", input.liquidDensity.value(in: .kgPerCubicMeter)))
        trace.addInput("frictionDrop", label: "Friction ΔP", value: String(format: "%.2f kPa", input.frictionPressureDrop.value(in: .kilopascal)))
        trace.addInput("verticalRise", label: "Vertical Rise", value: String(format: "%.2f m", input.verticalRise.value(in: .meter)))
        trace.addSource(Self.sourceCitation)

        let pCondPa = input.condenserOutletPressure.value(in: .pascal)
        guard pCondPa.isFinite, pCondPa > 0.0 else {
            trace.addBlocker(code: "FLASH_INVALID_OUTLET_PRESSURE", message: "condenserOutletPressure must be finite and > 0 Pa.")
            return trace.build(output: nil)
        }

        let rho = input.liquidDensity.value(in: .kgPerCubicMeter)
        guard rho.isFinite, rho > 0.0 else {
            trace.addBlocker(code: "FLASH_NON_POSITIVE_DENSITY", message: "liquidDensity must be finite and > 0 kg/m³.")
            return trace.build(output: nil)
        }

        let dpFrictionPa = input.frictionPressureDrop.value(in: .pascal)
        guard dpFrictionPa.isFinite, dpFrictionPa >= 0.0 else {
            trace.addBlocker(code: "FLASH_INVALID_FRICTION_DROP", message: "frictionPressureDrop must be finite and >= 0 Pa.")
            return trace.build(output: nil)
        }

        let riseM = input.verticalRise.value(in: .meter)
        guard riseM.isFinite, riseM >= 0.0 else {
            trace.addBlocker(code: "FLASH_INVALID_VERTICAL_RISE", message: "verticalRise must be finite and >= 0 m.")
            return trace.build(output: nil)
        }

        let g = 9.80665 // ISO 80000-3 standard gravity [m/s²]
        let dpStaticPa = rho * g * riseM
        let pValvePa = pCondPa - dpFrictionPa - dpStaticPa

        guard pValvePa.isFinite, pValvePa > 0.0 else {
            trace.addBlocker(
                code: "FLASH_VALVE_PRESSURE_NON_POSITIVE",
                message: String(format: "Calculated TXV/EEV inlet pressure %.1f Pa must be strictly positive.", pValvePa)
            )
            return trace.build(output: nil)
        }

        do {
            let pValve = try AbsolutePressure(value: pValvePa, unit: .pascal)
            let m11Res = M11RefrigerantPTCalculator().calculate(
                input: M11Input(
                    mode: input.mode,
                    refrigerant: input.refrigerant,
                    operation: .temperatureFromPressure(
                        pressure: .absolute(pValve),
                        atmosphericReference: input.atmosphericReference
                    )
                ),
                thermo: thermo
            )

            guard m11Res.isValid, let sat = m11Res.output?.saturationPoint else {
                for b in m11Res.blockers {
                    trace.addBlocker(code: b.code, message: b.message)
                }
                return trace.build(output: nil)
            }

            let tBubbleC = sat.bubbleTemp.value(in: .celsius)
            let tLiquidC = input.liquidTempAtValve.value(in: .celsius)
            let marginK = tBubbleC - tLiquidC
            let hasFlashGas = tLiquidC >= tBubbleC

            if hasFlashGas {
                trace.addWarning(
                    code: "FLASH_GAS_DETECTED",
                    message: String(format: "Flash gas risk: T_liquid (%.2f °C) >= T_bubble at valve (%.2f °C).", tLiquidC, tBubbleC)
                )
            } else if marginK < 2.0 {
                trace.addWarning(
                    code: "FLASH_GAS_LOW_SUBCOOLING_MARGIN",
                    message: String(format: "Low subcooling margin before expansion valve: %.2f ΔK (< 2.0 ΔK).", marginK)
                )
            }

            let output = LiquidLineFlashGasOutput(
                refrigerant: input.refrigerant,
                frictionPressureDrop: input.frictionPressureDrop,
                staticHeadPressureDrop: try PressureDelta(value: dpStaticPa, unit: .pascal),
                valveInletPressure: pValve,
                bubbleTempAtValve: sat.bubbleTemp,
                liquidTempAtValve: input.liquidTempAtValve,
                subcoolingMarginAtValve: try TemperatureDelta.kelvinDelta(marginK),
                hasFlashGas: hasFlashGas
            )

            trace.addStep(
                id: "liquid-flash-check",
                description: "Compare liquid temperature against bubble-point saturation temperature at TXV/EEV inlet",
                equation: "P_valve = P_cond - dP_fric - rho*g*H; margin = T_bubble(P_valve) - T_liq",
                result: String(format: "P_valve=%.3f bar(a), T_bubble=%.2f °C, margin=%.2f ΔK, flashGas=%@", pValve.value(in: .bar), tBubbleC, marginK, hasFlashGas ? "true" : "false"),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "FLASH_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
