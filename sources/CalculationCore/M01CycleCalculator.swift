import CoreUnits
import Foundation
import ThermoEngine

/// Saturation input specification for `M01`: either a temperature with optional explicit `TemperatureReference`
/// or an explicit `Pressure` (`bar(a)` / `bar(g)`).
public enum SaturationSpec: Sendable, Hashable, Codable {
    case temperature(Temperature, reference: TemperatureReference?)
    case pressure(Pressure)
}

/// Strictly typed inputs for `M01` Single-Stage Vapor Compression Cycle.
public struct M01CycleInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let evaporationSpec: SaturationSpec
    public let condensationSpec: SaturationSpec
    public let usefulSuperheat: TemperatureDelta
    public let suctionLineSuperheat: TemperatureDelta?
    public let subcooling: TemperatureDelta
    public let targetCoolingCapacity: ThermalPower?
    public let isentropicEfficiency: Percentage?
    public let electromechanicalEfficiency: Percentage?
    public let suctionPressureDrop: PressureDelta?
    public let dischargePressureDrop: PressureDelta?
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        evaporationSpec: SaturationSpec,
        condensationSpec: SaturationSpec,
        usefulSuperheat: TemperatureDelta,
        suctionLineSuperheat: TemperatureDelta? = nil,
        subcooling: TemperatureDelta,
        targetCoolingCapacity: ThermalPower? = nil,
        isentropicEfficiency: Percentage? = nil,
        electromechanicalEfficiency: Percentage? = nil,
        suctionPressureDrop: PressureDelta? = nil,
        dischargePressureDrop: PressureDelta? = nil,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.evaporationSpec = evaporationSpec
        self.condensationSpec = condensationSpec
        self.usefulSuperheat = usefulSuperheat
        self.suctionLineSuperheat = suctionLineSuperheat
        self.subcooling = subcooling
        self.targetCoolingCapacity = targetCoolingCapacity
        self.isentropicEfficiency = isentropicEfficiency
        self.electromechanicalEfficiency = electromechanicalEfficiency
        self.suctionPressureDrop = suctionPressureDrop
        self.dischargePressureDrop = dischargePressureDrop
        self.atmosphericReference = atmosphericReference
    }
}

/// Strictly typed output of `M01` Single-Stage Vapor Compression Cycle.
/// Separates thermodynamic/shaft `MechanicalPower` from motor/grid `ElectricalPower?`.
public struct M01CycleOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let referenceUsedForEvap: TemperatureReference
    public let referenceUsedForCond: TemperatureReference
    public let evapSaturation: SaturationPair
    public let condSaturation: SaturationPair

    public let evaporatorOutletState: ThermodynamicState
    public let compressorSuctionState: ThermodynamicState
    public let isentropicDischargeState: ThermodynamicState
    public let actualDischargeState: ThermodynamicState
    public let condenserOutletState: ThermodynamicState
    public let evaporatorInletState: ThermodynamicState

    public let specificCoolingCapacity: Enthalpy
    public let specificIsentropicWork: Enthalpy
    public let specificActualWork: Enthalpy
    public let specificHeatRejection: Enthalpy
    public let pressureRatio: DimensionlessRatio

    public let massFlow: MassFlow?
    public let suctionVolumeFlow: VolumeFlow?
    public let condenserHeatRejection: ThermalPower?
    public let isentropicCompressionPower: MechanicalPower?
    public let shaftPower: MechanicalPower?
    public let electricalPowerInput: ElectricalPower?

    public let copTheoretical: COP
    public let copEffective: COP?

    public init(
        refrigerant: Refrigerant,
        referenceUsedForEvap: TemperatureReference,
        referenceUsedForCond: TemperatureReference,
        evapSaturation: SaturationPair,
        condSaturation: SaturationPair,
        evaporatorOutletState: ThermodynamicState,
        compressorSuctionState: ThermodynamicState,
        isentropicDischargeState: ThermodynamicState,
        actualDischargeState: ThermodynamicState,
        condenserOutletState: ThermodynamicState,
        evaporatorInletState: ThermodynamicState,
        specificCoolingCapacity: Enthalpy,
        specificIsentropicWork: Enthalpy,
        specificActualWork: Enthalpy,
        specificHeatRejection: Enthalpy,
        pressureRatio: DimensionlessRatio,
        massFlow: MassFlow?,
        suctionVolumeFlow: VolumeFlow?,
        condenserHeatRejection: ThermalPower?,
        isentropicCompressionPower: MechanicalPower?,
        shaftPower: MechanicalPower?,
        electricalPowerInput: ElectricalPower?,
        copTheoretical: COP,
        copEffective: COP?
    ) {
        self.refrigerant = refrigerant
        self.referenceUsedForEvap = referenceUsedForEvap
        self.referenceUsedForCond = referenceUsedForCond
        self.evapSaturation = evapSaturation
        self.condSaturation = condSaturation
        self.evaporatorOutletState = evaporatorOutletState
        self.compressorSuctionState = compressorSuctionState
        self.isentropicDischargeState = isentropicDischargeState
        self.actualDischargeState = actualDischargeState
        self.condenserOutletState = condenserOutletState
        self.evaporatorInletState = evaporatorInletState
        self.specificCoolingCapacity = specificCoolingCapacity
        self.specificIsentropicWork = specificIsentropicWork
        self.specificActualWork = specificActualWork
        self.specificHeatRejection = specificHeatRejection
        self.pressureRatio = pressureRatio
        self.massFlow = massFlow
        self.suctionVolumeFlow = suctionVolumeFlow
        self.condenserHeatRejection = condenserHeatRejection
        self.isentropicCompressionPower = isentropicCompressionPower
        self.shaftPower = shaftPower
        self.electricalPowerInput = electricalPowerInput
        self.copTheoretical = copTheoretical
        self.copEffective = copEffective
    }
}

