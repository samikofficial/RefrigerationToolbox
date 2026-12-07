import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Input & Output Types

public enum M15SecondaryFluidKind: String, Sendable, Hashable, Codable {
    case water
    case ethyleneGlycol = "MEG"
    case propyleneGlycol = "MPG"
    case brine
}

public enum M15EvaporatorMaterial: String, Sendable, Hashable, Codable {
    case stainlessSteel = "stainless_steel"
    case carbonSteel = "carbon_steel"
    case copperBrazed = "copper_brazed"
    case titanium
}

public struct M15VerifiedSecondaryFluidPoint: Sendable, Hashable, Codable {
    public let fluidKind: M15SecondaryFluidKind
    public let concentration: Percentage
    public let density: Density
    public let specificHeatCapacity: SpecificHeatCapacity
    public let dynamicViscosity: DynamicViscosity
    public let thermalConductivity: ThermalConductivity
    public let freezeTemp: Temperature
    public let minValidTemp: Temperature
    public let maxValidTemp: Temperature
    public let sourceCitation: SourceCitation

    public init(
        fluidKind: M15SecondaryFluidKind,
        concentration: Percentage,
        density: Density,
        specificHeatCapacity: SpecificHeatCapacity,
        dynamicViscosity: DynamicViscosity,
        thermalConductivity: ThermalConductivity,
        freezeTemp: Temperature,
        minValidTemp: Temperature,
        maxValidTemp: Temperature,
        sourceCitation: SourceCitation
    ) {
        self.fluidKind = fluidKind
        self.concentration = concentration
        self.density = density
        self.specificHeatCapacity = specificHeatCapacity
        self.dynamicViscosity = dynamicViscosity
        self.thermalConductivity = thermalConductivity
        self.freezeTemp = freezeTemp
        self.minValidTemp = minValidTemp
        self.maxValidTemp = maxValidTemp
        self.sourceCitation = sourceCitation
    }
}

public struct M15SecondaryFluidInput: Sendable, Hashable, Codable {
    public let inletTemp: Temperature
    public let outletTemp: Temperature
    public let verifiedProperties: M15VerifiedSecondaryFluidPoint

    public init(
        inletTemp: Temperature,
        outletTemp: Temperature,
        verifiedProperties: M15VerifiedSecondaryFluidPoint
    ) {
        self.inletTemp = inletTemp
        self.outletTemp = outletTemp
        self.verifiedProperties = verifiedProperties
    }
}

public struct M15HydraulicLoopInput: Sendable, Hashable, Codable {
    public let evaporatorPressureDrop: PressureDelta
    public let maxAllowedEvaporatorPressureDrop: PressureDelta?
    public let externalLoopPressureDrop: PressureDelta?
    public let pumpEfficiency: Percentage?
    public let motorEfficiency: Percentage?
    public let includePumpHeatInChillerLoad: Bool
    public let evaporatorFoulingFactor: ThermalResistance?

    public init(
        evaporatorPressureDrop: PressureDelta,
        maxAllowedEvaporatorPressureDrop: PressureDelta? = nil,
        externalLoopPressureDrop: PressureDelta? = nil,
        pumpEfficiency: Percentage? = nil,
        motorEfficiency: Percentage? = nil,
        includePumpHeatInChillerLoad: Bool = true,
        evaporatorFoulingFactor: ThermalResistance? = nil
    ) {
        self.evaporatorPressureDrop = evaporatorPressureDrop
        self.maxAllowedEvaporatorPressureDrop = maxAllowedEvaporatorPressureDrop
        self.externalLoopPressureDrop = externalLoopPressureDrop
        self.pumpEfficiency = pumpEfficiency
        self.motorEfficiency = motorEfficiency
        self.includePumpHeatInChillerLoad = includePumpHeatInChillerLoad
        self.evaporatorFoulingFactor = evaporatorFoulingFactor
    }
}

public struct M15PartLoadPoint: Sendable, Hashable, Codable {
    public let loadFraction: Percentage
    public let weight: DimensionlessRatio
    public let coolingCapacity: ThermalPower
    public let totalElectricalPower: ElectricalPower

    public init(
        loadFraction: Percentage,
        weight: DimensionlessRatio,
        coolingCapacity: ThermalPower,
        totalElectricalPower: ElectricalPower
    ) {
        self.loadFraction = loadFraction
        self.weight = weight
        self.coolingCapacity = coolingCapacity
        self.totalElectricalPower = totalElectricalPower
    }
}

