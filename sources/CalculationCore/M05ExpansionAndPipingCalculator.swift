import CoreUnits
import Foundation
import ThermoEngine

/// Refrigerant line role for hydraulic and oil-return sizing.
public enum M05LineRole: String, Sendable, Hashable, Codable {
    case suction
    case discharge
    case liquid
}

public enum M05PipeMaterial: String, Sendable, Hashable, Codable {
    case copper
    case steel
}

public enum M05ValveType: String, Sendable, Hashable, Codable {
    case txv
    case eev
}

public enum M05OilReturnStatus: String, Sendable, Hashable, Codable {
    case notApplicable = "not_applicable"
    case ok = "ok"
    case insufficientVelocity = "insufficient_velocity"
}

/// Specification of a single refrigerant piping segment.
public struct M05LineSpec: Sendable, Hashable, Codable {
    public let id: String
    public let role: M05LineRole
    public let material: M05PipeMaterial
    public let innerDiameter: Length
    public let straightLength: Length
    public let equivalentLength: Length?
    public let verticalLift: Length
    public let pipeRoughness: Length?
    public let minLoadRatio: Percentage?

    public init(
        id: String,
        role: M05LineRole,
        material: M05PipeMaterial,
        innerDiameter: Length,
        straightLength: Length,
        equivalentLength: Length? = nil,
        verticalLift: Length,
        pipeRoughness: Length? = nil,
        minLoadRatio: Percentage? = nil
    ) {
        self.id = id
        self.role = role
        self.material = material
        self.innerDiameter = innerDiameter
        self.straightLength = straightLength
        self.equivalentLength = equivalentLength
        self.verticalLift = verticalLift
        self.pipeRoughness = pipeRoughness
        self.minLoadRatio = minLoadRatio
    }
}

/// Expansion valve (TXV/EEV) operating boundary specification.
public struct M05ValveInput: Sendable, Hashable, Codable {
    public let valveType: M05ValveType
    public let condensingPressure: AbsolutePressure
    public let evaporatingPressure: AbsolutePressure
    public let liquidTempBeforeValve: Temperature
    public let liquidLinePressureDrop: PressureDelta
    public let distributorAndFittingDrop: PressureDelta?
    public let liquidVerticalLift: Length
    public let ratedValveKv: FlowCoefficient?

    public init(
        valveType: M05ValveType,
        condensingPressure: AbsolutePressure,
        evaporatingPressure: AbsolutePressure,
        liquidTempBeforeValve: Temperature,
        liquidLinePressureDrop: PressureDelta,
        distributorAndFittingDrop: PressureDelta? = nil,
        liquidVerticalLift: Length,
        ratedValveKv: FlowCoefficient? = nil
    ) {
        self.valveType = valveType
        self.condensingPressure = condensingPressure
        self.evaporatingPressure = evaporatingPressure
        self.liquidTempBeforeValve = liquidTempBeforeValve
        self.liquidLinePressureDrop = liquidLinePressureDrop
        self.distributorAndFittingDrop = distributorAndFittingDrop
        self.liquidVerticalLift = liquidVerticalLift
        self.ratedValveKv = ratedValveKv
    }
}

/// Strictly typed inputs for `M05` Expansion Valve & Line Sizing.
public struct M05ExpansionAndPipingInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let massFlow: MassFlow
    public let suctionState: ThermodynamicState
    public let dischargeState: ThermodynamicState
    public let liquidState: ThermodynamicState
    public let lines: [M05LineSpec]
    public let valve: M05ValveInput?
    public let minOilReturnVelocityRiser: Velocity?

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        massFlow: MassFlow,
        suctionState: ThermodynamicState,
        dischargeState: ThermodynamicState,
        liquidState: ThermodynamicState,
        lines: [M05LineSpec],
        valve: M05ValveInput? = nil,
        minOilReturnVelocityRiser: Velocity? = nil
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.massFlow = massFlow
        self.suctionState = suctionState
        self.dischargeState = dischargeState
        self.liquidState = liquidState
        self.lines = lines
        self.valve = valve
        self.minOilReturnVelocityRiser = minOilReturnVelocityRiser
    }
}

public struct M05LineResult: Sendable, Hashable, Codable {
    public let id: String
    public let role: M05LineRole
    public let equivalentLengthUsed: Length
    public let velocityFullLoad: Velocity
    public let velocityMinLoad: Velocity
    public let reynoldsNumber: DimensionlessRatio
    public let frictionFactor: DimensionlessRatio
    public let pressureDrop: PressureDelta
    public let equivalentSatTempDrop: TemperatureDelta?
    public let oilReturnStatus: M05OilReturnStatus

