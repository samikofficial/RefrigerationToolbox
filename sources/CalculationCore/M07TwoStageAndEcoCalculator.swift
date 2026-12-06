import CoreUnits
import Foundation
import ThermoEngine

/// Two-stage / economizer cycle topology in `M07`.
public enum M07Topology: String, Sendable, Hashable, Codable {
    case twoStageIntercoolerFull = "two_stage_intercooler_full"
    case economizerSubcooler = "economizer_subcooler"
}

/// Intermediate pressure specification.
public enum M07InterstageSpec: Sendable, Hashable, Codable {
    case geometricMean
    case explicitPressure(Pressure)
    case explicitTemperature(Temperature, reference: TemperatureReference)
}

/// Strictly typed inputs for `M07` Two-Stage (`SHK`) & Economizer (`ECO`) Cycle.
public struct M07TwoStageInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let topology: M07Topology
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let evapTempReference: TemperatureReference?
    public let condensingTemp: Temperature
    public let condTempReference: TemperatureReference?
    public let interstageSpec: M07InterstageSpec?
    public let usefulSuperheat: TemperatureDelta
    public let condenserSubcooling: TemperatureDelta
    public let ecoLiquidSubcoolingApproach: TemperatureDelta?
    public let interstageDesuperheatSuperheat: TemperatureDelta?
    public let targetCoolingCapacity: ThermalPower
    public let isentropicEfficiencyLow: Percentage?
    public let isentropicEfficiencyHigh: Percentage?
    public let electromechanicalEfficiencyLow: Percentage?
    public let electromechanicalEfficiencyHigh: Percentage?

    public init(
        mode: CalculationMode,
        topology: M07Topology,
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        evapTempReference: TemperatureReference? = nil,
        condensingTemp: Temperature,
        condTempReference: TemperatureReference? = nil,
        interstageSpec: M07InterstageSpec? = nil,
        usefulSuperheat: TemperatureDelta,
        condenserSubcooling: TemperatureDelta,
        ecoLiquidSubcoolingApproach: TemperatureDelta? = nil,
        interstageDesuperheatSuperheat: TemperatureDelta? = nil,
        targetCoolingCapacity: ThermalPower,
        isentropicEfficiencyLow: Percentage? = nil,
        isentropicEfficiencyHigh: Percentage? = nil,
        electromechanicalEfficiencyLow: Percentage? = nil,
        electromechanicalEfficiencyHigh: Percentage? = nil
    ) {
        self.mode = mode
        self.topology = topology
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.evapTempReference = evapTempReference
        self.condensingTemp = condensingTemp
        self.condTempReference = condTempReference
        self.interstageSpec = interstageSpec
        self.usefulSuperheat = usefulSuperheat
        self.condenserSubcooling = condenserSubcooling
        self.ecoLiquidSubcoolingApproach = ecoLiquidSubcoolingApproach
        self.interstageDesuperheatSuperheat = interstageDesuperheatSuperheat
        self.targetCoolingCapacity = targetCoolingCapacity
        self.isentropicEfficiencyLow = isentropicEfficiencyLow
        self.isentropicEfficiencyHigh = isentropicEfficiencyHigh
        self.electromechanicalEfficiencyLow = electromechanicalEfficiencyLow
        self.electromechanicalEfficiencyHigh = electromechanicalEfficiencyHigh
    }
}

public struct M07TwoStageOutput: Sendable, Hashable, Codable {
    public let topology: M07Topology
    public let refrigerant: Refrigerant
    public let evapSaturation: SaturationPair
    public let interstageSaturation: SaturationPair
    public let condSaturation: SaturationPair

    public let lowStageMassFlow: MassFlow
    public let highStageMassFlow: MassFlow
    public let interstageOrEcoMassFlow: MassFlow

    public let lowStagePressureRatio: DimensionlessRatio
    public let highStagePressureRatio: DimensionlessRatio

    public let lowStageShaftPower: MechanicalPower
    public let highStageShaftPower: MechanicalPower
    public let totalShaftPower: MechanicalPower
    public let totalElectricalPower: ElectricalPower?