public struct M15SeasonalRatingSpec: Sendable, Hashable, Codable {
    public let standardName: String
    public let points: [M15PartLoadPoint]
    public let sourceCitation: SourceCitation

    public init(
        standardName: String,
        points: [M15PartLoadPoint],
        sourceCitation: SourceCitation
    ) {
        self.standardName = standardName
        self.points = points
        self.sourceCitation = sourceCitation
    }
}

public struct M15Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let tempReference: TemperatureReference?
    public let evaporatorMaterial: M15EvaporatorMaterial
    public let secondaryFluid: M15SecondaryFluidInput
    public let requiredFreezeMargin: TemperatureDelta?
    public let coolingDuty: ThermalPower
    public let hydraulicLoop: M15HydraulicLoopInput
    public let seasonalEfficiencySpec: M15SeasonalRatingSpec?

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        tempReference: TemperatureReference? = nil,
        evaporatorMaterial: M15EvaporatorMaterial = .stainlessSteel,
        secondaryFluid: M15SecondaryFluidInput,
        requiredFreezeMargin: TemperatureDelta? = nil,
        coolingDuty: ThermalPower,
        hydraulicLoop: M15HydraulicLoopInput,
        seasonalEfficiencySpec: M15SeasonalRatingSpec? = nil
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.tempReference = tempReference
        self.evaporatorMaterial = evaporatorMaterial
        self.secondaryFluid = secondaryFluid
        self.requiredFreezeMargin = requiredFreezeMargin
        self.coolingDuty = coolingDuty
        self.hydraulicLoop = hydraulicLoop
        self.seasonalEfficiencySpec = seasonalEfficiencySpec
    }
}

public struct M15SeasonalEfficiencyResult: Sendable, Hashable, Codable {
    public let standardName: String
    public let weightedSeasonalCOP: COP
    public let pointCOPs: [COP]
    public let sourceCitation: SourceCitation

    public init(
        standardName: String,
        weightedSeasonalCOP: COP,
        pointCOPs: [COP],
        sourceCitation: SourceCitation
    ) {
        self.standardName = standardName
        self.weightedSeasonalCOP = weightedSeasonalCOP
        self.pointCOPs = pointCOPs
        self.sourceCitation = sourceCitation
    }
}

public struct M15Output: Sendable, Hashable, Codable {
    public let evapSaturation: SaturationPair
    public let freezeSafetyMargin: TemperatureDelta
    public let secondaryFluidMassFlow: MassFlow
    public let secondaryFluidVolumeFlow: VolumeFlow
    public let totalLoopPressureDrop: PressureDelta
    public let pumpHydraulicPower: MechanicalPower
    public let pumpElectricalPower: ElectricalPower?
    public let pumpHeatRejectionToLoop: ThermalPower?
    public let totalEvaporatorLoad: ThermalPower
    public let seasonalEfficiency: M15SeasonalEfficiencyResult?
    public let industrialComplianceHints: [String]

    public init(
        evapSaturation: SaturationPair,
        freezeSafetyMargin: TemperatureDelta,
        secondaryFluidMassFlow: MassFlow,
        secondaryFluidVolumeFlow: VolumeFlow,
        totalLoopPressureDrop: PressureDelta,
        pumpHydraulicPower: MechanicalPower,
        pumpElectricalPower: ElectricalPower? = nil,
        pumpHeatRejectionToLoop: ThermalPower? = nil,
        totalEvaporatorLoad: ThermalPower,
        seasonalEfficiency: M15SeasonalEfficiencyResult? = nil,
        industrialComplianceHints: [String] = []
    ) {
        self.evapSaturation = evapSaturation
        self.freezeSafetyMargin = freezeSafetyMargin
        self.secondaryFluidMassFlow = secondaryFluidMassFlow
        self.secondaryFluidVolumeFlow = secondaryFluidVolumeFlow
        self.totalLoopPressureDrop = totalLoopPressureDrop
        self.pumpHydraulicPower = pumpHydraulicPower
        self.pumpElectricalPower = pumpElectricalPower
        self.pumpHeatRejectionToLoop = pumpHeatRejectionToLoop
        self.totalEvaporatorLoad = totalEvaporatorLoad
        self.seasonalEfficiency = seasonalEfficiency
        self.industrialComplianceHints = industrialComplianceHints
    }
}

