import CoreUnits
import Foundation
import ThermoEngine

/// Heat exchanger service role in `M04`.
public enum M04ExchangerRole: String, Sendable, Hashable, Codable {
    case evaporator
    case condenser
}

/// Heat duty specification for `M04`: either direct `ThermalPower` or exact refrigerant enthalpy balance
/// (`Q = m_dot * |h_in - h_out|`). Never sums `ThermalPower + ElectricalPower`.
public enum M04HeatDutySpec: Sendable, Hashable, Codable {
    case direct(ThermalPower)
    case enthalpyBalance(massFlow: MassFlow, inletEnthalpy: Enthalpy, outletEnthalpy: Enthalpy)
}

/// Secondary fluid (air, water, or brine) stream conditions across the heat exchanger.
public struct M04SecondaryFluidSpec: Sendable, Hashable, Codable {
    public let inletTemp: Temperature
    public let outletTemp: Temperature
    public let massFlow: MassFlow?
    public let specificHeat: SpecificHeatCapacity?

    public init(
        inletTemp: Temperature,
        outletTemp: Temperature,
        massFlow: MassFlow? = nil,
        specificHeat: SpecificHeatCapacity? = nil
    ) {
        self.inletTemp = inletTemp
        self.outletTemp = outletTemp
        self.massFlow = massFlow
        self.specificHeat = specificHeat
    }
}

/// Strictly typed inputs for `M04` Evaporator & Condenser Thermal Sizing.
public struct M04HeatExchangerInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let role: M04ExchangerRole
    public let refrigerant: Refrigerant
    public let saturationTemp: Temperature
    public let tempReference: TemperatureReference?
    public let heatDuty: M04HeatDutySpec
    public let secondaryFluid: M04SecondaryFluidSpec
    public let cleanOverallU: HeatTransferCoeff?
    public let foulingFactor: ThermalResistance?
    public let lmtdCorrectionFactor: DimensionlessRatio?
    public let siteAltitude: Length?

    public init(
        mode: CalculationMode,
        role: M04ExchangerRole,
        refrigerant: Refrigerant,
        saturationTemp: Temperature,
        tempReference: TemperatureReference? = nil,
        heatDuty: M04HeatDutySpec,
        secondaryFluid: M04SecondaryFluidSpec,
        cleanOverallU: HeatTransferCoeff? = nil,
        foulingFactor: ThermalResistance? = nil,
        lmtdCorrectionFactor: DimensionlessRatio? = nil,
        siteAltitude: Length? = nil
    ) {
        self.mode = mode
        self.role = role
        self.refrigerant = refrigerant
        self.saturationTemp = saturationTemp
        self.tempReference = tempReference
        self.heatDuty = heatDuty
        self.secondaryFluid = secondaryFluid
        self.cleanOverallU = cleanOverallU
        self.foulingFactor = foulingFactor
        self.lmtdCorrectionFactor = lmtdCorrectionFactor
        self.siteAltitude = siteAltitude
    }
}

/// Strictly typed outputs of `M04` Evaporator & Condenser Thermal Sizing.
public struct M04HeatExchangerOutput: Sendable, Hashable, Codable {
    public let role: M04ExchangerRole
    public let refrigerant: Refrigerant
    public let saturation: SaturationPair
    public let tempReferenceUsed: TemperatureReference
    public let heatDuty: ThermalPower
    public let deltaT1: TemperatureDelta
    public let deltaT2: TemperatureDelta
    public let lmtd: TemperatureDelta
    public let effectiveTempDiff: TemperatureDelta
    public let foulingFactorUsed: ThermalResistance
    public let cleanOverallU: HeatTransferCoeff?
    public let fouledOverallU: HeatTransferCoeff?
    public let requiredArea: Area?
    public let airDensityCorrectionRatio: DimensionlessRatio
    public let secondaryFluidDuty: ThermalPower?
    public let standardRatingAssessment: M04StandardRatingAssessment?

