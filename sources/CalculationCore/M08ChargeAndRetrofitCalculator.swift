import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Domain Enums & Input Types

public enum M08OilType: String, Sendable, Hashable, Codable, CaseIterable {
    case poe = "POE"
    case mineral = "MO"
    case alkylbenzene = "AB"
    case pve = "PVE"
    case pao = "PAO"
    case pag = "PAG"
}

public enum M08PipingMaterial: String, Sendable, Hashable, Codable, CaseIterable {
    case copper
    case steel
    case stainlessSteel = "stainless_steel"
}

public enum M08OccupancyCategory: String, Sendable, Hashable, Codable, CaseIterable {
    case categoryA = "A"
    case categoryB = "B"
    case categoryC = "C"
}

public enum M08InstallationLocation: String, Sendable, Hashable, Codable, CaseIterable {
    case occupiedSpace = "occupied_space"
    case machineryRoom = "machinery_room"
}

public enum M08SafetyComplianceStatus: String, Sendable, Hashable, Codable {
    case ok
    case requiresMitigation = "requires_mitigation"
    case prohibited
}

/// Verified safety and GWP thresholds loaded from `data/verified/` (AGENTS.md §2.1, §2.6).
/// Hardcoded unverified LFL/ATEL/GWP constants are strictly prohibited.
public struct M08VerifiedSafetyThresholds: Sendable, Hashable, Codable {
    /// Practical limit or ATEL/ODL concentration (`kg/m³`) per GOST EN 378-1 (required for A1 / B2L).
    public let practicalLimitOrATEL: Density?
    /// Lower Flammability Limit (`kg/m³`) per GOST EN 378-1 (required for A2L / A3).
    public let lfl: Density?
    /// Verified 100-year Global Warming Potential (dimensionless, e.g. IPCC AR5/AR6).
    public let gwp100: DimensionlessRatio?
    /// Mandatory source provenance for the thresholds.
    public let source: SourceCitation

    public init(
        practicalLimitOrATEL: Density? = nil,
        lfl: Density? = nil,
        gwp100: DimensionlessRatio? = nil,
        source: SourceCitation
    ) {
        self.practicalLimitOrATEL = practicalLimitOrATEL
        self.lfl = lfl
        self.gwp100 = gwp100
        self.source = source
    }
}

/// Liquid fill fractions for system components used in refrigerant charge estimation.
public struct M08FillFractionSpec: Sendable, Hashable, Codable {
    public let evaporatorLiquidFraction: Percentage
    public let condenserLiquidFraction: Percentage
    public let receiverLiquidFraction: Percentage
    public let liquidLineLiquidFraction: Percentage
    public let suctionLineLiquidFraction: Percentage

    public init(
        evaporatorLiquidFraction: Percentage,
        condenserLiquidFraction: Percentage,
        receiverLiquidFraction: Percentage,
        liquidLineLiquidFraction: Percentage,
        suctionLineLiquidFraction: Percentage
    ) {
        self.evaporatorLiquidFraction = evaporatorLiquidFraction
        self.condenserLiquidFraction = condenserLiquidFraction
        self.receiverLiquidFraction = receiverLiquidFraction
        self.liquidLineLiquidFraction = liquidLineLiquidFraction
        self.suctionLineLiquidFraction = suctionLineLiquidFraction
    }

    public static func standardDX(
        evaporatorLiquidFraction: Percentage,
        condenserLiquidFraction: Percentage,
        receiverLiquidFraction: Percentage
    ) throws -> M08FillFractionSpec {
        M08FillFractionSpec(
            evaporatorLiquidFraction: evaporatorLiquidFraction,
            condenserLiquidFraction: condenserLiquidFraction,
            receiverLiquidFraction: receiverLiquidFraction,
            liquidLineLiquidFraction: try Percentage(percent: 100.0),
            suctionLineLiquidFraction: try Percentage(percent: 0.0)
        )
    }
}

public struct M08RoomSafetyCheckInput: Sendable, Hashable, Codable {
    public let roomVolume: Volume
    public let roomFloorArea: Area?
    public let occupancyCategory: M08OccupancyCategory
    public let installationLocation: M08InstallationLocation
    public let verifiedThresholds: M08VerifiedSafetyThresholds?
    public let mitigationMeasuresProvided: Bool
    public let releaseHeight: Length?

    public init(
        roomVolume: Volume,
        roomFloorArea: Area? = nil,
        occupancyCategory: M08OccupancyCategory = .categoryA,
        installationLocation: M08InstallationLocation = .occupiedSpace,
        verifiedThresholds: M08VerifiedSafetyThresholds? = nil,
        mitigationMeasuresProvided: Bool = false,
        releaseHeight: Length? = nil
    ) {
        self.roomVolume = roomVolume
        self.roomFloorArea = roomFloorArea
        self.occupancyCategory = occupancyCategory
        self.installationLocation = installationLocation
        self.verifiedThresholds = verifiedThresholds
        self.mitigationMeasuresProvided = mitigationMeasuresProvided
        self.releaseHeight = releaseHeight
    }
}