    public init(
        id: String,
        role: M05LineRole,
        equivalentLengthUsed: Length,
        velocityFullLoad: Velocity,
        velocityMinLoad: Velocity,
        reynoldsNumber: DimensionlessRatio,
        frictionFactor: DimensionlessRatio,
        pressureDrop: PressureDelta,
        equivalentSatTempDrop: TemperatureDelta?,
        oilReturnStatus: M05OilReturnStatus
    ) {
        self.id = id
        self.role = role
        self.equivalentLengthUsed = equivalentLengthUsed
        self.velocityFullLoad = velocityFullLoad
        self.velocityMinLoad = velocityMinLoad
        self.reynoldsNumber = reynoldsNumber
        self.frictionFactor = frictionFactor
        self.pressureDrop = pressureDrop
        self.equivalentSatTempDrop = equivalentSatTempDrop
        self.oilReturnStatus = oilReturnStatus
    }
}

public struct M05ValveResult: Sendable, Hashable, Codable {
    public let valveType: M05ValveType
    public let hydrostaticHeadLoss: PressureDelta
    public let inletPressureBeforeValve: AbsolutePressure
    public let availableValvePressureDrop: PressureDelta
    public let requiredKv: FlowCoefficient
    public let valveLoadRatio: Percentage?

    public init(
        valveType: M05ValveType,
        hydrostaticHeadLoss: PressureDelta,
        inletPressureBeforeValve: AbsolutePressure,
        availableValvePressureDrop: PressureDelta,
        requiredKv: FlowCoefficient,
        valveLoadRatio: Percentage?
    ) {
        self.valveType = valveType
        self.hydrostaticHeadLoss = hydrostaticHeadLoss
        self.inletPressureBeforeValve = inletPressureBeforeValve
        self.availableValvePressureDrop = availableValvePressureDrop
        self.requiredKv = requiredKv
        self.valveLoadRatio = valveLoadRatio
    }
}

public struct M05ExpansionAndPipingOutput: Sendable, Hashable, Codable {
    public let lines: [M05LineResult]
    public let valve: M05ValveResult?

    public init(lines: [M05LineResult], valve: M05ValveResult?) {
        self.lines = lines
        self.valve = valve
    }
}

/// `M05` Expansion Valve (TXV/EEV) & Darcy-Weisbach Piping Sizing Calculator.
public enum M05ExpansionAndPipingCalculator {
    private static let gravity: Double = 9.80665