    public let subcooledLiquidTempBeforeEvap: Temperature
    public let highStageDischargeTemp: Temperature
    public let condenserHeatRejection: ThermalPower
    public let systemCopShaft: COP
    public let systemCopEffective: COP?
    public let singleStageBaselineCop: COP
    /// Fractional COP improvement `(systemCopShaft - singleStageBaselineCop) / singleStageBaselineCop`.
    public let copImprovementRatio: DimensionlessRatio

    public init(
        topology: M07Topology,
        refrigerant: Refrigerant,
        evapSaturation: SaturationPair,
        interstageSaturation: SaturationPair,
        condSaturation: SaturationPair,
        lowStageMassFlow: MassFlow,
        highStageMassFlow: MassFlow,
        interstageOrEcoMassFlow: MassFlow,
        lowStagePressureRatio: DimensionlessRatio,
        highStagePressureRatio: DimensionlessRatio,
        lowStageShaftPower: MechanicalPower,
        highStageShaftPower: MechanicalPower,
        totalShaftPower: MechanicalPower,
        totalElectricalPower: ElectricalPower?,
        subcooledLiquidTempBeforeEvap: Temperature,
        highStageDischargeTemp: Temperature,
        condenserHeatRejection: ThermalPower,
        systemCopShaft: COP,
        systemCopEffective: COP?,
        singleStageBaselineCop: COP,
        copImprovementRatio: DimensionlessRatio
    ) {
        self.topology = topology
        self.refrigerant = refrigerant
        self.evapSaturation = evapSaturation
        self.interstageSaturation = interstageSaturation
        self.condSaturation = condSaturation
        self.lowStageMassFlow = lowStageMassFlow
        self.highStageMassFlow = highStageMassFlow
        self.interstageOrEcoMassFlow = interstageOrEcoMassFlow
        self.lowStagePressureRatio = lowStagePressureRatio
        self.highStagePressureRatio = highStagePressureRatio
        self.lowStageShaftPower = lowStageShaftPower
        self.highStageShaftPower = highStageShaftPower
        self.totalShaftPower = totalShaftPower
        self.totalElectricalPower = totalElectricalPower
        self.subcooledLiquidTempBeforeEvap = subcooledLiquidTempBeforeEvap
        self.highStageDischargeTemp = highStageDischargeTemp
        self.condenserHeatRejection = condenserHeatRejection
        self.systemCopShaft = systemCopShaft
        self.systemCopEffective = systemCopEffective
        self.singleStageBaselineCop = singleStageBaselineCop
        self.copImprovementRatio = copImprovementRatio
    }
}