public struct M08ChargeSpec: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let evapTempReference: TemperatureReference?
    public let condTempReference: TemperatureReference?
    public let usefulSuperheat: TemperatureDelta
    public let subcooling: TemperatureDelta
    public let evaporatorVolume: Volume
    public let condenserVolume: Volume
    public let receiverVolume: Volume
    public let liquidLineVolume: Volume
    public let suctionLineVolume: Volume
    public let fillFractions: M08FillFractionSpec?
    public let roomSafetyCheck: M08RoomSafetyCheckInput?
    public let gwp100: DimensionlessRatio?
    public let gwpSource: SourceCitation?

    public init(
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        evapTempReference: TemperatureReference? = nil,
        condTempReference: TemperatureReference? = nil,
        usefulSuperheat: TemperatureDelta,
        subcooling: TemperatureDelta,
        evaporatorVolume: Volume,
        condenserVolume: Volume,
        receiverVolume: Volume,
        liquidLineVolume: Volume,
        suctionLineVolume: Volume,
        fillFractions: M08FillFractionSpec? = nil,
        roomSafetyCheck: M08RoomSafetyCheckInput? = nil,
        gwp100: DimensionlessRatio? = nil,
        gwpSource: SourceCitation? = nil
    ) {
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.evapTempReference = evapTempReference
        self.condTempReference = condTempReference
        self.usefulSuperheat = usefulSuperheat
        self.subcooling = subcooling
        self.evaporatorVolume = evaporatorVolume
        self.condenserVolume = condenserVolume
        self.receiverVolume = receiverVolume
        self.liquidLineVolume = liquidLineVolume
        self.suctionLineVolume = suctionLineVolume
        self.fillFractions = fillFractions
        self.roomSafetyCheck = roomSafetyCheck
        self.gwp100 = gwp100
        self.gwpSource = gwpSource
    }
}

public struct M08RetrofitSpec: Sendable, Hashable, Codable {
    public let baselineRefrigerant: Refrigerant
    public let candidateRefrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let evapTempReference: TemperatureReference?
    public let condTempReference: TemperatureReference?
    public let usefulSuperheat: TemperatureDelta
    public let subcooling: TemperatureDelta
    public let isentropicEfficiency: Percentage?
    public let motorEfficiency: Percentage?
    public let targetCoolingCapacity: ThermalPower?
    public let baselineOil: M08OilType
    public let candidateOil: M08OilType
    public let pipingMaterial: M08PipingMaterial

    public init(
        baselineRefrigerant: Refrigerant,
        candidateRefrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        evapTempReference: TemperatureReference? = nil,
        condTempReference: TemperatureReference? = nil,
        usefulSuperheat: TemperatureDelta,
        subcooling: TemperatureDelta,
        isentropicEfficiency: Percentage? = nil,
        motorEfficiency: Percentage? = nil,
        targetCoolingCapacity: ThermalPower? = nil,
        baselineOil: M08OilType,
        candidateOil: M08OilType,
        pipingMaterial: M08PipingMaterial = .copper
    ) {
        self.baselineRefrigerant = baselineRefrigerant
        self.candidateRefrigerant = candidateRefrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.evapTempReference = evapTempReference
        self.condTempReference = condTempReference
        self.usefulSuperheat = usefulSuperheat
        self.subcooling = subcooling
        self.isentropicEfficiency = isentropicEfficiency
        self.motorEfficiency = motorEfficiency
        self.targetCoolingCapacity = targetCoolingCapacity
        self.baselineOil = baselineOil
        self.candidateOil = candidateOil
        self.pipingMaterial = pipingMaterial
    }
}

public struct M08Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let chargeSpec: M08ChargeSpec?
    public let retrofitSpec: M08RetrofitSpec?

    public init(
        mode: CalculationMode,
        chargeSpec: M08ChargeSpec? = nil,
        retrofitSpec: M08RetrofitSpec? = nil
    ) {
        self.mode = mode
        self.chargeSpec = chargeSpec
        self.retrofitSpec = retrofitSpec
    }
}

// MARK: - Output Types

public struct M08ComponentCharge: Sendable, Hashable, Codable {
    public let component: String
    public let internalVolume: Volume
    public let liquidFillFraction: Percentage
    public let liquidMass: Mass
    public let vaporMass: Mass
    public let totalMass: Mass

    public init(
        component: String,
        internalVolume: Volume,
        liquidFillFraction: Percentage,
        liquidMass: Mass,
        vaporMass: Mass,
        totalMass: Mass
    ) {
        self.component = component
        self.internalVolume = internalVolume
        self.liquidFillFraction = liquidFillFraction
        self.liquidMass = liquidMass
        self.vaporMass = vaporMass
        self.totalMass = totalMass
    }
}

public struct M08ChargeOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let safetyClass: ASHRAESafetyClass
    public let componentCharges: [M08ComponentCharge]
    public let totalCharge: Mass
    public let co2EquivalentMass: Mass?
    public let maxAllowedCharge: Mass?
    public let safetyStatus: M08SafetyComplianceStatus?

    public init(
        refrigerant: Refrigerant,
        safetyClass: ASHRAESafetyClass,
        componentCharges: [M08ComponentCharge],
        totalCharge: Mass,
        co2EquivalentMass: Mass?,
        maxAllowedCharge: Mass?,
        safetyStatus: M08SafetyComplianceStatus?
    ) {
        self.refrigerant = refrigerant
        self.safetyClass = safetyClass
        self.componentCharges = componentCharges
        self.totalCharge = totalCharge
        self.co2EquivalentMass = co2EquivalentMass
        self.maxAllowedCharge = maxAllowedCharge
        self.safetyStatus = safetyStatus
    }
}

public struct M08RetrofitOutput: Sendable, Hashable, Codable {
    public let baselineRefrigerant: Refrigerant
    public let candidateRefrigerant: Refrigerant
    public let baselineCycle: M01CycleOutput
    public let candidateCycle: M01CycleOutput
    /// Relative change `(candidateVolumetricQ0 - baselineVolumetricQ0) / baselineVolumetricQ0` at fixed suction volume flow.
    public let volumetricCapacityChangeFraction: DimensionlessRatio
    /// Relative change `(candidateMassFlow - baselineMassFlow) / baselineMassFlow` at equal cooling capacity (when capacity given).
    public let massFlowChangeFraction: DimensionlessRatio?
    /// Relative change `(candidateCOP - baselineCOP) / baselineCOP`.
    public let copChangeFraction: DimensionlessRatio
    /// Relative change `(candidatePower - baselinePower) / baselinePower` at equal cooling capacity (when capacity given).
    public let powerChangeFraction: DimensionlessRatio?
    public let evapPressureDelta: PressureDelta
    public let condPressureDelta: PressureDelta
    public let dischargeTempDelta: TemperatureDelta
    public let baselineEvapGlide: TemperatureDelta
    public let candidateEvapGlide: TemperatureDelta
    public let evapGlideDelta: TemperatureDelta
    public let oilCompatible: Bool
    public let copperCompatible: Bool