    public static func calculate(
        input: M05ExpansionAndPipingInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M05ExpansionAndPipingOutput> {
        var trace = TraceBuilder(
            moduleId: .m05,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("massFlow", label: "Mass flow", value: "\(input.massFlow.value(in: .kgPerHour)) kg/h")

        // 1. Pre-validate flow, refrigerant identity, and static line compatibility/geometry
        if input.massFlow.value(in: .kgPerSecond) <= 0.0 {
            trace.addBlocker(code: "M05_NON_POSITIVE_FLOW", message: "massFlow must be > 0 kg/s.", parameter: "massFlow")
        }
        if input.suctionState.refrigerant != input.refrigerant ||
            input.dischargeState.refrigerant != input.refrigerant ||
            input.liquidState.refrigerant != input.refrigerant {
            trace.addBlocker(
                code: "M05_REFRIGERANT_MISMATCH",
                message: "All ThermodynamicState inputs must match requested refrigerant \(input.refrigerant.rawValue)."
            )
        }
        if input.lines.isEmpty && input.valve == nil {
            trace.addBlocker(code: "M05_EMPTY_INPUT", message: "At least one line or valve specification is required.")
        }

        for line in input.lines {
            if !input.refrigerant.isCopperCompatible && line.material == .copper {
                trace.addBlocker(
                    code: "M05_COPPER_AMMONIA_INCOMPATIBLE",
                    message: "Line '\(line.id)' uses copper with \(input.refrigerant.rawValue) (ammonia is incompatible with copper; steel required).",
                    parameter: line.id
                )
            }
            let d = line.innerDiameter.value(in: .meter)
            let lStraight = line.straightLength.value(in: .meter)
            if d <= 0.0 || lStraight <= 0.0 {
                trace.addBlocker(
                    code: "M05_INVALID_PIPE_GEOMETRY",
                    message: "Line '\(line.id)' innerDiameter and straightLength must be > 0 m.",
                    parameter: line.id
                )
            }
            if let eq = line.equivalentLength, eq.value(in: .meter) < lStraight {
                trace.addBlocker(
                    code: "M05_INVALID_EQUIVALENT_LENGTH",
                    message: "Line '\(line.id)' equivalentLength (\(eq.value(in: .meter)) m) cannot be less than straightLength (\(lStraight) m).",
                    parameter: "equivalentLength"
                )
            }
            if let ml = line.minLoadRatio, ml.percent <= 0.0 {
                trace.addBlocker(
                    code: "M05_INVALID_MIN_LOAD_RATIO",
                    message: "Line '\(line.id)' minLoadRatio (\(ml.percent) %) must be > 0 %.",
                    parameter: "minLoadRatio"
                )
            }
        }

        let hasRiser = input.lines.contains {
            ($0.role == .suction || $0.role == .discharge) && $0.verticalLift.value(in: .meter) > 0.0
        }

        let resolvedMinOilVel: Velocity?
        if hasRiser {
            if let vMin = input.minOilReturnVelocityRiser {
                if vMin.value(in: .metersPerSecond) <= 0.0 {
                    trace.addBlocker(code: "M05_INVALID_OIL_VELOCITY", message: "minOilReturnVelocityRiser must be > 0 m/s.")
                }
                resolvedMinOilVel = vMin
            } else if input.mode == .fast {
                resolvedMinOilVel = try? Velocity.mps(7.5)
                trace.addAssumption(
                    parameter: "minOilReturnVelocityRiser",
                    value: "7.5 m/s",
                    justification: "Standard vertical gas riser minimum velocity for oil entrainment in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §5"
                )
            } else {
                resolvedMinOilVel = nil
                trace.addBlocker(
                    code: "M05_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit minOilReturnVelocityRiser when vertical vapor risers exist.",
                    parameter: "minOilReturnVelocityRiser"
                )
            }
        } else {
            resolvedMinOilVel = input.minOilReturnVelocityRiser
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            var lineResults: [M05LineResult] = []
            let mDot = input.massFlow.value(in: .kgPerSecond)

            for line in input.lines {
                let d = line.innerDiameter.value(in: .meter)
                let lStraight = line.straightLength.value(in: .meter)

                let lEq: Length
                if let eq = line.equivalentLength {
                    lEq = eq
                } else if input.mode == .fast {
                    lEq = try Length.meter(lStraight * 1.30)
                    trace.addAssumption(
                        parameter: "equivalentLength[\(line.id)]",
                        value: "\(lEq.value(in: .meter)) m (1.30 × straightLength)",
                        justification: "Fast Mode adds +30% equivalent length allowance for valves and fittings.",
                        normativeBasis: "01-ten-modules-spec.md §5"
                    )
                } else {
                    trace.addBlocker(
                        code: "M05_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires explicit equivalentLength for line '\(line.id)'.",
                        parameter: "equivalentLength"
                    )
                    return trace.build(output: nil)
                }

                let roughness: Length
                if let r = line.pipeRoughness {
                    roughness = r
                } else if input.mode == .fast {
                    let epsMm = line.material == .copper ? 0.0015 : 0.045
                    roughness = try Length.millimeter(epsMm)
                    trace.addAssumption(
                        parameter: "pipeRoughness[\(line.id)]",
                        value: "\(epsMm) mm (\(line.material.rawValue))",
                        justification: "Standard roughness for drawn copper (0.0015 mm) or commercial steel (0.045 mm) in Fast Mode.",
                        normativeBasis: "Darcy-Weisbach / 01-ten-modules-spec.md §5"
                    )
                } else {
                    trace.addBlocker(
                        code: "M05_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires explicit pipeRoughness for line '\(line.id)'.",
                        parameter: "pipeRoughness"
                    )
                    return trace.build(output: nil)
                }

                let minLoadPct: Percentage
                if let ml = line.minLoadRatio {
                    minLoadPct = ml
                } else if input.mode == .fast {
                    minLoadPct = try Percentage(percent: 100.0)
                    trace.addAssumption(
                        parameter: "minLoadRatio[\(line.id)]",
                        value: "100 %",
                        justification: "Full-load check assumed in Fast Mode when part-load ratio is unspecified.",
                        normativeBasis: "01-ten-modules-spec.md §5"
                    )
                } else {
                    trace.addBlocker(
                        code: "M05_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires explicit minLoadRatio for line '\(line.id)'.",
                        parameter: "minLoadRatio"
                    )
                    return trace.build(output: nil)
                }

                let stateForLine: ThermodynamicState
                switch line.role {
                case .suction: stateForLine = input.suctionState
                case .discharge: stateForLine = input.dischargeState
                case .liquid: stateForLine = input.liquidState
                }

                guard let mu = stateForLine.dynamicViscosity else {
                    trace.addBlocker(
                        code: "M05_MISSING_VISCOSITY",
                        message: "ThermodynamicState for \(line.role.rawValue) line '\(line.id)' lacks dynamicViscosity.",
                        parameter: line.id
                    )
                    return trace.build(output: nil)
                }

                let rho = stateForLine.density.value(in: .kgPerCubicMeter)
                let muVal = mu.value(in: .pascalSecond)
                let area = Double.pi * d * d / 4.0
                let vel = mDot / (rho * area)
                let velMin = vel * minLoadPct.fraction
                let reVal = (rho * vel * d) / muVal

                let fVal: Double
                if reVal < 2_300.0 {
                    fVal = 64.0 / max(reVal, 1e-6)
                } else {
                    let relRough = roughness.value(in: .meter) / d
                    let term = log10((relRough / 3.7) + (5.74 / pow(reVal, 0.9)))
                    fVal = 0.25 / (term * term)
                }

                let dpPa = fVal * (lEq.value(in: .meter) / d) * (0.5 * rho * vel * vel)
                let dp = try PressureDelta.nonNegative(value: dpPa, unit: .pascal)

                // Saturation temperature drop for vapor lines (suction/discharge)
                let eqTempDrop: TemperatureDelta?
                if line.role == .suction || line.role == .discharge {
                    let pAfter = try stateForLine.pressure - dp
                    let satBefore = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: stateForLine.pressure)
                    let satAfter = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: pAfter)
                    eqTempDrop = satBefore.dewTemp - satAfter.dewTemp
                } else {
                    eqTempDrop = nil
                }

                // Oil return check on vertical risers (suction / discharge)
                let oilStatus: M05OilReturnStatus
                if (line.role == .suction || line.role == .discharge),
                   line.verticalLift.value(in: .meter) > 0.0,
                   let minVel = resolvedMinOilVel {
                    if velMin < minVel.value(in: .metersPerSecond) {
                        oilStatus = .insufficientVelocity
                        trace.addWarning(
                            code: "M05_LOW_RISER_OIL_VELOCITY",
                            message: "Line '\(line.id)' min-load riser velocity \(velMin) m/s is below \(minVel.value(in: .metersPerSecond)) m/s (consider double riser).",
                            parameter: line.id
                        )
                    } else {
                        oilStatus = .ok
                    }
                } else {
                    oilStatus = .notApplicable
                }

                if (line.role == .suction || line.role == .discharge) && vel > 25.0 {
                    trace.addWarning(
                        code: "M05_HIGH_GAS_VELOCITY",
                        message: "Line '\(line.id)' gas velocity \(vel) m/s exceeds 25 m/s (noise/erosion risk).",
                        parameter: line.id
                    )
                }

                lineResults.append(
                    M05LineResult(
                        id: line.id,
                        role: line.role,
                        equivalentLengthUsed: lEq,
                        velocityFullLoad: try Velocity.mps(vel),
                        velocityMinLoad: try Velocity.mps(velMin),
                        reynoldsNumber: try DimensionlessRatio(rawRatio: reVal),
                        frictionFactor: try DimensionlessRatio(rawRatio: fVal),
                        pressureDrop: dp,
                        equivalentSatTempDrop: eqTempDrop,
                        oilReturnStatus: oilStatus
                    )
                )
            }

            // 2. Expansion valve (TXV/EEV) sizing
            var valveResult: M05ValveResult? = nil
            if let vInput = input.valve {
                guard vInput.liquidLinePressureDrop >= .zero else {
                    trace.addBlocker(code: "M05_NEGATIVE_LINE_DP", message: "liquidLinePressureDrop must be >= 0.")
                    return trace.build(output: nil)
                }
                let distDrop: PressureDelta
                if let dDrop = vInput.distributorAndFittingDrop {
                    guard dDrop >= .zero else {
                        trace.addBlocker(code: "M05_NEGATIVE_DIST_DP", message: "distributorAndFittingDrop must be >= 0.")
                        return trace.build(output: nil)
                    }
                    distDrop = dDrop
                } else if input.mode == .fast {
                    distDrop = .zero
                    trace.addAssumption(
                        parameter: "distributorAndFittingDrop",
                        value: "0.0 Δbar",
                        justification: "Zero additional distributor pressure drop assumed in Fast Mode.",
                        normativeBasis: "01-ten-modules-spec.md §5"
                    )
                } else {
                    trace.addBlocker(
                        code: "M05_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires explicit distributorAndFittingDrop for valve sizing.",
                        parameter: "distributorAndFittingDrop"
                    )
                    return trace.build(output: nil)
                }

                let rhoLiq = input.liquidState.density.value(in: .kgPerCubicMeter)
                let dpStaticPa = rhoLiq * gravity * vInput.liquidVerticalLift.value(in: .meter)
                let dpStatic = try PressureDelta.nonNegative(value: dpStaticPa, unit: .pascal)

                let pInValve = try vInput.condensingPressure - vInput.liquidLinePressureDrop - dpStatic

                // Flash gas check before expansion valve: P_in_valve must exceed P_bubble(T_liq_before)
                let satAtLiqTemp = try thermo.saturationPressures(
                    refrigerant: input.refrigerant,
                    at: vInput.liquidTempBeforeValve,
                    reference: .bubblePoint
                )
                guard pInValve > satAtLiqTemp.pressure else {
                    trace.addBlocker(
                        code: "M05_FLASH_GAS_BEFORE_VALVE",
                        message: "Liquid pressure before valve (\(pInValve.value(in: .bar)) bar(a)) <= bubble-point pressure (\(satAtLiqTemp.pressure.value(in: .bar)) bar(a)) at \(vInput.liquidTempBeforeValve.value(in: .celsius)) °C; flash gas forms before expansion valve."
                    )
                    return trace.build(output: nil)
                }

                let availDP = pInValve - vInput.evaporatingPressure - distDrop
                guard availDP.value(in: .bar) > 0.0 else {
                    trace.addBlocker(
                        code: "M05_NON_POSITIVE_VALVE_DP",
                        message: "Available pressure drop across valve (\(availDP.value(in: .bar)) Δbar) must be > 0."
                    )
                    return trace.build(output: nil)
                }

                // Kv = m_dot[kg/h] / sqrt(1000 * rho_liq[kg/m³] * dP[bar])
                let kvVal = input.massFlow.value(in: .kgPerHour) / sqrt(1_000.0 * rhoLiq * availDP.value(in: .bar))
                let reqKv = try FlowCoefficient.kv(kvVal)

                var loadRatio: Percentage? = nil
                if let rated = vInput.ratedValveKv {
                    let rKv = rated.value(in: .kv)
                    guard rKv > 0.0 else {
                        trace.addBlocker(code: "M05_INVALID_RATED_KV", message: "ratedValveKv must be > 0.")
                        return trace.build(output: nil)
                    }
                    let pct = (kvVal / rKv) * 100.0
                    if pct > 100.0 {
                        trace.addBlocker(
                            code: "M05_VALVE_UNDERSIZED",
                            message: "Required Kv (\(kvVal)) exceeds rated valve Kv (\(rKv))."
                        )
                        return trace.build(output: nil)
                    }
                    loadRatio = try Percentage(percent: pct)
                    if pct < 25.0 || pct > 90.0 {
                        trace.addWarning(
                            code: "M05_VALVE_LOAD_SUBOPTIMAL",
                            message: "Valve Kv loading \(pct)% is outside recommended 25%..90% range."
                        )
                    }
                }

                valveResult = M05ValveResult(
                    valveType: vInput.valveType,
                    hydrostaticHeadLoss: dpStatic,
                    inletPressureBeforeValve: pInValve,
                    availableValvePressureDrop: availDP,
                    requiredKv: reqKv,
                    valveLoadRatio: loadRatio
                )

                trace.addStep(
                    id: "M05_VALVE_KV",
                    description: "Expansion valve available ΔP (including liquid static head) and Kv sizing",
                    equation: "ΔP_valve = P_c - ΔP_liq - ρgH - P_0 - ΔP_dist; Kv = m_dot / sqrt(1000 * ρ * ΔP_bar)",
                    result: "ΔP_valve=\(availDP.value(in: .bar)) Δbar, Kv=\(kvVal) m³/h"
                )
            }

            return trace.build(output: M05ExpansionAndPipingOutput(lines: lineResults, valve: valveResult))
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M05_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M05_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