/// `M07` Two-Stage (`SHK`) & Economizer (`ECO`) Cycle Calculator.
public enum M07TwoStageAndEcoCalculator {
    public static func calculate(
        input: M07TwoStageInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M07TwoStageOutput> {
        var trace = TraceBuilder(
            moduleId: .m07,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("topology", label: "Cycle topology", value: input.topology.rawValue)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("evaporatingTemp", label: "Evaporating temp", value: "\(input.evaporatingTemp.value(in: .celsius)) °C")
        trace.addInput("condensingTemp", label: "Condensing temp", value: "\(input.condensingTemp.value(in: .celsius)) °C")
        trace.addInput("targetCoolingCapacity", label: "Cooling capacity", value: "\(input.targetCoolingCapacity.value(in: .kilowatt)) kW")

        if input.targetCoolingCapacity <= .zero {
            trace.addBlocker(code: "M07_NON_POSITIVE_CAPACITY", message: "targetCoolingCapacity must be > 0 kW.", parameter: "targetCoolingCapacity")
        }
        if input.usefulSuperheat < .zero || input.condenserSubcooling < .zero {
            trace.addBlocker(code: "M07_NEGATIVE_SH_SC", message: "usefulSuperheat and condenserSubcooling must be >= 0 ΔK.")
        }

        // Resolve Fast Mode assumptions vs Detailed Mode required parameters
        let evapRef: TemperatureReference
        if let r = input.evapTempReference {
            evapRef = r
        } else if input.mode == .fast {
            evapRef = RatingStandard.en12900.defaultReference
            trace.addAssumption(
                parameter: "evapTempReference",
                value: evapRef.rawValue,
                justification: "Fast Mode binds evaporating temperature to dewPoint per EN 12900.",
                normativeBasis: "EN 12900 / 01-ten-modules-spec.md §7"
            )
        } else {
            evapRef = .dewPoint
            trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit evapTempReference.", parameter: "evapTempReference")
        }

        let condRef: TemperatureReference
        if let r = input.condTempReference {
            condRef = r
        } else if input.mode == .fast {
            condRef = RatingStandard.en12900.defaultReference
            trace.addAssumption(
                parameter: "condTempReference",
                value: condRef.rawValue,
                justification: "Fast Mode binds condensing temperature to dewPoint per EN 12900.",
                normativeBasis: "EN 12900 / 01-ten-modules-spec.md §7"
            )
        } else {
            condRef = .dewPoint
            trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit condTempReference.", parameter: "condTempReference")
        }

        let resolvedInterstage: M07InterstageSpec
        if let spec = input.interstageSpec {
            resolvedInterstage = spec
        } else if input.mode == .fast {
            resolvedInterstage = .geometricMean
            trace.addAssumption(
                parameter: "interstageSpec",
                value: "P_int = sqrt(P_evap * P_cond)",
                justification: "Geometric mean intermediate pressure giving balanced stage pressure ratios in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §7"
            )
        } else {
            resolvedInterstage = .geometricMean
            trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit interstageSpec.", parameter: "interstageSpec")
        }

        let resolvedEcoApproach: TemperatureDelta
        let resolvedInterstageSH: TemperatureDelta
        switch input.topology {
        case .economizerSubcooler:
            resolvedInterstageSH = .zero
            if let app = input.ecoLiquidSubcoolingApproach {
                if app < .zero {
                    trace.addBlocker(code: "M07_NEGATIVE_ECO_APPROACH", message: "ecoLiquidSubcoolingApproach must be >= 0 ΔK.")
                }
                resolvedEcoApproach = app
            } else if input.mode == .fast {
                resolvedEcoApproach = (try? TemperatureDelta.kelvinDelta(10.0)) ?? .zero
                trace.addAssumption(
                    parameter: "ecoLiquidSubcoolingApproach",
                    value: "10.0 ΔK",
                    justification: "Default 10 K approach between economizer saturation temperature and subcooled liquid outlet per BITZER SOFTWARE (ST-610).",
                    normativeBasis: "bitzer-hermann-deep-dive.md §1 (ST-610)"
                )
                trace.addSource(SourceCitation(sourceId: "bitzer-st-610", documentCode: "BITZER ST-610 (Economizer Operation)"))
            } else {
                resolvedEcoApproach = .zero
                trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit ecoLiquidSubcoolingApproach for economizer topology.", parameter: "ecoLiquidSubcoolingApproach")
            }

        case .twoStageIntercoolerFull:
            resolvedEcoApproach = .zero
            if let sh = input.interstageDesuperheatSuperheat {
                if sh < .zero {
                    trace.addBlocker(code: "M07_NEGATIVE_INTERSTAGE_SH", message: "interstageDesuperheatSuperheat must be >= 0 ΔK.")
                }
                resolvedInterstageSH = sh
            } else if input.mode == .fast {
                resolvedInterstageSH = .zero
                trace.addAssumption(
                    parameter: "interstageDesuperheatSuperheat",
                    value: "0.0 ΔK (saturated vapor at P_int)",
                    justification: "Full interstage desuperheating to saturated vapor (Q=1) in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §7 / KB-150"
                )
            } else {
                resolvedInterstageSH = .zero
                trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit interstageDesuperheatSuperheat for two-stage intercooler topology.", parameter: "interstageDesuperheatSuperheat")
            }
        }

        let etaLow: Percentage
        if let eL = input.isentropicEfficiencyLow {
            etaLow = eL
        } else if input.mode == .fast {
            etaLow = (try? Percentage(percent: 100.0)) ?? resolvedPct100()
            trace.addAssumption(
                parameter: "isentropicEfficiencyLow",
                value: "100 % (Theoretical)",
                justification: "Theoretical isentropic low-stage compression in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §7"
            )
        } else {
            etaLow = resolvedPct100()
            trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit isentropicEfficiencyLow.", parameter: "isentropicEfficiencyLow")
        }

        let etaHigh: Percentage
        if let eH = input.isentropicEfficiencyHigh {
            etaHigh = eH
        } else if input.mode == .fast {
            etaHigh = (try? Percentage(percent: 100.0)) ?? resolvedPct100()
            trace.addAssumption(
                parameter: "isentropicEfficiencyHigh",
                value: "100 % (Theoretical)",
                justification: "Theoretical isentropic high-stage compression in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §7"
            )
        } else {
            etaHigh = resolvedPct100()
            trace.addBlocker(code: "M07_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit isentropicEfficiencyHigh.", parameter: "isentropicEfficiencyHigh")
        }

        if etaLow.percent <= 0.0 || etaHigh.percent <= 0.0 {
            trace.addBlocker(code: "M07_INVALID_ETA_IS", message: "Stage isentropic efficiencies must be > 0 %.")
        }
        if (input.electromechanicalEfficiencyLow == nil) != (input.electromechanicalEfficiencyHigh == nil) {
            trace.addBlocker(
                code: "M07_INCOMPLETE_ETA_EL",
                message: "electromechanicalEfficiencyLow and electromechanicalEfficiencyHigh must either both be provided or both be nil."
            )
        }
        if let eElL = input.electromechanicalEfficiencyLow, eElL.percent <= 0.0 {
            trace.addBlocker(code: "M07_INVALID_ETA_EL", message: "electromechanicalEfficiencyLow must be > 0 %.")
        }
        if let eElH = input.electromechanicalEfficiencyHigh, eElH.percent <= 0.0 {
            trace.addBlocker(code: "M07_INVALID_ETA_EL", message: "electromechanicalEfficiencyHigh must be > 0 %.")
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            let evapSat = try thermo.saturationPressures(refrigerant: input.refrigerant, at: input.evaporatingTemp, reference: evapRef)
            let condSat = try thermo.saturationPressures(refrigerant: input.refrigerant, at: input.condensingTemp, reference: condRef)

            guard condSat.pressure > evapSat.pressure else {
                trace.addBlocker(code: "M07_INVALID_PRESSURE_ORDER", message: "Condensing pressure must exceed evaporating pressure.")
                return trace.build(output: nil)
            }

            let interSat: SaturationPair
            switch resolvedInterstage {
            case .geometricMean:
                let pIntPa = sqrt(evapSat.pressure.value(in: .pascal) * condSat.pressure.value(in: .pascal))
                interSat = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: try .pascal(pIntPa))
            case .explicitPressure(let p):
                interSat = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: p.asAbsolute)
            case .explicitTemperature(let t, let ref):
                interSat = try thermo.saturationPressures(refrigerant: input.refrigerant, at: t, reference: ref)
            }

            guard interSat.pressure > evapSat.pressure && interSat.pressure < condSat.pressure else {
                trace.addBlocker(
                    code: "M07_INVALID_INTERSTAGE_PRESSURE",
                    message: "Intermediate pressure \(interSat.pressure.value(in: .bar)) bar(a) must lie strictly between P_evap (\(evapSat.pressure.value(in: .bar)) bar(a)) and P_cond (\(condSat.pressure.value(in: .bar)) bar(a))."
                )
                return trace.build(output: nil)
            }

            // Evaporator suction state (superheat relative to dewPoint)
            let state1: ThermodynamicState
            if input.usefulSuperheat == .zero {
                state1 = try thermo.stateFromPQ(refrigerant: input.refrigerant, pressure: evapSat.pressure, quality: .saturatedVapor)
            } else {
                state1 = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: evapSat.pressure,
                    temperature: try evapSat.dewTemp + input.usefulSuperheat
                )
            }

            // Condenser outlet liquid state (subcooling relative to bubblePoint)
            let state3: ThermodynamicState
            if input.condenserSubcooling == .zero {
                state3 = try thermo.stateFromPQ(refrigerant: input.refrigerant, pressure: condSat.pressure, quality: .saturatedLiquid)
            } else {
                state3 = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: condSat.pressure,
                    temperature: try condSat.bubbleTemp - input.condenserSubcooling
                )
            }