// MARK: - Calculator

/// `M15`: Chillers, Secondary Fluids, Freeze-Margin Safety & Seasonal Efficiency (`SEER` / `IPLV`).
public struct M15ChillerAndIndustrialCalculator: Sendable {
    public init() {}

    public func calculate(
        input: M15Input,
        thermo: ThermoProvider
    ) -> CalculationResult<M15Output> {
        var trace = TraceBuilder(moduleId: .m15, mode: input.mode, thermoBackend: thermo.backendIdentifier)
        let fluidProps = input.secondaryFluid.verifiedProperties
        trace.addSource(fluidProps.sourceCitation)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("coolingDuty", label: "Cooling Duty", value: String(format: "%.2f kW", input.coolingDuty.value(in: .kilowatt)))
        trace.addInput("secondaryFluid", label: "Secondary Fluid", value: "\(fluidProps.fluidKind.rawValue) \(String(format: "%.1f%%", fluidProps.concentration.percent))")

        // R717 copper incompatibility blocker
        if !input.refrigerant.isCopperCompatible && input.evaporatorMaterial == .copperBrazed {
            trace.addBlocker(
                code: "M15_R717_COPPER_EVAPORATOR",
                message: "R717 (NH3) is chemically incompatible with copper-brazed evaporators; use stainless or carbon steel.",
                parameter: "evaporatorMaterial"
            )
            return trace.build(output: nil)
        }

        guard input.coolingDuty.value(in: .watt) > 0.0 else {
            trace.addBlocker(code: "M15_INVALID_COOLING_DUTY", message: "Cooling duty must be > 0 W.", parameter: "coolingDuty")
            return trace.build(output: nil)
        }

        guard input.condensingTemp > input.evaporatingTemp else {
            trace.addBlocker(
                code: "M15_INVALID_TEMP_ORDER",
                message: String(format: "Condensing temperature (%.2f °C) must be strictly greater than evaporating temperature (%.2f °C).", input.condensingTemp.value(in: .celsius), input.evaporatingTemp.value(in: .celsius)),
                parameter: "condensingTemp"
            )
            return trace.build(output: nil)
        }

        // Secondary fluid inlet > outlet and within verified table bounds (no extrapolation)
        guard input.secondaryFluid.inletTemp > input.secondaryFluid.outletTemp else {
            trace.addBlocker(
                code: "M15_INVALID_FLUID_DELTA_T",
                message: "Secondary fluid inletTemp must be strictly greater than outletTemp in cooling mode.",
                parameter: "outletTemp"
            )
            return trace.build(output: nil)
        }

        if input.secondaryFluid.outletTemp < fluidProps.minValidTemp || input.secondaryFluid.inletTemp > fluidProps.maxValidTemp {
            trace.addBlocker(
                code: "M15_FLUID_TEMP_OUT_OF_RANGE",
                message: String(format: "Secondary fluid temperatures [%.1f, %.1f] °C exceed verified property table bounds [%.1f, %.1f] °C.", input.secondaryFluid.outletTemp.value(in: .celsius), input.secondaryFluid.inletTemp.value(in: .celsius), fluidProps.minValidTemp.value(in: .celsius), fluidProps.maxValidTemp.value(in: .celsius)),
                parameter: "secondaryFluid"
            )
            return trace.build(output: nil)
        }

        // Resolve TemperatureReference
        let resolvedRef: TemperatureReference
        if let ref = input.tempReference {
            resolvedRef = ref
        } else if input.mode == .fast {
            trace.addAssumption(
                parameter: "tempReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "EN 12900 / BITZER DB-260 binds evaporating temperature to dew point.",
                normativeBasis: "BITZER DB-260 / EN 12900"
            )
            resolvedRef = .dewPoint
        } else {
            trace.addBlocker(
                code: "M15_MISSING_TEMP_REFERENCE",
                message: "Explicit TemperatureReference is required in .detailed mode.",
                parameter: "tempReference"
            )
            return trace.build(output: nil)
        }

        // Resolve freeze margin
        let resolvedFreezeMargin: TemperatureDelta
        if let margin = input.requiredFreezeMargin {
            guard margin >= .zero else {
                trace.addBlocker(
                    code: "M15_INVALID_FREEZE_MARGIN",
                    message: "Required freeze margin must be >= 0 ΔK.",
                    parameter: "requiredFreezeMargin"
                )
                return trace.build(output: nil)
            }
            resolvedFreezeMargin = margin
        } else if input.mode == .fast {
            trace.addAssumption(
                parameter: "requiredFreezeMargin",
                value: "5.0 ΔK",
                justification: "Minimum 5.0 ΔK freeze-protection margin relative to min(T_evap_bubble, T_out) in .fast mode.",
                normativeBasis: "Chiller Freeze Protection Practice"
            )
            resolvedFreezeMargin = (try? TemperatureDelta.kelvinDelta(5.0))!
        } else {
            trace.addBlocker(
                code: "M15_MISSING_FREEZE_MARGIN",
                message: "Explicit requiredFreezeMargin is required in .detailed mode.",
                parameter: "requiredFreezeMargin"
            )
            return trace.build(output: nil)
        }

        // Query ThermoEngine for evapSaturation so zeotropic bubbleTemp is strictly checked!
        let evapSat: SaturationPair
        do {
            evapSat = try thermo.saturationPressures(
                refrigerant: input.refrigerant,
                at: input.evaporatingTemp,
                reference: resolvedRef
            )
        } catch {
            trace.addBlocker(
                code: "M15_THERMO_LOOKUP_FAILED",
                message: "ThermoEngine lookup failed for evaporatingTemp: \(error.localizedDescription)",
                parameter: "evaporatingTemp"
            )
            return trace.build(output: nil)
        }

        // Freeze protection check using bubbleTemp (CRITICAL for zeotropes like R448A/R449A)
        let dangerTemp = min(evapSat.bubbleTemp, input.secondaryFluid.outletTemp)
        let freezeMargin = dangerTemp - fluidProps.freezeTemp
        if evapSat.bubbleTemp <= fluidProps.freezeTemp || freezeMargin <= resolvedFreezeMargin {
            trace.addBlocker(
                code: "M15_FREEZE_RISK_CRITICAL",
                message: String(format: "Freeze risk: min(T_evap_bubble=%.2f °C, T_out=%.2f °C) - T_freeze(%.2f °C) = %.2f ΔK <= required %.2f ΔK.", evapSat.bubbleTemp.value(in: .celsius), input.secondaryFluid.outletTemp.value(in: .celsius), fluidProps.freezeTemp.value(in: .celsius), freezeMargin.value(in: .kelvinDelta), resolvedFreezeMargin.value(in: .kelvinDelta)),
                parameter: "evaporatingTemp"
            )
            return trace.build(output: nil)
        }

        // Evaporator fouling & pressure drop checks
        if input.hydraulicLoop.evaporatorFoulingFactor == nil {
            if input.mode == .fast {
                trace.addAssumption(
                    parameter: "evaporatorFoulingFactor",
                    value: "0.000018 m²·K/W",
                    justification: "Standard BITZER SQD DB-260 water/glycol fouling factor in .fast mode.",
                    normativeBasis: "BITZER DB-260"
                )
            } else {
                trace.addBlocker(
                    code: "M15_MISSING_FOULING_FACTOR",
                    message: "Explicit evaporatorFoulingFactor is required in .detailed mode.",
                    parameter: "evaporatorFoulingFactor"
                )
                return trace.build(output: nil)
            }
        }

        if let maxEvapDrop = input.hydraulicLoop.maxAllowedEvaporatorPressureDrop,
           input.hydraulicLoop.evaporatorPressureDrop > maxEvapDrop {
            trace.addBlocker(
                code: "M15_EVAP_PRESSURE_DROP_EXCEEDED",
                message: String(format: "Evaporator pressure drop (%.1f kPa) exceeds maximum allowed (%.1f kPa).", input.hydraulicLoop.evaporatorPressureDrop.value(in: .kilopascal), maxEvapDrop.value(in: .kilopascal)),
                parameter: "evaporatorPressureDrop"
            )
            return trace.build(output: nil)
        }

        let externalDrop: PressureDelta
        if let ext = input.hydraulicLoop.externalLoopPressureDrop {
            externalDrop = ext
        } else if input.mode == .fast {
            trace.addAssumption(
                parameter: "externalLoopPressureDrop",
                value: "0.0 kPa",
                justification: "Only evaporator pressure drop evaluated when external piping loop drop is omitted in .fast mode.",
                normativeBasis: "M15 Fast Mode"
            )
            externalDrop = .zero
        } else {
            trace.addBlocker(
                code: "M15_MISSING_EXTERNAL_LOOP_DROP",
                message: "Explicit externalLoopPressureDrop is required in .detailed mode.",
                parameter: "externalLoopPressureDrop"
            )
            return trace.build(output: nil)
        }

        guard input.hydraulicLoop.evaporatorPressureDrop >= .zero, externalDrop >= .zero else {
            trace.addBlocker(
                code: "M15_INVALID_PRESSURE_DROP",
                message: "Evaporator and external loop pressure drops must be >= 0 Pa.",
                parameter: "evaporatorPressureDrop"
            )
            return trace.build(output: nil)
        }

        let totalDrop = input.hydraulicLoop.evaporatorPressureDrop + externalDrop
        let totalDropPa = totalDrop.value(in: .pascal)
        let deltaTFluid = (input.secondaryFluid.inletTemp - input.secondaryFluid.outletTemp).value(in: .kelvinDelta)
        let cpFluid = fluidProps.specificHeatCapacity.value(in: .joulePerKgK)
        let rhoFluid = fluidProps.density.value(in: .kgPerCubicMeter)
        let qUserW = input.coolingDuty.value(in: .watt)

        // Pump efficiency resolution
        let etaPump: Double? = input.hydraulicLoop.pumpEfficiency?.fraction
        let etaMotor: Double? = input.hydraulicLoop.motorEfficiency?.fraction
        if let ep = etaPump, ep <= 0.0 {
            trace.addBlocker(code: "M15_INVALID_PUMP_EFFICIENCY", message: "Pump efficiency must be > 0%.", parameter: "pumpEfficiency")
            return trace.build(output: nil)
        }
        if let em = etaMotor, em <= 0.0 {
            trace.addBlocker(code: "M15_INVALID_PUMP_EFFICIENCY", message: "Motor efficiency must be > 0%.", parameter: "motorEfficiency")
            return trace.build(output: nil)
        }
        if input.mode == .detailed && (etaPump == nil || etaMotor == nil) {
            trace.addBlocker(
                code: "M15_MISSING_PUMP_EFFICIENCY",
                message: "Explicit pumpEfficiency and motorEfficiency are required in .detailed mode.",
                parameter: "pumpEfficiency"
            )
            return trace.build(output: nil)
        }

        // Closed-form thermal-hydraulic balance including pump heat if enabled:
        // Vdot = Q_evap / (rho * cp * dT), Q_pump = (Vdot * dP) / etaPump
        // => Q_evap = Q_user / (1 - dP / (rho * cp * dT * etaPump))
        let totalEvapW: Double
        if input.hydraulicLoop.includePumpHeatInChillerLoad {
            let effForHeat = etaPump ?? 1.0
            let pumpHeatFraction = totalDropPa / (rhoFluid * cpFluid * deltaTFluid * effForHeat)
            if pumpHeatFraction >= 0.5 {
                trace.addBlocker(
                    code: "M15_HYDRAULIC_DISSIPATION_EXCESSIVE",
                    message: "Pump hydraulic dissipation exceeds 50% of cooling capacity; reduce loop pressure drop.",
                    parameter: "externalLoopPressureDrop"
                )
                return trace.build(output: nil)
            }
            totalEvapW = qUserW / (1.0 - pumpHeatFraction)
        } else {
            totalEvapW = qUserW
        }

        let massFlowKgS = totalEvapW / (cpFluid * deltaTFluid)
        let volFlowM3S = massFlowKgS / rhoFluid
        let pumpHydW = volFlowM3S * totalDropPa
        let pumpHeatW = pumpHydW / (etaPump ?? 1.0)
        let pumpElecW: Double? = (etaPump != nil && etaMotor != nil) ? (pumpHydW / (etaPump! * etaMotor!)) : nil

        if fluidProps.dynamicViscosity.value(in: .pascalSecond) > 0.005 {
            trace.addWarning(
                code: "M15_HIGH_FLUID_VISCOSITY",
                message: String(format: "High secondary fluid viscosity (%.2f mPa·s): check Reynolds number for laminar/transitional heat transfer degradation.", fluidProps.dynamicViscosity.value(in: .millipascalSecond)),
                parameter: "secondaryFluid"
            )
        }

        // Seasonal efficiency (SEER / ESEER / IPLV)
        var seasonalResult: M15SeasonalEfficiencyResult? = nil
        if let spec = input.seasonalEfficiencySpec {
            guard !spec.points.isEmpty else {
                trace.addBlocker(code: "M15_EMPTY_SEASONAL_POINTS", message: "Seasonal rating spec must contain load points.", parameter: "seasonalEfficiencySpec")
                return trace.build(output: nil)
            }
            trace.addSource(spec.sourceCitation)

            let weightSum = spec.points.reduce(0.0) { $0 + $1.weight.rawRatio }
            guard abs(weightSum - 1.0) <= 1e-4 else {
                trace.addBlocker(
                    code: "M15_INVALID_SEASONAL_WEIGHTS",
                    message: String(format: "Seasonal rating weights must sum to 1.0 (got %.5f).", weightSum),
                    parameter: "seasonalEfficiencySpec"
                )
                return trace.build(output: nil)
            }

            var weightedSum = 0.0
            var pointCOPs: [COP] = []
            for pt in spec.points {
                guard pt.weight.rawRatio > 0.0, pt.coolingCapacity.value(in: .watt) > 0.0 else {
                    trace.addBlocker(
                        code: "M15_INVALID_SEASONAL_POINT",
                        message: "Part-load point weight and coolingCapacity must be > 0.",
                        parameter: "seasonalEfficiencySpec"
                    )
                    return trace.build(output: nil)
                }
                let pEl = pt.totalElectricalPower.value(in: .watt)
                guard pEl > 0.0 else {
                    trace.addBlocker(code: "M15_INVALID_SEASONAL_POWER", message: "Part-load electrical power must be > 0 W.", parameter: "seasonalEfficiencySpec")
                    return trace.build(output: nil)
                }
                let copVal = pt.coolingCapacity.value(in: .watt) / pEl
                weightedSum += pt.weight.rawRatio * copVal
                if let copObj = try? COP(rawValue: copVal) {
                    pointCOPs.append(copObj)
                }
            }
            if let weightedCOP = try? COP(rawValue: weightedSum) {
                seasonalResult = M15SeasonalEfficiencyResult(
                    standardName: spec.standardName,
                    weightedSeasonalCOP: weightedCOP,
                    pointCOPs: pointCOPs,
                    sourceCitation: spec.sourceCitation
                )
            }
        }

        var hints: [String] = []
        if input.refrigerant == .R717 {
            hints.append("Industrial R717 (NH3): use OS.A open-type screw or steel shell-and-tube / plate-and-shell; evaluate two-stage/ECO in M07.")
        } else if input.refrigerant == .R290 {
            hints.append("Hydrocarbon R290 (A3): verify EN 378-1 charge limits and ATEX/ventilation in M08.")
        }

        trace.addStep(
            id: "M15-CHILLER-BALANCE",
            description: "Chiller secondary fluid flow, freeze margin (vs bubblePoint), and pump balance",
            equation: "m_dot = Q_evap / (cp·ΔT); margin = min(T_bubble, T_out) - T_freeze",
            result: String(format: "m_dot=%.3f kg/s, margin=%.2f ΔK, Q_evap=%.2f kW", massFlowKgS, freezeMargin.value(in: .kelvinDelta), totalEvapW / 1000.0),
            sourceRef: fluidProps.sourceCitation.documentCode
        )

        do {
            let output = M15Output(
                evapSaturation: evapSat,
                freezeSafetyMargin: freezeMargin,
                secondaryFluidMassFlow: try MassFlow.kgPerSecond(massFlowKgS),
                secondaryFluidVolumeFlow: try VolumeFlow.m3PerHour(volFlowM3S * 3600.0),
                totalLoopPressureDrop: totalDrop,
                pumpHydraulicPower: try MechanicalPower(value: pumpHydW, unit: .watt),
                pumpElectricalPower: try pumpElecW.map { try ElectricalPower(value: $0, unit: .watt) },
                pumpHeatRejectionToLoop: input.hydraulicLoop.includePumpHeatInChillerLoad ? (try ThermalPower(value: pumpHeatW, unit: .watt)) : nil,
                totalEvaporatorLoad: try ThermalPower(value: totalEvapW, unit: .watt),
                seasonalEfficiency: seasonalResult,
                industrialComplianceHints: hints
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "M15_UNIT_ERROR", message: "CoreUnits validation error: \(error.localizedDescription)")
            return trace.build(output: nil)
        }
    }
}