    public init(
        baselineRefrigerant: Refrigerant,
        candidateRefrigerant: Refrigerant,
        baselineCycle: M01CycleOutput,
        candidateCycle: M01CycleOutput,
        volumetricCapacityChangeFraction: DimensionlessRatio,
        massFlowChangeFraction: DimensionlessRatio?,
        copChangeFraction: DimensionlessRatio,
        powerChangeFraction: DimensionlessRatio?,
        evapPressureDelta: PressureDelta,
        condPressureDelta: PressureDelta,
        dischargeTempDelta: TemperatureDelta,
        baselineEvapGlide: TemperatureDelta,
        candidateEvapGlide: TemperatureDelta,
        evapGlideDelta: TemperatureDelta,
        oilCompatible: Bool,
        copperCompatible: Bool
    ) {
        self.baselineRefrigerant = baselineRefrigerant
        self.candidateRefrigerant = candidateRefrigerant
        self.baselineCycle = baselineCycle
        self.candidateCycle = candidateCycle
        self.volumetricCapacityChangeFraction = volumetricCapacityChangeFraction
        self.massFlowChangeFraction = massFlowChangeFraction
        self.copChangeFraction = copChangeFraction
        self.powerChangeFraction = powerChangeFraction
        self.evapPressureDelta = evapPressureDelta
        self.condPressureDelta = condPressureDelta
        self.dischargeTempDelta = dischargeTempDelta
        self.baselineEvapGlide = baselineEvapGlide
        self.candidateEvapGlide = candidateEvapGlide
        self.evapGlideDelta = evapGlideDelta
        self.oilCompatible = oilCompatible
        self.copperCompatible = copperCompatible
    }
}

public struct M08Output: Sendable, Hashable, Codable {
    public let charge: M08ChargeOutput?
    public let retrofit: M08RetrofitOutput?

    public init(charge: M08ChargeOutput?, retrofit: M08RetrofitOutput?) {
        self.charge = charge
        self.retrofit = retrofit
    }
}

// MARK: - Calculator