    public init(
        role: M04ExchangerRole,
        refrigerant: Refrigerant,
        saturation: SaturationPair,
        tempReferenceUsed: TemperatureReference,
        heatDuty: ThermalPower,
        deltaT1: TemperatureDelta,
        deltaT2: TemperatureDelta,
        lmtd: TemperatureDelta,
        effectiveTempDiff: TemperatureDelta,
        foulingFactorUsed: ThermalResistance,
        cleanOverallU: HeatTransferCoeff?,
        fouledOverallU: HeatTransferCoeff?,
        requiredArea: Area?,
        airDensityCorrectionRatio: DimensionlessRatio,
        secondaryFluidDuty: ThermalPower?,
        standardRatingAssessment: M04StandardRatingAssessment? = nil
    ) {
        self.role = role
        self.refrigerant = refrigerant
        self.saturation = saturation
        self.tempReferenceUsed = tempReferenceUsed
        self.heatDuty = heatDuty
        self.deltaT1 = deltaT1
        self.deltaT2 = deltaT2
        self.lmtd = lmtd
        self.effectiveTempDiff = effectiveTempDiff
        self.foulingFactorUsed = foulingFactorUsed
        self.cleanOverallU = cleanOverallU
        self.fouledOverallU = fouledOverallU
        self.requiredArea = requiredArea
        self.airDensityCorrectionRatio = airDensityCorrectionRatio
        self.secondaryFluidDuty = secondaryFluidDuty
        self.standardRatingAssessment = standardRatingAssessment
    }
}