/// `M01` Single-Stage Vapor Compression Cycle & p-h Analyzer.
public enum M01CycleCalculator {
    public static func calculate(
        input: M01CycleInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M01CycleOutput> {
        var trace = TraceBuilder(
            moduleId: .m01,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("usefulSuperheat", label: "Useful superheat", value: "\(input.usefulSuperheat.value(in: .kelvinDelta)) ΔK")
        trace.addInput("subcooling", label: "Liquid subcooling", value: "\(input.subcooling.value(in: .kelvinDelta)) ΔK")
        if let q0 = input.targetCoolingCapacity {
            trace.addInput("targetCoolingCapacity", label: "Target cooling capacity", value: "\(q0.value(in: .kilowatt)) kW")
        }

        trace.addSource(
            SourceCitation(
                sourceId: "thermo-backend-\(thermo.backendIdentifier)",
                documentCode: "ThermoEngine (\(thermo.backendIdentifier))",
                sectionOrPage: "Single-stage vapor compression cycle + EN 12900 dew/bubble binding"
            )
        )

        // 1. Validate domain invariants & Fast vs Detailed mode parameters
        if input.usefulSuperheat < .zero {
            trace.addBlocker(
                code: "M01_NEGATIVE_SUPERHEAT",
                message: "Useful superheat must be >= 0 ΔK.",
                parameter: "usefulSuperheat"
            )
        }
        if input.subcooling < .zero {
            trace.addBlocker(
                code: "M01_NEGATIVE_SUBCOOLING",
                message: "Liquid subcooling must be >= 0 ΔK.",
                parameter: "subcooling"
            )
        }
        if let q0 = input.targetCoolingCapacity, q0 <= .zero {
            trace.addBlocker(
                code: "M01_NON_POSITIVE_CAPACITY",
                message: "Target cooling capacity must be > 0 kW when specified.",
                parameter: "targetCoolingCapacity"
            )
        }

        let resolvedSuctionLineSH: TemperatureDelta
        let resolvedSuctDP: PressureDelta
        let resolvedDischDP: PressureDelta
        let resolvedEtaIs: Percentage

        switch input.mode {
        case .fast:
            if let shLine = input.suctionLineSuperheat {
                resolvedSuctionLineSH = shLine
            } else {
                resolvedSuctionLineSH = .zero
                trace.addAssumption(
                    parameter: "suctionLineSuperheat",
                    value: "0.0 ΔK",
                    justification: "Idealized adiabatic suction line in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §1"
                )
            }
            if let dpS = input.suctionPressureDrop {
                resolvedSuctDP = dpS
            } else {
                resolvedSuctDP = .zero
                trace.addAssumption(
                    parameter: "suctionPressureDrop",
                    value: "0.0 Δbar",
                    justification: "Idealized zero suction line/evaporator pressure loss in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §1"
                )
            }
            if let dpD = input.dischargePressureDrop {
                resolvedDischDP = dpD
            } else {
                resolvedDischDP = .zero
                trace.addAssumption(
                    parameter: "dischargePressureDrop",
                    value: "0.0 Δbar",
                    justification: "Idealized zero discharge line/condenser pressure loss in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §1"
                )
            }
            if let etaIs = input.isentropicEfficiency {
                resolvedEtaIs = etaIs
            } else {
                // Theoretical isentropic cycle (eta_is = 100%); no fake empirical motor efficiency assumed.
                do {
                    resolvedEtaIs = try Percentage(percent: 100.0)
                } catch {
                    trace.addBlocker(code: "M01_INTERNAL_UNIT_ERROR", message: error.localizedDescription)
                    return trace.build(output: nil)
                }
                trace.addAssumption(
                    parameter: "isentropicEfficiency",
                    value: "100 % (Theoretical cycle)",
                    justification: "Fast Mode computes ideal isentropic compression (COP_th) without assuming empirical compressor efficiency; electricalPowerInput remains nil unless electromechanicalEfficiency is explicitly supplied.",
                    normativeBasis: "01-ten-modules-spec.md §1 & AGENTS.md §2.1"
                )
            }

        case .detailed:
            if let shLine = input.suctionLineSuperheat {
                resolvedSuctionLineSH = shLine
            } else {
                resolvedSuctionLineSH = .zero
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit suctionLineSuperheat.",
                    parameter: "suctionLineSuperheat"
                )
            }
            if let dpS = input.suctionPressureDrop {
                resolvedSuctDP = dpS
            } else {
                resolvedSuctDP = .zero
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit suctionPressureDrop.",
                    parameter: "suctionPressureDrop"
                )
            }
            if let dpD = input.dischargePressureDrop {
                resolvedDischDP = dpD
            } else {
                resolvedDischDP = .zero
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit dischargePressureDrop.",
                    parameter: "dischargePressureDrop"
                )
            }
            if let etaIs = input.isentropicEfficiency {
                resolvedEtaIs = etaIs
            } else {
                do {
                    resolvedEtaIs = try Percentage(percent: 100.0)
                } catch {
                    resolvedEtaIs = (try? Percentage(percent: 100.0)) ?? resolvedEtaIsPlaceholder()
                }
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit isentropicEfficiency.",
                    parameter: "isentropicEfficiency"
                )
            }
        }

        if resolvedSuctionLineSH < .zero {
            trace.addBlocker(code: "M01_NEGATIVE_LINE_SH", message: "suctionLineSuperheat must be >= 0 ΔK.", parameter: "suctionLineSuperheat")
        }
        if resolvedSuctDP < .zero {
            trace.addBlocker(code: "M01_NEGATIVE_SUCT_DP", message: "suctionPressureDrop must be >= 0 Δbar.", parameter: "suctionPressureDrop")
        }
        if resolvedDischDP < .zero {
            trace.addBlocker(code: "M01_NEGATIVE_DISCH_DP", message: "dischargePressureDrop must be >= 0 Δbar.", parameter: "dischargePressureDrop")
        }
        if resolvedEtaIs.percent <= 0.0 {
            trace.addBlocker(code: "M01_INVALID_ETA_IS", message: "isentropicEfficiency must be > 0 %.", parameter: "isentropicEfficiency")
        }
        if let etaEl = input.electromechanicalEfficiency, etaEl.percent <= 0.0 {
            trace.addBlocker(code: "M01_INVALID_ETA_EL", message: "electromechanicalEfficiency must be > 0 %.", parameter: "electromechanicalEfficiency")
        }

        let evapRef: TemperatureReference
        switch input.evaporationSpec {
        case .temperature(let t, let ref):
            if let explicitRef = ref {
                evapRef = explicitRef
            } else if input.mode == .fast {
                evapRef = RatingStandard.en12900.defaultReference
                trace.addAssumption(
                    parameter: "evapTempReference",
                    value: evapRef.rawValue,
                    justification: "Fast Mode binds saturation temperature to dewPoint per EN 12900 / BITZER convention.",
                    normativeBasis: "EN 12900 / bitzer-hermann-notes.md §1"
                )
            } else {
                evapRef = .dewPoint
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit TemperatureReference for evaporation temperature.",
                    parameter: "evaporationSpec"
                )
            }
            trace.addInput("evaporationSpec", label: "Evaporating temp (\(evapRef.rawValue))", value: "\(t.value(in: .celsius)) °C")
        case .pressure(let p):
            evapRef = .dewPoint
            trace.addInput("evaporationSpec", label: "Evaporating pressure", value: "\(p.asAbsolute.value(in: .bar)) bar(a)")
        }

        let condRef: TemperatureReference
        switch input.condensationSpec {
        case .temperature(let t, let ref):
            if let explicitRef = ref {
                condRef = explicitRef
            } else if input.mode == .fast {
                condRef = RatingStandard.en12900.defaultReference
                trace.addAssumption(
                    parameter: "condTempReference",
                    value: condRef.rawValue,
                    justification: "Fast Mode binds condensing temperature to dewPoint per EN 12900 / BITZER convention.",
                    normativeBasis: "EN 12900 / bitzer-hermann-notes.md §1"
                )
            } else {
                condRef = .dewPoint
                trace.addBlocker(
                    code: "M01_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit TemperatureReference for condensation temperature.",
                    parameter: "condensationSpec"
                )
            }
            trace.addInput("condensationSpec", label: "Condensing temp (\(condRef.rawValue))", value: "\(t.value(in: .celsius)) °C")
        case .pressure(let p):
            condRef = .dewPoint
            trace.addInput("condensationSpec", label: "Condensing pressure", value: "\(p.asAbsolute.value(in: .bar)) bar(a)")
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        // 2. Execute thermodynamic calculations via ThermoProvider
        do {
            let evapSat: SaturationPair
            switch input.evaporationSpec {
            case .temperature(let t, _):
                evapSat = try thermo.saturationPressures(refrigerant: input.refrigerant, at: t, reference: evapRef)
            case .pressure(let p):
                evapSat = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: p.asAbsolute)
            }

            let condSat: SaturationPair
            switch input.condensationSpec {
            case .temperature(let t, _):
                condSat = try thermo.saturationPressures(refrigerant: input.refrigerant, at: t, reference: condRef)
            case .pressure(let p):
                condSat = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: p.asAbsolute)
            }

            guard condSat.pressure > evapSat.pressure else {
                trace.addBlocker(
                    code: "M01_INVALID_PRESSURE_ORDER",
                    message: "Condensing pressure (\(condSat.pressure.value(in: .bar)) bar(a)) must exceed evaporating pressure (\(evapSat.pressure.value(in: .bar)) bar(a))."
                )
                return trace.build(output: nil)
            }

            // Glide & superheat diagnostics
            let twoKelvin = try TemperatureDelta.kelvinDelta(2.0)
            let threeKelvin = try TemperatureDelta.kelvinDelta(3.0)
            if evapSat.glide > twoKelvin || condSat.glide > twoKelvin {
                trace.addWarning(
                    code: "M01_HIGH_GLIDE",
                    message: "Zeotropic glide (evap=\(evapSat.glide.value(in: .kelvinDelta)) ΔK, cond=\(condSat.glide.value(in: .kelvinDelta)) ΔK); verify heat exchanger temperature cross in M04."
                )
            }
            if input.usefulSuperheat < threeKelvin {
                trace.addWarning(
                    code: "M01_LOW_SUPERHEAT",
                    message: "Low useful superheat (\(input.usefulSuperheat.value(in: .kelvinDelta)) ΔK < 3 ΔK) risks liquid floodback.",
                    parameter: "usefulSuperheat"
                )
            }

            // Point 1: Evaporator outlet (superheat always from dewPoint)
            let p1 = evapSat.pressure
            let state1: ThermodynamicState
            if input.usefulSuperheat == .zero {
                state1 = try thermo.stateFromPQ(refrigerant: input.refrigerant, pressure: p1, quality: .saturatedVapor)
            } else {
                let t1 = try evapSat.dewTemp + input.usefulSuperheat
                state1 = try thermo.stateFromPT(refrigerant: input.refrigerant, pressure: p1, temperature: t1)
            }

            // Point 1a: Compressor suction (accounting for suction DP and non-useful suction line SH)
            let p1a = try p1 - resolvedSuctDP
            let state1a: ThermodynamicState
            if resolvedSuctDP == .zero && resolvedSuctionLineSH == .zero {
                state1a = state1
            } else {
                let t1a = try state1.temperature + resolvedSuctionLineSH
                state1a = try thermo.stateFromPT(refrigerant: input.refrigerant, pressure: p1a, temperature: t1a)
            }

            // Point 2s: Isentropic compression to P_cond + dischargeDP
            let p2 = try condSat.pressure + resolvedDischDP
            let state2s = try thermo.isentropicCompression(
                refrigerant: input.refrigerant,
                suctionState: state1a,
                dischargePressure: p2
            )

            // Point 2: Actual discharge enthalpy h2 = h1a + (h2s - h1a) / eta_is
            let lIsKJ = state2s.enthalpy.value(in: .kilojoulePerKg) - state1a.enthalpy.value(in: .kilojoulePerKg)
            let lActKJ = lIsKJ / resolvedEtaIs.fraction
            let h2 = try Enthalpy.kJPerKg(state1a.enthalpy.value(in: .kilojoulePerKg) + lActKJ)
            let state2 = try thermo.stateFromPH(refrigerant: input.refrigerant, pressure: p2, enthalpy: h2)

            let maxOilSafeTemp = try Temperature.celsius(120.0)
            if state2.temperature > maxOilSafeTemp {
                trace.addWarning(
                    code: "M01_HIGH_DISCHARGE_TEMP",
                    message: "Discharge temperature \(state2.temperature.value(in: .celsius)) °C exceeds 120 °C (oil thermal degradation risk)."
                )
            }

            // Point 3: Condenser outlet (subcooling always from bubblePoint)
            let state3: ThermodynamicState
            if input.subcooling == .zero {
                state3 = try thermo.stateFromPQ(refrigerant: input.refrigerant, pressure: condSat.pressure, quality: .saturatedLiquid)
            } else {
                let t3 = try condSat.bubbleTemp - input.subcooling
                state3 = try thermo.stateFromPT(refrigerant: input.refrigerant, pressure: condSat.pressure, temperature: t3)
            }

            // Point 4: Isenthalpic throttling h4 = h3 at P_evap
            let state4 = try thermo.stateFromPH(refrigerant: input.refrigerant, pressure: p1, enthalpy: state3.enthalpy)

            let q0Spec = state1.enthalpy - state4.enthalpy
            let lsSpec = state2s.enthalpy - state1a.enthalpy
            let lSpec = state2.enthalpy - state1a.enthalpy
            let qkSpec = state2.enthalpy - state3.enthalpy

            guard q0Spec.value(in: .kilojoulePerKg) > 0.0 else {
                trace.addBlocker(
                    code: "M01_NON_POSITIVE_Q0",
                    message: "Specific cooling capacity q0 <= 0 kJ/kg (invalid thermodynamic cycle conditions)."
                )
                return trace.build(output: nil)
            }
            guard lsSpec.value(in: .kilojoulePerKg) > 0.0 else {
                trace.addBlocker(
                    code: "M01_NON_POSITIVE_WORK",
                    message: "Specific isentropic compression work <= 0 kJ/kg."
                )
                return trace.build(output: nil)
            }

            let pr = try DimensionlessRatio(
                rawRatio: state2.pressure.value(in: .pascal) / state1a.pressure.value(in: .pascal)
            )
            let copTh = try COP(rawValue: q0Spec.value(in: .joulePerKg) / lsSpec.value(in: .joulePerKg))

            var massFlow: MassFlow? = nil
            var volumeFlow: VolumeFlow? = nil
            var condHeat: ThermalPower? = nil
            var isPower: MechanicalPower? = nil
            var shaftPower: MechanicalPower? = nil
            var elPower: ElectricalPower? = nil
            var copEff: COP? = nil

            if let targetQ0 = input.targetCoolingCapacity {
                let mKgS = targetQ0.value(in: .watt) / q0Spec.value(in: .joulePerKg)
                let mDot = try MassFlow.kgPerSecond(mKgS)
                let vDot = try VolumeFlow.m3PerSecond(mKgS / state1a.density.value(in: .kgPerCubicMeter))
                let qkDot = mDot * qkSpec
                let pIsW = mKgS * lsSpec.value(in: .joulePerKg)
                let pShaftW = mKgS * lSpec.value(in: .joulePerKg)
                let pIs = try MechanicalPower.watt(pIsW)
                let pShaft = try MechanicalPower.watt(pShaftW)

                massFlow = mDot
                volumeFlow = vDot
                condHeat = qkDot
                isPower = pIs
                shaftPower = pShaft

                if let etaEl = input.electromechanicalEfficiency {
                    let pEl = try ElectricalPower.watt(pShaftW / etaEl.fraction)
                    elPower = pEl
                    copEff = try targetQ0 / pEl
                }
            }

            trace.addStep(
                id: "M01_SATURATION",
                description: "Saturation bubble/dew points and glide",
                equation: "glide = T_dew(P) - T_bubble(P)",
                result: "Evap [\(evapSat.bubbleTemp.value(in: .celsius))..\(evapSat.dewTemp.value(in: .celsius)) °C], Cond [\(condSat.bubbleTemp.value(in: .celsius))..\(condSat.dewTemp.value(in: .celsius)) °C]"
            )
            trace.addStep(
                id: "M01_SPECIFIC_CYCLE",
                description: "Specific cooling capacity, compression work, and theoretical COP",
                equation: "q0 = h1 - h4; l = (h2s - h1a)/eta_is; COP_th = q0 / l_s",
                result: "q0=\(q0Spec.value(in: .kilojoulePerKg)) kJ/kg, l=\(lSpec.value(in: .kilojoulePerKg)) kJ/kg, COP_th=\(copTh.rawValue)"
            )

            let output = M01CycleOutput(
                refrigerant: input.refrigerant,
                referenceUsedForEvap: evapRef,
                referenceUsedForCond: condRef,
                evapSaturation: evapSat,
                condSaturation: condSat,
                evaporatorOutletState: state1,
                compressorSuctionState: state1a,
                isentropicDischargeState: state2s,
                actualDischargeState: state2,
                condenserOutletState: state3,
                evaporatorInletState: state4,
                specificCoolingCapacity: q0Spec,
                specificIsentropicWork: lsSpec,
                specificActualWork: lSpec,
                specificHeatRejection: qkSpec,
                pressureRatio: pr,
                massFlow: massFlow,
                suctionVolumeFlow: volumeFlow,
                condenserHeatRejection: condHeat,
                isentropicCompressionPower: isPower,
                shaftPower: shaftPower,
                electricalPowerInput: elPower,
                copTheoretical: copTh,
                copEffective: copEff
            )
            return trace.build(output: output)
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M01_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M01_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func resolvedEtaIsPlaceholder() -> Percentage {
        // Only reached when a blocker is already recorded before early return.
        do { return try Percentage(percent: 100.0) } catch { preconditionFailure("\(error)") }
    }
}