            // Low-stage compression: state1 -> state2_low (at P_int)
            let state2sLow = try thermo.isentropicCompression(
                refrigerant: input.refrigerant,
                suctionState: state1,
                dischargePressure: interSat.pressure
            )
            let dhIsLowJ = (state2sLow.enthalpy - state1.enthalpy).value(in: .joulePerKg)
            guard dhIsLowJ > 0.0 else {
                trace.addBlocker(
                    code: "M07_NON_POSITIVE_STAGE_WORK",
                    message: "Low-stage isentropic enthalpy rise must be > 0 J/kg."
                )
                return trace.build(output: nil)
            }
            let h2Low = try Enthalpy.jPerKg(state1.enthalpy.value(in: .joulePerKg) + dhIsLowJ / etaLow.fraction)
            let state2Low = try thermo.stateFromPH(refrigerant: input.refrigerant, pressure: interSat.pressure, enthalpy: h2Low)

            let mDotLowKgS: Double
            let mDotExtraKgS: Double
            let mDotHighKgS: Double
            let highSuctionState: ThermodynamicState
            let subcooledLiquidTemp: Temperature

            switch input.topology {
            case .economizerSubcooler:
                let tSubEco = try interSat.bubbleTemp + resolvedEcoApproach
                guard tSubEco < state3.temperature else {
                    trace.addBlocker(
                        code: "M07_ECO_APPROACH_INVALID",
                        message: "Economizer subcooled liquid temperature (\(tSubEco.value(in: .celsius)) °C) must be lower than condenser outlet temperature (\(state3.temperature.value(in: .celsius)) °C)."
                    )
                    return trace.build(output: nil)
                }
                let stateSubEco = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: condSat.pressure,
                    temperature: tSubEco
                )
                subcooledLiquidTemp = tSubEco