/// `M04` Evaporator & Condenser Thermal Sizing Calculator.
public enum M04HeatExchangerCalculator {
    public static func calculate(
        input: M04HeatExchangerInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M04HeatExchangerOutput> {
        var trace = TraceBuilder(
            moduleId: .m04,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("role", label: "Exchanger role", value: input.role.rawValue)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("saturationTemp", label: "Saturation temperature", value: "\(input.saturationTemp.value(in: .celsius)) °C")
        trace.addInput(
            "secondaryFluid",
            label: "Secondary fluid in/out",
            value: "\(input.secondaryFluid.inletTemp.value(in: .celsius)) -> \(input.secondaryFluid.outletTemp.value(in: .celsius)) °C"
        )

        // 1. Resolve Fast Mode assumptions vs Detailed Mode required parameters
        let resolvedRef: TemperatureReference
        if let ref = input.tempReference {
            resolvedRef = ref
        } else if input.mode == .fast {
            resolvedRef = .dewPoint
            trace.addAssumption(
                parameter: "tempReference",
                value: resolvedRef.rawValue,
                justification: "Fast Mode binds saturation temperature to dewPoint (consistent with EN 12900 / BITZER SQD & WV rating inputs).",
                normativeBasis: "01-ten-modules-spec.md §4 & bitzer-hermann-deep-dive.md §5"
            )
        } else {
            resolvedRef = .dewPoint
            trace.addBlocker(code: "M04_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit tempReference.", parameter: "tempReference")
        }

        let resolvedFouling: ThermalResistance
        if let f = input.foulingFactor {
            resolvedFouling = f
        } else if input.mode == .fast {
            do {
                switch input.role {
                case .condenser:
                    resolvedFouling = try ThermalResistance.m2KPerWatt(0.00004)
                    trace.addAssumption(
                        parameter: "foulingFactor",
                        value: "0.00004 m²·K/W",
                        justification: "Default shell-and-tube condenser fouling factor (BITZER WV default) in Fast Mode.",
                        normativeBasis: "bitzer-hermann-deep-dive.md §5 (WV)"
                    )
                    trace.addSource(SourceCitation(sourceId: "bitzer-hermann-wv", documentCode: "BITZER WV Shell & Tube Condenser Reference (HERMANN nav)"))
                case .evaporator:
                    resolvedFouling = try ThermalResistance.m2KPerWatt(0.000018)
                    trace.addAssumption(
                        parameter: "foulingFactor",
                        value: "0.000018 m²·K/W",
                        justification: "Default DX evaporator fouling factor (BITZER SQD DB-260 default) in Fast Mode.",
                        normativeBasis: "bitzer-hermann-deep-dive.md §5 (SQD / DB-260)"
                    )
                    trace.addSource(SourceCitation(sourceId: "bitzer-db-260", documentCode: "BITZER DB-260 (SQD Evaporators)"))
                }
            } catch {
                trace.addBlocker(code: "M04_UNIT_ERROR", message: error.localizedDescription)
                return trace.build(output: nil)
            }
        } else {
            resolvedFouling = .zero
            trace.addBlocker(code: "M04_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit foulingFactor.", parameter: "foulingFactor")
        }

        let resolvedF: DimensionlessRatio
        if let f = input.lmtdCorrectionFactor {
            resolvedF = f
        } else if input.mode == .fast {
            do {
                resolvedF = try DimensionlessRatio(rawRatio: 1.0)
            } catch {
                trace.addBlocker(code: "M04_UNIT_ERROR", message: error.localizedDescription)
                return trace.build(output: nil)
            }
            trace.addAssumption(
                parameter: "lmtdCorrectionFactor",
                value: "1.0",
                justification: "Pure counterflow LMTD correction factor F = 1.0 in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §4"
            )
        } else {
            resolvedF = (try? DimensionlessRatio(rawRatio: 1.0)) ?? resolvedFPlaceholder()
            trace.addBlocker(code: "M04_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit lmtdCorrectionFactor.", parameter: "lmtdCorrectionFactor")
        }

        let resolvedAltitude: Length
        if let alt = input.siteAltitude {
            resolvedAltitude = alt
        } else if input.mode == .fast {
            resolvedAltitude = (try? Length.meter(0.0)) ?? resolvedAltitudePlaceholder()
            trace.addAssumption(
                parameter: "siteAltitude",
                value: "0.0 m",
                justification: "Sea-level standard air density assumed in Fast Mode.",
                normativeBasis: "SP 131.13330 / 01-ten-modules-spec.md §4"
            )
        } else {
            resolvedAltitude = (try? Length.meter(0.0)) ?? resolvedAltitudePlaceholder()
            trace.addBlocker(code: "M04_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit siteAltitude.", parameter: "siteAltitude")
        }

        if input.mode == .detailed && input.cleanOverallU == nil {
            trace.addBlocker(
                code: "M04_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit cleanOverallU.",
                parameter: "cleanOverallU"
            )
        }
        if let uClean = input.cleanOverallU, uClean.value(in: .wPerM2K) <= 0.0 {
            trace.addBlocker(
                code: "M04_NON_POSITIVE_U",
                message: "cleanOverallU must be > 0 W/(m²·K).",
                parameter: "cleanOverallU"
            )
        }
        if resolvedF.rawRatio <= 0.0 || resolvedF.rawRatio > 1.0 {
            trace.addBlocker(
                code: "M04_INVALID_LMTD_FACTOR",
                message: "lmtdCorrectionFactor (\(resolvedF.rawRatio)) must lie in (0, 1].",
                parameter: "lmtdCorrectionFactor"
            )
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            // 2. Heat duty strictly from ThermalPower or enthalpy balance (never ThermalPower + ElectricalPower)
            let duty: ThermalPower
            switch input.heatDuty {
            case .direct(let q):
                duty = q
            case .enthalpyBalance(let mDot, let hIn, let hOut):
                let dh: Enthalpy
                switch input.role {
                case .evaporator:
                    dh = hOut - hIn
                case .condenser:
                    dh = hIn - hOut
                }
                guard dh.value(in: .joulePerKg) > 0.0 else {
                    trace.addBlocker(
                        code: "M04_INVALID_ENTHALPY_DIRECTION",
                        message: "Enthalpy change for \(input.role.rawValue) must be positive in heat-flow direction (got \(dh.value(in: .kilojoulePerKg)) kJ/kg).",
                        parameter: "heatDuty"
                    )
                    return trace.build(output: nil)
                }
                duty = mDot * dh
            }

            guard duty.value(in: .watt) > 0.0 else {
                trace.addBlocker(
                    code: "M04_NON_POSITIVE_DUTY",
                    message: "Heat exchanger duty must be > 0 W.",
                    parameter: "heatDuty"
                )
                return trace.build(output: nil)
            }

            // 3. Saturation & counterflow terminal temperature differences accounting for zeotropic glide
            let sat = try thermo.saturationPressures(
                refrigerant: input.refrigerant,
                at: input.saturationTemp,
                reference: resolvedRef
            )

            let dT1: TemperatureDelta
            let dT2: TemperatureDelta
            switch input.role {
            case .evaporator:
                guard input.secondaryFluid.outletTemp < input.secondaryFluid.inletTemp else {
                    trace.addBlocker(
                        code: "M04_INVALID_SECONDARY_DIR",
                        message: "Evaporator secondary fluid must cool down (outletTemp < inletTemp).",
                        parameter: "secondaryFluid"
                    )
                    return trace.build(output: nil)
                }
                // Counterflow: warm fluid in meets refrigerant vapor out (dewTemp); cold fluid out meets refrigerant in (bubbleTemp)
                dT1 = input.secondaryFluid.inletTemp - sat.dewTemp
                dT2 = input.secondaryFluid.outletTemp - sat.bubbleTemp

            case .condenser:
                guard input.secondaryFluid.outletTemp > input.secondaryFluid.inletTemp else {
                    trace.addBlocker(
                        code: "M04_INVALID_SECONDARY_DIR",
                        message: "Condenser secondary fluid must warm up (outletTemp > inletTemp).",
                        parameter: "secondaryFluid"
                    )
                    return trace.build(output: nil)
                }
                // Counterflow: condensing dewTemp meets warm fluid out; bubbleTemp meets cold fluid in
                dT1 = sat.dewTemp - input.secondaryFluid.outletTemp
                dT2 = sat.bubbleTemp - input.secondaryFluid.inletTemp
            }

            let dt1K = dT1.value(in: .kelvinDelta)
            let dt2K = dT2.value(in: .kelvinDelta)
            guard dt1K > 0.0, dt2K > 0.0 else {
                trace.addBlocker(
                    code: "M04_TEMPERATURE_CROSS",
                    message: "Temperature cross detected with glide (\(sat.glide.value(in: .kelvinDelta)) ΔK): ΔT1=\(dt1K) ΔK, ΔT2=\(dt2K) ΔK; both must be > 0 ΔK."
                )
                return trace.build(output: nil)
            }

            let lmtdK: Double
            if abs(dt1K - dt2K) <= 1e-6 {
                lmtdK = 0.5 * (dt1K + dt2K)
            } else {
                lmtdK = (dt1K - dt2K) / log(dt1K / dt2K)
            }
            let lmtd = try TemperatureDelta.kelvinDelta(lmtdK)
            let effectiveTempDiff = try TemperatureDelta.kelvinDelta(lmtdK * resolvedF.rawRatio)

            // 4. Fouling & Area sizing
            let fouledU: HeatTransferCoeff?
            let area: Area?
            if let uClean = input.cleanOverallU {
                let uF = try uClean.applyingFouling(resolvedFouling)
                fouledU = uF
                let areaM2 = duty.value(in: .watt) / (uF.value(in: .wPerM2K) * effectiveTempDiff.value(in: .kelvinDelta))
                area = try Area.squareMeter(areaM2)
            } else {
                fouledU = nil
                area = nil
                trace.addWarning(
                    code: "M04_NO_U_VALUE",
                    message: "cleanOverallU not provided in Fast Mode; required heat transfer area is omitted (no fabricated U-value)."
                )
            }

            // Barometric altitude air-density ratio: exp(-g * M * z / (R * T_std))
            let altM = resolvedAltitude.value(in: .meter)
            let airRatioVal = exp(-9.80665 * 0.0289644 * altM / (8.3144626 * 288.15))
            let airDensityRatio = try DimensionlessRatio(rawRatio: airRatioVal)
            if altM > 500.0 {
                trace.addWarning(
                    code: "M04_HIGH_ALTITUDE",
                    message: "Site altitude \(altM) m reduces air density ratio to \(airRatioVal); verify air-side capacity derating."
                )
            }

            // Optional secondary-side energy balance cross-check
            var secDuty: ThermalPower? = nil
            if let mSec = input.secondaryFluid.massFlow, let cpSec = input.secondaryFluid.specificHeat {
                let dtSec = abs((input.secondaryFluid.inletTemp - input.secondaryFluid.outletTemp).value(in: .kelvinDelta))
                let qSecW = mSec.value(in: .kgPerSecond) * cpSec.value(in: .joulePerKgK) * dtSec
                secDuty = try ThermalPower.watt(qSecW)
            }

            // EN 328 / EN 327 DT1 is ALWAYS defined against air INLET temperature, not counterflow outlet.
            let standardDT1: TemperatureDelta
            switch input.role {
            case .evaporator:
                standardDT1 = input.secondaryFluid.inletTemp - sat.dewTemp
            case .condenser:
                standardDT1 = sat.dewTemp - input.secondaryFluid.inletTemp
            }
            let ratingAssessment = try M04HeatExchangerCatalog.evaluateStandardRating(
                role: input.role,
                refrigerant: input.refrigerant,
                heatDuty: duty,
                airInletTemp: input.secondaryFluid.inletTemp,
                deltaT1: standardDT1,
                airDensityCorrectionRatio: airDensityRatio
            )
            trace.addSource(M04HeatExchangerCatalog.en328En327Citation)
            for series in ratingAssessment.matchingSeries {
                trace.addSource(series.sourceCitation)
            }
            for warning in ratingAssessment.warnings {
                trace.addWarning(code: "M04_STANDARD_RATING_NOTE", message: warning)
            }
            trace.addStep(
                id: "M04-EN328-EN327-RATING",
                description: "Equivalent \(ratingAssessment.condition.rawValue) nominal duty and verified Güntner/thermofin® series check",
                equation: "Q_nom_eq = Q_site * (DT1_std / DT1_site) / (rho_air / rho_0)",
                result: String(
                    format: "%@: Q_nom_eq=%.2f kW, matched_series=%d",
                    ratingAssessment.condition.rawValue,
                    ratingAssessment.equivalentNominalCapacity.value(in: .kilowatt),
                    ratingAssessment.matchingSeries.count
                ),
                sourceRef: "EN 328 / EN 327; sources/manifest.json"
            )

            trace.addStep(
                id: "M04_LMTD_SIZING",
                description: "Counterflow LMTD with zeotropic bubble/dew bounds and fouling resistance",
                equation: "LMTD = (ΔT1 - ΔT2) / ln(ΔT1 / ΔT2); 1/U_f = 1/U_c + R_f; A = Q / (U_f * F * LMTD)",
                result: "Q=\(duty.value(in: .kilowatt)) kW, LMTD=\(lmtd.value(in: .kelvinDelta)) ΔK, F*LMTD=\(effectiveTempDiff.value(in: .kelvinDelta)) ΔK"
            )

            return trace.build(
                output: M04HeatExchangerOutput(
                    role: input.role,
                    refrigerant: input.refrigerant,
                    saturation: sat,
                    tempReferenceUsed: resolvedRef,
                    heatDuty: duty,
                    deltaT1: dT1,
                    deltaT2: dT2,
                    lmtd: lmtd,
                    effectiveTempDiff: effectiveTempDiff,
                    foulingFactorUsed: resolvedFouling,
                    cleanOverallU: input.cleanOverallU,
                    fouledOverallU: fouledU,
                    requiredArea: area,
                    airDensityCorrectionRatio: airDensityRatio,
                    secondaryFluidDuty: secDuty,
                    standardRatingAssessment: ratingAssessment
                )
            )
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M04_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M04_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func resolvedFPlaceholder() -> DimensionlessRatio {
        do { return try DimensionlessRatio(rawRatio: 1.0) } catch { preconditionFailure("\(error)") }
    }

    private static func resolvedAltitudePlaceholder() -> Length {
        do { return try Length.meter(0.0) } catch { preconditionFailure("\(error)") }
    }
}