/// `M08` Refrigerant Charge, EN 378-1 Safety Limits & Retrofit Analyzer.
/// Strictly prohibits hidden refrigerant substitution and hardcoded unverified LFL/ATEL/GWP limits (AGENTS.md §2.1, §2.2, §2.6).
public enum M08ChargeAndRetrofitCalculator {
    public static func calculate(
        input: M08Input,
        thermo: any ThermoProvider
    ) -> CalculationResult<M08Output> {
        var trace = TraceBuilder(
            moduleId: .m08,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addSource(
            SourceCitation(
                sourceId: "gost-en-378-1-charge",
                documentCode: "GOST EN 378-1 / EN 378-1",
                sectionOrPage: "Charge estimation, refrigerant safety classes & Annex C limits"
            )
        )

        guard input.chargeSpec != nil || input.retrofitSpec != nil else {
            trace.addBlocker(
                code: "M08_EMPTY_INPUT",
                message: "M08 requires at least one of chargeSpec or retrofitSpec."
            )
            return trace.build(output: nil)
        }

        var chargeOutput: M08ChargeOutput?
        if let chargeSpec = input.chargeSpec {
            chargeOutput = evaluateCharge(spec: chargeSpec, mode: input.mode, thermo: thermo, trace: &trace)
        }

        var retrofitOutput: M08RetrofitOutput?
        if let retrofitSpec = input.retrofitSpec {
            retrofitOutput = evaluateRetrofit(spec: retrofitSpec, mode: input.mode, thermo: thermo, trace: &trace)
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        return trace.build(output: M08Output(charge: chargeOutput, retrofit: retrofitOutput))
    }

    // MARK: - Branch 1: Charge & EN 378 Safety

    private static func evaluateCharge(
        spec: M08ChargeSpec,
        mode: CalculationMode,
        thermo: any ThermoProvider,
        trace: inout TraceBuilder
    ) -> M08ChargeOutput? {
        trace.addInput("charge.refrigerant", label: "Charge refrigerant", value: "\(spec.refrigerant.rawValue) (\(spec.refrigerant.ashraeSafetyClass.rawValue))")
        trace.addInput("charge.evaporatingTemp", label: "Evaporating temp", value: "\(spec.evaporatingTemp.value(in: .celsius)) °C")
        trace.addInput("charge.condensingTemp", label: "Condensing temp", value: "\(spec.condensingTemp.value(in: .celsius)) °C")

        if spec.usefulSuperheat < .zero {
            trace.addBlocker(code: "M08_NEGATIVE_SUPERHEAT", message: "Useful superheat must be >= 0 ΔK.", parameter: "usefulSuperheat")
        }
        if spec.subcooling < .zero {
            trace.addBlocker(code: "M08_NEGATIVE_SUBCOOLING", message: "Subcooling must be >= 0 ΔK.", parameter: "subcooling")
        }

        let evapRef: TemperatureReference
        if let ref = spec.evapTempReference {
            evapRef = ref
        } else if mode == .fast {
            evapRef = .dewPoint
            trace.addAssumption(
                parameter: "charge.evapTempReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "Fast Mode binds evaporating temperature to dewPoint (EN 12900).",
                normativeBasis: "01-ten-modules-spec.md §8 / EN 12900"
            )
        } else {
            evapRef = .dewPoint
            trace.addBlocker(code: "M08_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit evapTempReference.", parameter: "evapTempReference")
        }

        let condRef: TemperatureReference
        if let ref = spec.condTempReference {
            condRef = ref
        } else if mode == .fast {
            condRef = .dewPoint
            trace.addAssumption(
                parameter: "charge.condTempReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "Fast Mode binds condensing temperature to dewPoint (EN 12900).",
                normativeBasis: "01-ten-modules-spec.md §8 / EN 12900"
            )
        } else {
            condRef = .dewPoint
            trace.addBlocker(code: "M08_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit condTempReference.", parameter: "condTempReference")
        }

        let resolvedFills: M08FillFractionSpec
        if let explicitFills = spec.fillFractions {
            resolvedFills = explicitFills
        } else if mode == .fast {
            do {
                resolvedFills = M08FillFractionSpec(
                    evaporatorLiquidFraction: try Percentage(percent: 35.0),
                    condenserLiquidFraction: try Percentage(percent: 25.0),
                    receiverLiquidFraction: try Percentage(percent: 50.0),
                    liquidLineLiquidFraction: try Percentage(percent: 100.0),
                    suctionLineLiquidFraction: try Percentage(percent: 0.0)
                )
            } catch {
                trace.addBlocker(code: "M08_UNIT_ERROR", message: error.localizedDescription)
                return nil
            }
            trace.addAssumption(
                parameter: "charge.fillFractions",
                value: "evap=35% liq, cond=25% liq, receiver=50% liq, liquidLine=100%, suctionLine=0%",
                justification: "Standard engineering two-phase void/fill fractions in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §8"
            )
        } else {
            trace.addBlocker(
                code: "M08_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit component liquid fillFractions (void fraction model).",
                parameter: "fillFractions"
            )
            return nil
        }

        if let roomCheck = spec.roomSafetyCheck {
            if roomCheck.roomVolume.value(in: .cubicMeter) <= 0.0 {
                trace.addBlocker(
                    code: "M08_INVALID_ROOM_VOLUME",
                    message: "Room volume must be > 0 m³ for EN 378-1 charge safety check.",
                    parameter: "roomVolume"
                )
            }
            if let floorArea = roomCheck.roomFloorArea, floorArea.value(in: .squareMeter) <= 0.0 {
                trace.addBlocker(
                    code: "M08_INVALID_ROOM_FLOOR_AREA",
                    message: "Room floor area must be > 0 m² for EN 378-1 Annex C charge safety check.",
                    parameter: "roomFloorArea"
                )
            }
            if let h = roomCheck.releaseHeight, h.value(in: .meter) <= 0.0 {
                trace.addBlocker(
                    code: "M08_INVALID_RELEASE_HEIGHT",
                    message: "Release height must be > 0 m for EN 378-1 Annex C charge safety check.",
                    parameter: "releaseHeight"
                )
            }
            if mode == .detailed,
               roomCheck.installationLocation == .occupiedSpace,
               (spec.refrigerant.ashraeSafetyClass == .a2l || spec.refrigerant.ashraeSafetyClass == .a3)
            {
                if roomCheck.releaseHeight == nil {
                    trace.addBlocker(
                        code: "M08_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires releaseHeight for occupied-space EN 378-1 A2L/A3 charge limit verification.",
                        parameter: "releaseHeight"
                    )
                }
                if roomCheck.roomFloorArea == nil {
                    trace.addBlocker(
                        code: "M08_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires roomFloorArea for occupied-space EN 378-1 Annex C A2L/A3 charge limit verification.",
                        parameter: "roomFloorArea"
                    )
                }
            }
        }

        if !trace.blockers.isEmpty {
            return nil
        }

        do {
            let evapSat = try thermo.saturationPressures(refrigerant: spec.refrigerant, at: spec.evaporatingTemp, reference: evapRef)
            let condSat = try thermo.saturationPressures(refrigerant: spec.refrigerant, at: spec.condensingTemp, reference: condRef)

            guard condSat.pressure > evapSat.pressure else {
                trace.addBlocker(
                    code: "M08_INVALID_PRESSURE_ORDER",
                    message: "Condensing pressure must exceed evaporating pressure for refrigerant charge calculation."
                )
                return nil
            }

            let evapLiq = try thermo.stateFromPQ(refrigerant: spec.refrigerant, pressure: evapSat.pressure, quality: .saturatedLiquid)
            let evapVap = try thermo.stateFromPQ(refrigerant: spec.refrigerant, pressure: evapSat.pressure, quality: .saturatedVapor)
            let condLiq = try thermo.stateFromPQ(refrigerant: spec.refrigerant, pressure: condSat.pressure, quality: .saturatedLiquid)
            let condVap = try thermo.stateFromPQ(refrigerant: spec.refrigerant, pressure: condSat.pressure, quality: .saturatedVapor)

            let subcooledLiq = try thermo.subcooledLiquidState(
                refrigerant: spec.refrigerant,
                condensingTemp: spec.condensingTemp,
                reference: condRef,
                subcooling: spec.subcooling
            )
            let suctionVap = try thermo.suctionVaporState(
                refrigerant: spec.refrigerant,
                evaporatingTemp: spec.evaporatingTemp,
                reference: evapRef,
                superheat: spec.usefulSuperheat
            )

            let componentsSpec: [(String, Volume, Percentage, Density, Density)] = [
                ("Evaporator", spec.evaporatorVolume, resolvedFills.evaporatorLiquidFraction, evapLiq.density, evapVap.density),
                ("Condenser", spec.condenserVolume, resolvedFills.condenserLiquidFraction, condLiq.density, condVap.density),
                ("Liquid Receiver", spec.receiverVolume, resolvedFills.receiverLiquidFraction, subcooledLiq.density, condVap.density),
                ("Liquid Line", spec.liquidLineVolume, resolvedFills.liquidLineLiquidFraction, subcooledLiq.density, condVap.density),
                ("Suction Line", spec.suctionLineVolume, resolvedFills.suctionLineLiquidFraction, evapLiq.density, suctionVap.density)
            ]

            var componentCharges: [M08ComponentCharge] = []
            var totalKg = 0.0

            for (name, vol, liqPct, rhoLiq, rhoVap) in componentsSpec {
                let volM3 = vol.value(in: .cubicMeter)
                let fLiq = liqPct.fraction
                let fVap = 1.0 - fLiq
                let mLiqKg = volM3 * fLiq * rhoLiq.value(in: .kgPerCubicMeter)
                let mVapKg = volM3 * fVap * rhoVap.value(in: .kgPerCubicMeter)
                let mTotalKg = mLiqKg + mVapKg
                totalKg += mTotalKg

                componentCharges.append(
                    M08ComponentCharge(
                        component: name,
                        internalVolume: vol,
                        liquidFillFraction: liqPct,
                        liquidMass: try Mass.kg(mLiqKg),
                        vaporMass: try Mass.kg(mVapKg),
                        totalMass: try Mass.kg(mTotalKg)
                    )
                )
            }

            if totalKg <= 0.0 {
                trace.addWarning(
                    code: "M08_ZERO_SYSTEM_VOLUME",
                    message: "All component internal volumes are zero; total refrigerant charge is 0 kg."
                )
            }

            let totalMass = try Mass.kg(totalKg)
            trace.addStep(
                id: "M08-01",
                description: "Component-wise liquid/vapor refrigerant mass integration",
                equation: "m_total = sum(V_i * (phi_liq,i * rho_liq,i + (1 - phi_liq,i) * rho_vap,i))",
                result: "\(String(format: "%.3f", totalKg)) kg",
                sourceRef: "GOST EN 378-1"
            )

            // GWP CO2-equivalent if verified GWP is provided (never hardcoded)
            let resolvedGWP = spec.gwp100 ?? spec.roomSafetyCheck?.verifiedThresholds?.gwp100
            let resolvedGWPSource = spec.gwpSource ?? spec.roomSafetyCheck?.verifiedThresholds?.source
            let co2EqMass: Mass?
            if let gwp = resolvedGWP {
                guard let gwpSrc = resolvedGWPSource else {
                    trace.addBlocker(
                        code: "M08_MISSING_GWP_SOURCE",
                        message: "gwp100 requires an explicit SourceCitation (AGENTS.md §2.6).",
                        parameter: "gwpSource"
                    )
                    return nil
                }
                trace.addSource(gwpSrc)
                co2EqMass = try Mass.kg(totalKg * gwp.rawRatio)
            } else {
                co2EqMass = nil
            }

            // Room safety check (EN 378-1)
            var maxAllowedMass: Mass?
            var safetyStatus: M08SafetyComplianceStatus?

            if let roomCheck = spec.roomSafetyCheck {
                guard let thresholds = roomCheck.verifiedThresholds else {
                    trace.addBlocker(
                        code: "M08_MISSING_VERIFIED_SAFETY_DATA",
                        message: "Verified EN 378-1 safety thresholds (LFL/ATEL/Practical Limit with SourceCitation) from data/verified/ are required; unverified safety constants are prohibited.",
                        parameter: "verifiedThresholds"
                    )
                    return nil
                }

                trace.addSource(thresholds.source)
                let roomM3 = roomCheck.roomVolume.value(in: .cubicMeter)
                let safetyClass = spec.refrigerant.ashraeSafetyClass

                if roomCheck.installationLocation == .machineryRoom {
                    // Machinery rooms follow EN 378-3 mechanical ventilation & leak detection rules rather than occupied-space QLMV.
                    let limitConc = thresholds.practicalLimitOrATEL ?? thresholds.lfl
                    if let c = limitConc {
                        maxAllowedMass = try Mass.kg(c.value(in: .kgPerCubicMeter) * roomM3)
                    }
                    safetyStatus = roomCheck.mitigationMeasuresProvided ? .ok : .requiresMitigation
                    if !roomCheck.mitigationMeasuresProvided {
                        trace.addWarning(
                            code: "M08_MACHINERY_ROOM_MITIGATION",
                            message: "Machinery room installation requires verified EN 378-3 ventilation and leak detection."
                        )
                    }
                } else {
                    let maxKg: Double
                    switch safetyClass {
                    case .a1:
                        guard let pl = thresholds.practicalLimitOrATEL else {
                            trace.addBlocker(
                                code: "M08_MISSING_VERIFIED_SAFETY_DATA",
                                message: "Missing verified Practical Limit / ATEL (kg/m³) for A1 refrigerant \(spec.refrigerant.rawValue).",
                                parameter: "practicalLimitOrATEL"
                            )
                            return nil
                        }
                        maxKg = pl.value(in: .kgPerCubicMeter) * roomM3
                        trace.addStep(
                            id: "M08-02",
                            description: "EN 378-1 A1 occupied-space charge limit",
                            equation: "m_max = PracticalLimit * V_room",
                            result: "\(String(format: "%.3f", maxKg)) kg",
                            sourceRef: thresholds.source.documentCode
                        )

                    case .b2l:
                        guard let atel = thresholds.practicalLimitOrATEL else {
                            trace.addBlocker(
                                code: "M08_MISSING_VERIFIED_SAFETY_DATA",
                                message: "Missing verified ATEL/ODL or Practical Limit (kg/m³) for B2L refrigerant \(spec.refrigerant.rawValue).",
                                parameter: "practicalLimitOrATEL"
                            )
                            return nil
                        }
                        maxKg = atel.value(in: .kgPerCubicMeter) * roomM3
                        trace.addWarning(
                            code: "M08_B2L_OCCUPIED_SPACE_RESTRICTION",
                            message: "R717 (B2L) in occupied spaces is tightly restricted under GOST EN 378-1; verify toxicity/access category."
                        )
                        trace.addStep(
                            id: "M08-02",
                            description: "EN 378-1 B2L toxicity/practical charge limit",
                            equation: "m_max = ATEL * V_room",
                            result: "\(String(format: "%.3f", maxKg)) kg",
                            sourceRef: thresholds.source.documentCode
                        )

                    case .a2l, .a3:
                        guard let lfl = thresholds.lfl else {
                            trace.addBlocker(
                                code: "M08_MISSING_VERIFIED_SAFETY_DATA",
                                message: "Missing verified LFL (kg/m³) for flammable \(safetyClass.rawValue) refrigerant \(spec.refrigerant.rawValue).",
                                parameter: "lfl"
                            )
                            return nil
                        }
                        let lflKgM3 = lfl.value(in: .kgPerCubicMeter)
                        if mode == .detailed, let h = roomCheck.releaseHeight, let floorArea = roomCheck.roomFloorArea {
                            // EN 378-1 Annex C equation C.1: m_max = 2.5 * LFL^(5/4) * h0 * sqrt(A_floor)
                            let hM = max(0.6, h.value(in: .meter))
                            let areaM2 = floorArea.value(in: .squareMeter)
                            let mAnnexC = 2.5 * pow(lflKgM3, 1.25) * hM * sqrt(areaM2)
                            let capFactor = (safetyClass == .a3) ? 0.20 * lflKgM3 * roomM3 : mAnnexC
                            maxKg = min(mAnnexC, capFactor)
                            trace.addStep(
                                id: "M08-02",
                                description: "EN 378-1 Annex C flammable refrigerant limit",
                                equation: "m_max = min(2.5 * LFL^(5/4) * h0 * sqrt(A_floor), cap)",
                                result: "\(String(format: "%.3f", maxKg)) kg",
                                sourceRef: thresholds.source.documentCode
                            )
                        } else {
                            // Standard EN 378-1 direct 20% LFL volumetric limit when no height/mitigation curve is used.
                            maxKg = 0.20 * lflKgM3 * roomM3
                            trace.addAssumption(
                                parameter: "roomSafetyCheck.flammabilityLimitFactor",
                                value: "0.20 × LFL × V_room",
                                justification: "Fast Mode applies standard 20% LFL occupied-space direct limit.",
                                normativeBasis: "GOST EN 378-1 §C.1 / 01-ten-modules-spec.md §8"
                            )
                            trace.addStep(
                                id: "M08-02",
                                description: "EN 378-1 \(safetyClass.rawValue) occupied-space 20% LFL limit",
                                equation: "m_max = 0.20 * LFL * V_room",
                                result: "\(String(format: "%.3f", maxKg)) kg",
                                sourceRef: thresholds.source.documentCode
                            )
                        }
                    }

                    maxAllowedMass = try Mass.kg(maxKg)

                    if totalKg > maxKg {
                        if safetyClass == .a3 || safetyClass == .a2l || safetyClass == .b2l || !roomCheck.mitigationMeasuresProvided {
                            safetyStatus = .prohibited
                            trace.addBlocker(
                                code: "M08_EN378_CHARGE_LIMIT_EXCEEDED",
                                message: "Refrigerant charge \(String(format: "%.2f", totalKg)) kg exceeds EN 378-1 limit \(String(format: "%.2f", maxKg)) kg for \(spec.refrigerant.rawValue) (\(safetyClass.rawValue)) in \(String(format: "%.1f", roomM3)) m³ occupied room.",
                                parameter: "totalCharge"
                            )
                            return nil
                        } else {
                            safetyStatus = .requiresMitigation
                            trace.addWarning(
                                code: "M08_EN378_MITIGATION_REQUIRED",
                                message: "A1 charge \(String(format: "%.2f", totalKg)) kg exceeds unmitigated practical limit \(String(format: "%.2f", maxKg)) kg; mitigation measures must remain active."
                            )
                        }
                    } else {
                        safetyStatus = .ok
                    }
                }
            }

            return M08ChargeOutput(
                refrigerant: spec.refrigerant,
                safetyClass: spec.refrigerant.ashraeSafetyClass,
                componentCharges: componentCharges,
                totalCharge: totalMass,
                co2EquivalentMass: co2EqMass,
                maxAllowedCharge: maxAllowedMass,
                safetyStatus: safetyStatus
            )
        } catch let err as ThermoError {
            trace.addBlocker(code: "M08_THERMO_ERROR", message: err.localizedDescription)
            return nil
        } catch let err as UnitError {
            trace.addBlocker(code: "M08_UNIT_ERROR", message: err.localizedDescription)
            return nil
        } catch {
            trace.addBlocker(code: "M08_UNEXPECTED_ERROR", message: error.localizedDescription)
            return nil
        }
    }

    // MARK: - Branch 2: Retrofit Comparison

    private static func evaluateRetrofit(
        spec: M08RetrofitSpec,
        mode: CalculationMode,
        thermo: any ThermoProvider,
        trace: inout TraceBuilder
    ) -> M08RetrofitOutput? {
        trace.addInput("retrofit.baseline", label: "Baseline refrigerant", value: "\(spec.baselineRefrigerant.rawValue) (\(spec.baselineOil.rawValue))")
        trace.addInput("retrofit.candidate", label: "Candidate refrigerant", value: "\(spec.candidateRefrigerant.rawValue) (\(spec.candidateOil.rawValue))")
        trace.addInput("retrofit.pipingMaterial", label: "Piping material", value: spec.pipingMaterial.rawValue)

        let copperCompatible = spec.pipingMaterial != .copper
            || (spec.baselineRefrigerant.isCopperCompatible && spec.candidateRefrigerant.isCopperCompatible)
        if !copperCompatible {
            trace.addBlocker(
                code: "M08_COPPER_AMMONIA_INCOMPATIBLE",
                message: "Ammonia (R717) is chemically incompatible with copper piping.",
                parameter: "pipingMaterial"
            )
        }

        let baseOilOk = isOilCompatible(oil: spec.baselineOil, refrigerant: spec.baselineRefrigerant)
        let candOilOk = isOilCompatible(oil: spec.candidateOil, refrigerant: spec.candidateRefrigerant)
        if !baseOilOk {
            trace.addBlocker(
                code: "M08_INCOMPATIBLE_OIL",
                message: "Baseline oil \(spec.baselineOil.rawValue) is incompatible with \(spec.baselineRefrigerant.rawValue).",
                parameter: "baselineOil"
            )
        }
        if !candOilOk {
            trace.addBlocker(
                code: "M08_INCOMPATIBLE_OIL",
                message: "Candidate oil \(spec.candidateOil.rawValue) is incompatible with \(spec.candidateRefrigerant.rawValue).",
                parameter: "candidateOil"
            )
        }

        if spec.baselineRefrigerant == spec.candidateRefrigerant {
            trace.addWarning(
                code: "M08_IDENTICAL_RETROFIT_REFRIGERANT",
                message: "Baseline and candidate refrigerants are identical (\(spec.baselineRefrigerant.rawValue)); deltas are zero."
            )
        } else {
            if spec.baselineOil != spec.candidateOil {
                trace.addWarning(
                    code: "M08_OIL_CHANGE_FLUSH_REQUIRED",
                    message: "Retrofit oil change \(spec.baselineOil.rawValue) -> \(spec.candidateOil.rawValue) requires complete oil drainage/flushing per compressor guidelines."
                )
            }
            if spec.candidateRefrigerant.ashraeSafetyClass != spec.baselineRefrigerant.ashraeSafetyClass ||
                spec.candidateRefrigerant.ashraeSafetyClass != .a1
            {
                trace.addWarning(
                    code: "M08_SAFETY_CLASS_CHANGE",
                    message: "Candidate refrigerant \(spec.candidateRefrigerant.rawValue) carries safety class \(spec.candidateRefrigerant.ashraeSafetyClass.rawValue) (vs baseline \(spec.baselineRefrigerant.ashraeSafetyClass.rawValue)); EN 378 safety verification is mandatory."
                )
            }
        }

        let resolvedEvapRef: TemperatureReference
        if let r = spec.evapTempReference {
            resolvedEvapRef = r
        } else if mode == .fast {
            resolvedEvapRef = .dewPoint
            trace.addAssumption(
                parameter: "retrofit.evapTempReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "Fast Mode binds retrofit evaporating comparison to dewPoint (EN 12900 / BITZER AT-540).",
                normativeBasis: "01-ten-modules-spec.md §8 / BITZER AT-540"
            )
        } else {
            trace.addBlocker(
                code: "M08_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit evapTempReference for retrofit analysis.",
                parameter: "evapTempReference"
            )
            return nil
        }

        let resolvedCondRef: TemperatureReference
        if let r = spec.condTempReference {
            resolvedCondRef = r
        } else if mode == .fast {
            resolvedCondRef = .dewPoint
            trace.addAssumption(
                parameter: "retrofit.condTempReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "Fast Mode binds retrofit condensing comparison to dewPoint (EN 12900 / BITZER AT-540).",
                normativeBasis: "01-ten-modules-spec.md §8 / BITZER AT-540"
            )
        } else {
            trace.addBlocker(
                code: "M08_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit condTempReference for retrofit analysis.",
                parameter: "condTempReference"
            )
            return nil
        }

        if mode == .detailed && spec.isentropicEfficiency == nil {
            trace.addBlocker(
                code: "M08_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit isentropicEfficiency for retrofit analysis.",
                parameter: "isentropicEfficiency"
            )
            return nil
        }

        if !trace.blockers.isEmpty {
            return nil
        }

        let baseInput = M01CycleInput(
            mode: mode,
            refrigerant: spec.baselineRefrigerant,
            evaporationSpec: .temperature(spec.evaporatingTemp, reference: resolvedEvapRef),
            condensationSpec: .temperature(spec.condensingTemp, reference: resolvedCondRef),
            usefulSuperheat: spec.usefulSuperheat,
            suctionLineSuperheat: mode == .detailed ? .zero : nil,
            subcooling: spec.subcooling,
            targetCoolingCapacity: spec.targetCoolingCapacity,
            isentropicEfficiency: spec.isentropicEfficiency,
            electromechanicalEfficiency: spec.motorEfficiency,
            suctionPressureDrop: mode == .detailed ? .zero : nil,
            dischargePressureDrop: mode == .detailed ? .zero : nil
        )

        let candInput = M01CycleInput(
            mode: mode,
            refrigerant: spec.candidateRefrigerant,
            evaporationSpec: .temperature(spec.evaporatingTemp, reference: resolvedEvapRef),
            condensationSpec: .temperature(spec.condensingTemp, reference: resolvedCondRef),
            usefulSuperheat: spec.usefulSuperheat,
            suctionLineSuperheat: mode == .detailed ? .zero : nil,
            subcooling: spec.subcooling,
            targetCoolingCapacity: spec.targetCoolingCapacity,
            isentropicEfficiency: spec.isentropicEfficiency,
            electromechanicalEfficiency: spec.motorEfficiency,
            suctionPressureDrop: mode == .detailed ? .zero : nil,
            dischargePressureDrop: mode == .detailed ? .zero : nil
        )

        let baseRes = M01CycleCalculator.calculate(input: baseInput, thermo: thermo)
        let candRes = M01CycleCalculator.calculate(input: candInput, thermo: thermo)

        if let blocker = baseRes.blockers.first {
            trace.addBlocker(code: "M08_RETROFIT_BASELINE_CYCLE_BLOCKED", message: blocker.message, parameter: blocker.affectedParameter)
            return nil
        }
        if let blocker = candRes.blockers.first {
            trace.addBlocker(code: "M08_RETROFIT_CANDIDATE_CYCLE_BLOCKED", message: blocker.message, parameter: blocker.affectedParameter)
            return nil
        }

        guard let baseOut = baseRes.output, let candOut = candRes.output else {
            trace.addBlocker(code: "M08_RETROFIT_CYCLE_MISSING", message: "M01 cycle outputs unavailable for retrofit comparison.")
            return nil
        }

        do {
            // Volumetric cooling capacity q_vol = q0 * rho_suction [J/m³]
            let qVolBase = baseOut.specificCoolingCapacity.value(in: .joulePerKg) * baseOut.compressorSuctionState.density.value(in: .kgPerCubicMeter)
            let qVolCand = candOut.specificCoolingCapacity.value(in: .joulePerKg) * candOut.compressorSuctionState.density.value(in: .kgPerCubicMeter)
            guard qVolBase > 0.0 else {
                trace.addBlocker(code: "M08_NON_POSITIVE_BASELINE_VOL_CAPACITY", message: "Baseline volumetric cooling capacity must be > 0.")
                return nil
            }
            let volCapDelta = try DimensionlessRatio(rawRatio: (qVolCand - qVolBase) / qVolBase)

            let baseCop = baseOut.copEffective ?? baseOut.copTheoretical
            let candCop = candOut.copEffective ?? candOut.copTheoretical
            guard baseCop.rawValue > 0.0 else {
                trace.addBlocker(code: "M08_NON_POSITIVE_BASELINE_COP", message: "Baseline COP must be > 0.")
                return nil
            }
            let copDelta = try DimensionlessRatio(rawRatio: (candCop.rawValue - baseCop.rawValue) / baseCop.rawValue)

            let massFlowDelta: DimensionlessRatio?
            if let mBase = baseOut.massFlow?.value(in: .kgPerSecond),
               let mCand = candOut.massFlow?.value(in: .kgPerSecond),
               mBase > 0.0
            {
                massFlowDelta = try DimensionlessRatio(rawRatio: (mCand - mBase) / mBase)
            } else {
                massFlowDelta = nil
            }

            let powerDelta: DimensionlessRatio?
            if let pBase = baseOut.electricalPowerInput?.value(in: .watt) ?? baseOut.shaftPower?.value(in: .watt),
               let pCand = candOut.electricalPowerInput?.value(in: .watt) ?? candOut.shaftPower?.value(in: .watt),
               pBase > 0.0
            {
                powerDelta = try DimensionlessRatio(rawRatio: (pCand - pBase) / pBase)
            } else {
                powerDelta = nil
            }

            let evapPDelta = candOut.evapSaturation.pressure - baseOut.evapSaturation.pressure
            let condPDelta = candOut.condSaturation.pressure - baseOut.condSaturation.pressure
            let dischTDelta = candOut.actualDischargeState.temperature - baseOut.actualDischargeState.temperature
            let glideBase = baseOut.evapSaturation.glide
            let glideCand = candOut.evapSaturation.glide
            let glideDelta = glideCand - glideBase

            if glideDelta.value(in: .kelvinDelta) > 1.0 {
                trace.addWarning(
                    code: "M08_GLIDE_INCREASE_TXV_RECAL",
                    message: "Candidate refrigerant glide increases by \(String(format: "%.2f", glideDelta.value(in: .kelvinDelta))) ΔK (\(spec.baselineRefrigerant.rawValue) -> \(spec.candidateRefrigerant.rawValue)): recalibrate TXV superheat to dewPoint and verify fractionation risk on vapor leak."
                )
            }
            if dischTDelta.value(in: .kelvinDelta) > 5.0 {
                trace.addWarning(
                    code: "M08_HIGHER_DISCHARGE_TEMP",
                    message: "Candidate discharge temperature increases by \(String(format: "%.1f", dischTDelta.value(in: .kelvinDelta))) ΔK; check compressor discharge limit."
                )
            }

            trace.addStep(
                id: "M08-03",
                description: "Parallel cycle retrofit comparison (\(spec.baselineRefrigerant.rawValue) -> \(spec.candidateRefrigerant.rawValue))",
                equation: "Δq_vol = (q_vol,cand - q_vol,base)/q_vol,base; ΔCOP = (COP_cand - COP_base)/COP_base",
                result: "Δq_vol = \(String(format: "%+.1f", volCapDelta.rawRatio * 100.0)) %, ΔCOP = \(String(format: "%+.1f", copDelta.rawRatio * 100.0)) %, Δglide = \(String(format: "%+.2f", glideDelta.value(in: .kelvinDelta))) ΔK",
                sourceRef: "BITZER AT-540 / ThermoEngine"
            )

            return M08RetrofitOutput(
                baselineRefrigerant: spec.baselineRefrigerant,
                candidateRefrigerant: spec.candidateRefrigerant,
                baselineCycle: baseOut,
                candidateCycle: candOut,
                volumetricCapacityChangeFraction: volCapDelta,
                massFlowChangeFraction: massFlowDelta,
                copChangeFraction: copDelta,
                powerChangeFraction: powerDelta,
                evapPressureDelta: evapPDelta,
                condPressureDelta: condPDelta,
                dischargeTempDelta: dischTDelta,
                baselineEvapGlide: glideBase,
                candidateEvapGlide: glideCand,
                evapGlideDelta: glideDelta,
                oilCompatible: baseOilOk && candOilOk,
                copperCompatible: copperCompatible
            )
        } catch let err as UnitError {
            trace.addBlocker(code: "M08_UNIT_ERROR", message: err.localizedDescription)
            return nil
        } catch {
            trace.addBlocker(code: "M08_UNEXPECTED_ERROR", message: error.localizedDescription)
            return nil
        }
    }

    private static func isOilCompatible(oil: M08OilType, refrigerant: Refrigerant) -> Bool {
        switch refrigerant {
        case .R717:
            return oil != .poe && oil != .pve
        case .R290:
            return true
        case .R404A, .R134a, .R507, .R448A, .R449A, .R32, .R410A:
            return oil == .poe || oil == .pve || oil == .pag
        }
    }
}