                // ECO vapor leaving subcooler at P_int saturated vapor (Q=1)
                let stateEcoVapor = try thermo.stateFromPQ(
                    refrigerant: input.refrigerant,
                    pressure: interSat.pressure,
                    quality: .saturatedVapor
                )

                let q0SpecJ = (state1.enthalpy - stateSubEco.enthalpy).value(in: .joulePerKg)
                let dhEcoLiquidJ = (state3.enthalpy - stateSubEco.enthalpy).value(in: .joulePerKg)
                let dhEcoVaporJ = (stateEcoVapor.enthalpy - state3.enthalpy).value(in: .joulePerKg)
                guard q0SpecJ > 0.0, dhEcoLiquidJ > 0.0, dhEcoVaporJ > 0.0 else {
                    trace.addBlocker(code: "M07_INVALID_ECO_BALANCE", message: "Invalid economizer enthalpy balance.")
                    return trace.build(output: nil)
                }

                mDotLowKgS = input.targetCoolingCapacity.value(in: .watt) / q0SpecJ
                mDotExtraKgS = mDotLowKgS * (dhEcoLiquidJ / dhEcoVaporJ)
                mDotHighKgS = mDotLowKgS + mDotExtraKgS

                let hMixJ = (mDotLowKgS * state2Low.enthalpy.value(in: .joulePerKg) +
                             mDotExtraKgS * stateEcoVapor.enthalpy.value(in: .joulePerKg)) / mDotHighKgS
                highSuctionState = try thermo.stateFromPH(
                    refrigerant: input.refrigerant,
                    pressure: interSat.pressure,
                    enthalpy: try Enthalpy.jPerKg(hMixJ)
                )

            case .twoStageIntercoolerFull:
                let stateIntLiq = try thermo.stateFromPQ(
                    refrigerant: input.refrigerant,
                    pressure: interSat.pressure,
                    quality: .saturatedLiquid
                )
                subcooledLiquidTemp = stateIntLiq.temperature

                if resolvedInterstageSH == .zero {
                    highSuctionState = try thermo.stateFromPQ(
                        refrigerant: input.refrigerant,
                        pressure: interSat.pressure,
                        quality: .saturatedVapor
                    )
                } else {
                    highSuctionState = try thermo.stateFromPT(
                        refrigerant: input.refrigerant,
                        pressure: interSat.pressure,
                        temperature: try interSat.dewTemp + resolvedInterstageSH
                    )
                }

                let q0SpecJ = (state1.enthalpy - stateIntLiq.enthalpy).value(in: .joulePerKg)
                let denomHighJ = (highSuctionState.enthalpy - state3.enthalpy).value(in: .joulePerKg)
                let numLowJ = (state2Low.enthalpy - stateIntLiq.enthalpy).value(in: .joulePerKg)
                guard q0SpecJ > 0.0, denomHighJ > 0.0, numLowJ > 0.0 else {
                    trace.addBlocker(code: "M07_INVALID_INTERCOOLER_BALANCE", message: "Invalid two-stage intercooler enthalpy balance.")
                    return trace.build(output: nil)
                }

                mDotLowKgS = input.targetCoolingCapacity.value(in: .watt) / q0SpecJ
                mDotHighKgS = mDotLowKgS * (numLowJ / denomHighJ)
                guard mDotHighKgS >= mDotLowKgS else {
                    trace.addBlocker(
                        code: "M07_INVALID_INTERCOOLER_BALANCE",
                        message: "Invalid intercooler mass balance: high-stage mass flow (\(mDotHighKgS) kg/s) < low-stage mass flow (\(mDotLowKgS) kg/s)."
                    )
                    return trace.build(output: nil)
                }
                mDotExtraKgS = mDotHighKgS - mDotLowKgS
            }

            // High-stage compression: highSuctionState -> state2_high (at P_cond)
            let state2sHigh = try thermo.isentropicCompression(
                refrigerant: input.refrigerant,
                suctionState: highSuctionState,
                dischargePressure: condSat.pressure
            )
            let dhIsHighJ = (state2sHigh.enthalpy - highSuctionState.enthalpy).value(in: .joulePerKg)
            guard dhIsHighJ > 0.0 else {
                trace.addBlocker(
                    code: "M07_NON_POSITIVE_STAGE_WORK",
                    message: "High-stage isentropic enthalpy rise must be > 0 J/kg."
                )
                return trace.build(output: nil)
            }
            let h2High = try Enthalpy.jPerKg(highSuctionState.enthalpy.value(in: .joulePerKg) + dhIsHighJ / etaHigh.fraction)
            let state2High = try thermo.stateFromPH(refrigerant: input.refrigerant, pressure: condSat.pressure, enthalpy: h2High)

            let mLow = try MassFlow.kgPerSecond(mDotLowKgS)
            let mHigh = try MassFlow.kgPerSecond(mDotHighKgS)
            let mExtra = try MassFlow.kgPerSecond(mDotExtraKgS)

            let pShaftLowW = mDotLowKgS * (state2Low.enthalpy - state1.enthalpy).value(in: .joulePerKg)
            let pShaftHighW = mDotHighKgS * (state2High.enthalpy - highSuctionState.enthalpy).value(in: .joulePerKg)
            let lowShaft = try MechanicalPower.watt(pShaftLowW)
            let highShaft = try MechanicalPower.watt(pShaftHighW)
            let totalShaft = lowShaft + highShaft

            let totalEl: ElectricalPower?
            let copEff: COP?
            if let etaElL = input.electromechanicalEfficiencyLow,
               let etaElH = input.electromechanicalEfficiencyHigh {
                let pElLow = try ElectricalPower.watt(pShaftLowW / etaElL.fraction)
                let pElHigh = try ElectricalPower.watt(pShaftHighW / etaElH.fraction)
                let pElSum = pElLow + pElHigh
                totalEl = pElSum
                copEff = try input.targetCoolingCapacity / pElSum
            } else {
                totalEl = nil
                copEff = nil
            }

            let qCond = mHigh * (state2High.enthalpy - state3.enthalpy)
            let copShaft = try input.targetCoolingCapacity / totalShaft

            let prLow = try DimensionlessRatio(
                rawRatio: interSat.pressure.value(in: .pascal) / evapSat.pressure.value(in: .pascal)
            )
            let prHigh = try DimensionlessRatio(
                rawRatio: condSat.pressure.value(in: .pascal) / interSat.pressure.value(in: .pascal)
            )

            // Single-stage baseline COP at identical evap/cond/SH/SC with eta_low (or mean stage eta) for transparent comparison
            let single2s = try thermo.isentropicCompression(
                refrigerant: input.refrigerant,
                suctionState: state1,
                dischargePressure: condSat.pressure
            )
            let q0BaseJ = (state1.enthalpy - state3.enthalpy).value(in: .joulePerKg)
            let lBaseJ = (single2s.enthalpy - state1.enthalpy).value(in: .joulePerKg) / etaLow.fraction
            guard q0BaseJ > 0.0, lBaseJ > 0.0 else {
                trace.addBlocker(
                    code: "M07_INVALID_BASELINE_CYCLE",
                    message: "Single-stage baseline specific capacity or compression work is non-positive."
                )
                return trace.build(output: nil)
            }
            let copBase = try COP(rawValue: q0BaseJ / lBaseJ)
            let rawGain = (copShaft.rawValue - copBase.rawValue) / copBase.rawValue
            let improvement: DimensionlessRatio
            if rawGain >= 0.0 {
                improvement = try DimensionlessRatio(rawRatio: rawGain)
            } else {
                improvement = try DimensionlessRatio(rawRatio: 0.0)
                trace.addWarning(
                    code: "M07_NO_COP_IMPROVEMENT",
                    message: "Two-stage/ECO shaft COP (\(copShaft.rawValue)) does not exceed single-stage baseline (\(copBase.rawValue)) at this operating point."
                )
            }

            if max(prLow.rawRatio / prHigh.rawRatio, prHigh.rawRatio / prLow.rawRatio) > 1.5 {
                trace.addWarning(
                    code: "M07_STAGE_RATIO_IMBALANCE",
                    message: "Stage pressure ratio imbalance (Pi_low=\(prLow.rawRatio), Pi_high=\(prHigh.rawRatio) > 1.5×)."
                )
            }

            trace.addStep(
                id: "M07_TWO_STAGE_BALANCE",
                description: "Two-stage / economizer mass & energy balance vs single-stage baseline",
                equation: "m_HP > m_LP via interstage/ECO energy balance; COP_sys = Q0 / (P_low + P_high)",
                result: "m_LP=\(mLow.value(in: .kgPerHour)) kg/h, m_HP=\(mHigh.value(in: .kgPerHour)) kg/h, COP_sys=\(copShaft.rawValue), COP_1st=\(copBase.rawValue)"
            )

            return trace.build(
                output: M07TwoStageOutput(
                    topology: input.topology,
                    refrigerant: input.refrigerant,
                    evapSaturation: evapSat,
                    interstageSaturation: interSat,
                    condSaturation: condSat,
                    lowStageMassFlow: mLow,
                    highStageMassFlow: mHigh,
                    interstageOrEcoMassFlow: mExtra,
                    lowStagePressureRatio: prLow,
                    highStagePressureRatio: prHigh,
                    lowStageShaftPower: lowShaft,
                    highStageShaftPower: highShaft,
                    totalShaftPower: totalShaft,
                    totalElectricalPower: totalEl,
                    subcooledLiquidTempBeforeEvap: subcooledLiquidTemp,
                    highStageDischargeTemp: state2High.temperature,
                    condenserHeatRejection: qCond,
                    systemCopShaft: copShaft,
                    systemCopEffective: copEff,
                    singleStageBaselineCop: copBase,
                    copImprovementRatio: improvement
                )
            )
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M07_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M07_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func resolvedPct100() -> Percentage {
        do { return try Percentage(percent: 100.0) } catch { preconditionFailure("\(error)") }
    }
}
