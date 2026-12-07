import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine

// MARK: - Input Types

public struct M09TemperatureBin: Sendable, Hashable, Codable {
    public let id: String
    public let label: String
    public let ambientTemp: Temperature
    public let duration: TimeDuration
    public let coolingLoadOverride: ThermalPower?
    public let compressorPowerOverride: ElectricalPower?

    public init(
        id: String,
        label: String,
        ambientTemp: Temperature,
        duration: TimeDuration,
        coolingLoadOverride: ThermalPower? = nil,
        compressorPowerOverride: ElectricalPower? = nil
    ) {
        self.id = id
        self.label = label
        self.ambientTemp = ambientTemp
        self.duration = duration
        self.coolingLoadOverride = coolingLoadOverride
        self.compressorPowerOverride = compressorPowerOverride
    }
}

public enum M09CoolingLoadProfile: Sendable, Hashable, Codable {
    case constant(ThermalPower)
    case ambientLinear(
        designLoad: ThermalPower,
        designAmbientTemp: Temperature,
        balanceAmbientTemp: Temperature,
        minLoadFraction: Percentage
    )
}

public enum M09CompressorSystemSpec: Sendable, Hashable, Codable {
    /// Evaluates a verified compressor record + operating envelope + EN 12900/AHRI 540 polynomial in every temperature bin.
    case catalogCandidate(
        candidate: M03CompressorCandidateData,
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        evapTempReference: TemperatureReference?,
        condTempReference: TemperatureReference?,
        suctionCondition: M03SuctionCondition,
        subcooling: TemperatureDelta,
        supplyFrequency: Frequency,
        parallelCount: Int,
        condenserApproachDT: TemperatureDelta,
        hasHeadPressureControl: Bool,
        minControlledCondensingTemp: Temperature?,
        providedCoolingMethods: Set<String>
    )

    /// Parametric equipment curve with explicit condensing-temperature envelope limits (for analytical/pre-sized units).
    case parametricEnvelope(
        ratedCoolingCapacity: ThermalPower,
        ratedCompressorPower: ElectricalPower,
        condenserApproachDT: TemperatureDelta,
        minAllowedCondensingTemp: Temperature,
        maxAllowedCondensingTemp: Temperature,
        hasHeadPressureControl: Bool,
        minControlledCondensingTemp: Temperature?
    )
}

public struct M09AuxiliaryPowerSpec: Sendable, Hashable, Codable {
    public let condenserFansPower: ElectricalPower
    public let evaporatorFansPower: ElectricalPower
    public let defrostAndCrankcaseAnnualEnergy: ElectricalEnergy

    public init(
        condenserFansPower: ElectricalPower,
        evaporatorFansPower: ElectricalPower,
        defrostAndCrankcaseAnnualEnergy: ElectricalEnergy
    ) {
        self.condenserFansPower = condenserFansPower
        self.evaporatorFansPower = evaporatorFansPower
        self.defrostAndCrankcaseAnnualEnergy = defrostAndCrankcaseAnnualEnergy
    }
}

public enum M09ElectricityTariff: Sendable, Hashable, Codable {
    case flat(rate: EnergyCostRate)
    case timeOfUse(
        dayRate: EnergyCostRate,
        nightRate: EnergyCostRate,
        peakRate: EnergyCostRate?,
        dayShare: Percentage,
        nightShare: Percentage,
        peakShare: Percentage?
    )
}

public struct M09Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let climateStationName: String?
    public let climateSource: SourceCitation?
    public let bins: [M09TemperatureBin]
    public let loadProfile: M09CoolingLoadProfile
    public let compressorSystem: M09CompressorSystemSpec
    public let auxiliaryPower: M09AuxiliaryPowerSpec?
    public let tariff: M09ElectricityTariff
    public let expectedAnnualHours: TimeDuration?

    public init(
        mode: CalculationMode,
        climateStationName: String? = nil,
        climateSource: SourceCitation? = nil,
        bins: [M09TemperatureBin],
        loadProfile: M09CoolingLoadProfile,
        compressorSystem: M09CompressorSystemSpec,
        auxiliaryPower: M09AuxiliaryPowerSpec? = nil,
        tariff: M09ElectricityTariff,
        expectedAnnualHours: TimeDuration? = nil
    ) {
        self.mode = mode
        self.climateStationName = climateStationName
        self.climateSource = climateSource
        self.bins = bins
        self.loadProfile = loadProfile
        self.compressorSystem = compressorSystem
        self.auxiliaryPower = auxiliaryPower
        self.tariff = tariff
        self.expectedAnnualHours = expectedAnnualHours
    }
}

// MARK: - Output Types

public struct M09BinEvaluation: Sendable, Hashable, Codable {
    public let binId: String
    public let label: String
    public let ambientTemp: Temperature
    public let duration: TimeDuration
    public let condensingTempUsed: Temperature
    public let coolingLoad: ThermalPower
    public let availableCapacity: ThermalPower
    public let runtimeRatio: DimensionlessRatio
    public let thermalCoolingEnergy: ThermalEnergy
    public let compressorElectricalEnergy: ElectricalEnergy
    public let auxiliaryElectricalEnergy: ElectricalEnergy
    public let totalElectricalEnergy: ElectricalEnergy
    public let binCOP: COP?
    public let envelopeWithinBounds: Bool

    public init(
        binId: String,
        label: String,
        ambientTemp: Temperature,
        duration: TimeDuration,
        condensingTempUsed: Temperature,
        coolingLoad: ThermalPower,
        availableCapacity: ThermalPower,
        runtimeRatio: DimensionlessRatio,
        thermalCoolingEnergy: ThermalEnergy,
        compressorElectricalEnergy: ElectricalEnergy,
        auxiliaryElectricalEnergy: ElectricalEnergy,
        totalElectricalEnergy: ElectricalEnergy,
        binCOP: COP?,
        envelopeWithinBounds: Bool
    ) {
        self.binId = binId
        self.label = label
        self.ambientTemp = ambientTemp
        self.duration = duration
        self.condensingTempUsed = condensingTempUsed
        self.coolingLoad = coolingLoad
        self.availableCapacity = availableCapacity
        self.runtimeRatio = runtimeRatio
        self.thermalCoolingEnergy = thermalCoolingEnergy
        self.compressorElectricalEnergy = compressorElectricalEnergy
        self.auxiliaryElectricalEnergy = auxiliaryElectricalEnergy
        self.totalElectricalEnergy = totalElectricalEnergy
        self.binCOP = binCOP
        self.envelopeWithinBounds = envelopeWithinBounds
    }
}

public struct M09Output: Sendable, Hashable, Codable {
    public let binEvaluations: [M09BinEvaluation]
    public let annualCoolingEnergy: ThermalEnergy
    public let compressorElectricalEnergy: ElectricalEnergy
    public let auxiliaryElectricalEnergy: ElectricalEnergy
    public let annualElectricalEnergy: ElectricalEnergy
    public let compressorOnlySeasonalCOP: COP?
    public let seasonalCOP: COP?
    public let annualElectricityCost: CurrencyAmount
    public let specificCoolingCostPerMWh: CurrencyAmount?

    public init(
        binEvaluations: [M09BinEvaluation],
        annualCoolingEnergy: ThermalEnergy,
        compressorElectricalEnergy: ElectricalEnergy,
        auxiliaryElectricalEnergy: ElectricalEnergy,
        annualElectricalEnergy: ElectricalEnergy,
        compressorOnlySeasonalCOP: COP?,
        seasonalCOP: COP?,
        annualElectricityCost: CurrencyAmount,
        specificCoolingCostPerMWh: CurrencyAmount?
    ) {
        self.binEvaluations = binEvaluations
        self.annualCoolingEnergy = annualCoolingEnergy
        self.compressorElectricalEnergy = compressorElectricalEnergy
        self.auxiliaryElectricalEnergy = auxiliaryElectricalEnergy
        self.annualElectricalEnergy = annualElectricalEnergy
        self.compressorOnlySeasonalCOP = compressorOnlySeasonalCOP
        self.seasonalCOP = seasonalCOP
        self.annualElectricityCost = annualElectricityCost
        self.specificCoolingCostPerMWh = specificCoolingCostPerMWh
    }
}

// MARK: - Calculator

/// `M09` Annual Energy Consumption, Seasonal COP & Operating Cost Calculator (RF profile).
/// Enforces compressor operating envelope validation in every ambient temperature bin (AGENTS.md §2.5).
public enum M09EnergyAndCostCalculator {
    public static func calculate(
        input: M09Input,
        thermo: (any ThermoProvider)? = nil
    ) -> CalculationResult<M09Output> {
        var trace = TraceBuilder(
            moduleId: .m09,
            mode: input.mode,
            thermoBackend: thermo?.backendIdentifier
        )

        trace.addInput("binsCount", label: "Ambient temperature bins", value: "\(input.bins.count)")
        if let station = input.climateStationName {
            trace.addInput("climateStationName", label: "Climate station", value: station)
        }
        if let src = input.climateSource {
            trace.addSource(src)
        }
        trace.addSource(
            SourceCitation(
                sourceId: "sp-131-13330-en14825",
                documentCode: "SP 131.13330 / EN 14825 SEPR",
                sectionOrPage: "Temperature bin energy integration method"
            )
        )

        guard !input.bins.isEmpty else {
            trace.addBlocker(code: "M09_EMPTY_BINS", message: "At least one ambient temperature bin is required.", parameter: "bins")
            return trace.build(output: nil)
        }

        // Validate total annual hours == 8760 h (unless overridden explicitly)
        let expectedHours = input.expectedAnnualHours?.value(in: .hour) ?? 8_760.0
        guard expectedHours > 0.0 else {
            trace.addBlocker(code: "M09_NON_POSITIVE_EXPECTED_HOURS", message: "expectedAnnualHours must be > 0 h.", parameter: "expectedAnnualHours")
            return trace.build(output: nil)
        }
        let totalBinHours = input.bins.reduce(0.0) { $0 + $1.duration.value(in: .hour) }
        trace.addInput("totalBinHours", label: "Total bin hours", value: "\(totalBinHours) h")
        if abs(totalBinHours - expectedHours) > 1e-2 {
            trace.addBlocker(
                code: "M09_ANNUAL_HOURS_MISMATCH",
                message: "Sum of bin durations (\(String(format: "%.2f", totalBinHours)) h) does not equal expected annual hours (\(String(format: "%.2f", expectedHours)) h).",
                parameter: "bins"
            )
        }

        // Validate tariff consistency
        let effectiveRate: EnergyCostRate
        switch input.tariff {
        case .flat(let rate):
            effectiveRate = rate
            trace.addInput("tariff", label: "Flat electricity tariff", value: "\(rate.perKWh) \(rate.currency.rawValue)/kWh")

        case .timeOfUse(let dayRate, let nightRate, let peakRate, let dayShare, let nightShare, let peakShare):
            let currency = dayRate.currency
            if nightRate.currency != currency || (peakRate != nil && peakRate?.currency != currency) {
                trace.addBlocker(
                    code: "M09_TARIFF_CURRENCY_MISMATCH",
                    message: "All time-of-use tariff zones must share the same currency.",
                    parameter: "tariff"
                )
                return trace.build(output: nil)
            }
            if (peakRate == nil) != (peakShare == nil) {
                trace.addBlocker(
                    code: "M09_INCOMPLETE_PEAK_TARIFF",
                    message: "Time-of-use peakRate and peakShare must both be provided or both omitted.",
                    parameter: "tariff"
                )
                return trace.build(output: nil)
            }
            let totalShare = dayShare.percent + nightShare.percent + (peakShare?.percent ?? 0.0)
            if abs(totalShare - 100.0) > 0.1 {
                trace.addBlocker(
                    code: "M09_TARIFF_SHARE_SUM",
                    message: "Time-of-use tariff shares must sum to 100% (got \(String(format: "%.2f", totalShare))%).",
                    parameter: "tariff"
                )
                return trace.build(output: nil)
            }
            let weightedPerKWh = dayRate.perKWh * dayShare.fraction
                + nightRate.perKWh * nightShare.fraction
                + (peakRate?.perKWh ?? 0.0) * (peakShare?.fraction ?? 0.0)
            do {
                effectiveRate = try EnergyCostRate(perKWh: weightedPerKWh, currency: currency)
            } catch {
                trace.addBlocker(code: "M09_TARIFF_ERROR", message: error.localizedDescription)
                return trace.build(output: nil)
            }
            trace.addInput("tariff", label: "Weighted TOU tariff", value: "\(String(format: "%.4f", effectiveRate.perKWh)) \(currency.rawValue)/kWh")
        }

        // Validate auxiliary power (Fast Mode explicit 0 W vs Detailed Mode blocker)
        let resolvedAux: M09AuxiliaryPowerSpec
        if let aux = input.auxiliaryPower {
            resolvedAux = aux
        } else if input.mode == .fast {
            do {
                resolvedAux = M09AuxiliaryPowerSpec(
                    condenserFansPower: try ElectricalPower.kW(0.0),
                    evaporatorFansPower: try ElectricalPower.kW(0.0),
                    defrostAndCrankcaseAnnualEnergy: try ElectricalEnergy.kWh(0.0)
                )
            } catch {
                trace.addBlocker(code: "M09_UNIT_ERROR", message: error.localizedDescription)
                return trace.build(output: nil)
            }
            trace.addAssumption(
                parameter: "auxiliaryPower",
                value: "0.0 kW fans, 0.0 kWh defrost/crankcase",
                justification: "Fast Mode excludes auxiliary condenser/evaporator fan and defrost loads when omitted.",
                normativeBasis: "01-ten-modules-spec.md §9"
            )
        } else {
            trace.addBlocker(
                code: "M09_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit auxiliaryPower (fans, defrost, crankcase heaters).",
                parameter: "auxiliaryPower"
            )
            return trace.build(output: nil)
        }

        // Validate load profile parameters
        switch input.loadProfile {
        case .constant(let q):
            if q < .zero {
                trace.addBlocker(code: "M09_NEGATIVE_LOAD", message: "Constant cooling load must be >= 0 kW.", parameter: "loadProfile")
            }
        case .ambientLinear(let designLoad, let designAmbient, let balanceAmbient, _):
            if designLoad <= .zero {
                trace.addBlocker(code: "M09_NON_POSITIVE_DESIGN_LOAD", message: "designLoad must be > 0 kW.", parameter: "loadProfile")
            }
            if designAmbient <= balanceAmbient {
                trace.addBlocker(
                    code: "M09_INVALID_LOAD_TEMPS",
                    message: "designAmbientTemp must exceed balanceAmbientTemp for linear cooling load scaling.",
                    parameter: "loadProfile"
                )
            }
        }

        // Validate condenser approach DT and head-pressure control uniformly across compressor system modes
        let systemApproachDT: TemperatureDelta
        let systemHasHeadPressureControl: Bool
        let systemMinControlledCondensingTemp: Temperature?
        switch input.compressorSystem {
        case .catalogCandidate(_, _, _, _, _, _, _, _, _, let approachDT, let hasHeadCtrl, let minCtrlTemp, _):
            systemApproachDT = approachDT
            systemHasHeadPressureControl = hasHeadCtrl
            systemMinControlledCondensingTemp = minCtrlTemp
        case .parametricEnvelope(_, _, let approachDT, _, _, let hasHeadCtrl, let minCtrlTemp):
            systemApproachDT = approachDT
            systemHasHeadPressureControl = hasHeadCtrl
            systemMinControlledCondensingTemp = minCtrlTemp
        }
        if systemApproachDT <= .zero {
            trace.addBlocker(
                code: "M09_INVALID_APPROACH_DT",
                message: "condenserApproachDT must be > 0 ΔK (Second Law prevents T_cond <= T_ambient for air-cooled heat rejection).",
                parameter: "condenserApproachDT"
            )
        }
        if systemHasHeadPressureControl && systemMinControlledCondensingTemp == nil {
            trace.addBlocker(
                code: "M09_MISSING_MIN_COND_TEMP",
                message: "hasHeadPressureControl == true requires explicit minControlledCondensingTemp.",
                parameter: "minControlledCondensingTemp"
            )
        }

        // Validate catalog mode requirements
        var resolvedEvapRef: TemperatureReference = .dewPoint
        var resolvedCondRef: TemperatureReference = .dewPoint
        if case .catalogCandidate(_, _, _, let evapRef, let condRef, _, _, _, _, _, _, _, _) = input.compressorSystem {
            if thermo == nil {
                trace.addBlocker(
                    code: "M09_MISSING_THERMO_PROVIDER",
                    message: "ThermoProvider is required when evaluating a catalog compressor across temperature bins."
                )
            }
            if let r = evapRef {
                resolvedEvapRef = r
            } else if input.mode == .fast {
                resolvedEvapRef = .dewPoint
                trace.addAssumption(
                    parameter: "compressorSystem.evapTempReference",
                    value: TemperatureReference.dewPoint.rawValue,
                    justification: "EN 12900 binds evaporating temperature to dewPoint in Fast Mode.",
                    normativeBasis: "EN 12900 / 01-ten-modules-spec.md §9"
                )
            } else {
                trace.addBlocker(code: "M09_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit evapTempReference.", parameter: "evapTempReference")
            }

            if let r = condRef {
                resolvedCondRef = r
            } else if input.mode == .fast {
                resolvedCondRef = .dewPoint
                trace.addAssumption(
                    parameter: "compressorSystem.condTempReference",
                    value: TemperatureReference.dewPoint.rawValue,
                    justification: "EN 12900 binds condensing temperature to dewPoint in Fast Mode.",
                    normativeBasis: "EN 12900 / 01-ten-modules-spec.md §9"
                )
            } else {
                trace.addBlocker(code: "M09_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit condTempReference.", parameter: "condTempReference")
            }
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            var binEvaluations: [M09BinEvaluation] = []
            var totalCoolingKWh = 0.0
            var totalCompressorKWh = 0.0
            var totalAuxKWh = 0.0
            var fixedHeadPressureWarningEmitted = false

            let defrostBaseKWh = resolvedAux.defrostAndCrankcaseAnnualEnergy.value(in: .kilowattHour)

            for bin in input.bins {
                let binHours = bin.duration.value(in: .hour)
                let binLoad = try resolveCoolingLoad(bin: bin, profile: input.loadProfile)
                if binLoad < .zero {
                    trace.addBlocker(code: "M09_NEGATIVE_BIN_LOAD", message: "Cooling load in bin '\(bin.id)' is negative.")
                    return trace.build(output: nil)
                }

                let availableCapacity: ThermalPower
                let compressorPowerAtFullLoad: ElectricalPower
                let tCondUsed: Temperature

                switch input.compressorSystem {
                case .catalogCandidate(
                    let candidate,
                    let refrigerant,
                    let evaporatingTemp,
                    _,
                    _,
                    let suctionCondition,
                    let subcooling,
                    let supplyFrequency,
                    let parallelCount,
                    let condenserApproachDT,
                    let hasHeadPressureControl,
                    let minControlledCondensingTemp,
                    let providedCoolingMethods
                ):
                    guard let activeThermo = thermo else {
                        trace.addBlocker(code: "M09_MISSING_THERMO_PROVIDER", message: "ThermoProvider missing during bin evaluation.")
                        return trace.build(output: nil)
                    }
                    let floatingCond = try bin.ambientTemp + condenserApproachDT
                    if hasHeadPressureControl, let minCtrl = minControlledCondensingTemp, floatingCond < minCtrl {
                        tCondUsed = minCtrl
                        if !fixedHeadPressureWarningEmitted {
                            trace.addWarning(
                                code: "M09_FIXED_HEAD_PRESSURE_LIMIT",
                                message: "Condensing temperature clamped at \(minCtrl.value(in: .celsius)) °C in cold bins; part-load COP benefits are limited."
                            )
                            fixedHeadPressureWarningEmitted = true
                        }
                    } else {
                        tCondUsed = floatingCond
                    }

                    let m03Input = M03SelectionInput(
                        mode: .detailed,
                        refrigerant: refrigerant,
                        evaporatingTemp: evaporatingTemp,
                        evapTempReference: resolvedEvapRef,
                        condensingTemp: tCondUsed,
                        condTempReference: resolvedCondRef,
                        suctionCondition: suctionCondition,
                        subcooling: subcooling,
                        requiredCapacity: nil,
                        supplyFrequency: supplyFrequency,
                        parallelCount: parallelCount,
                        providedCoolingMethods: providedCoolingMethods,
                        candidates: [candidate]
                    )

                    let m03Result = M03CompressorSelector.select(input: m03Input, thermo: activeThermo)
                    guard let m03Out = m03Result.output,
                          let accepted = m03Out.acceptedCandidates.first
                    else {
                        let reasons = m03Result.output?.rejectedCandidates.first?.reasons.joined(separator: "; ")
                            ?? m03Result.blockers.map(\.message).joined(separator: "; ")
                        trace.addBlocker(
                            code: "M09_BIN_OUT_OF_ENVELOPE",
                            message: "Compressor out of operating envelope or polynomial bounds in bin '\(bin.id)' (T_amb=\(bin.ambientTemp.value(in: .celsius)) °C, T_c=\(tCondUsed.value(in: .celsius)) °C): \(reasons)",
                            parameter: bin.id
                        )
                        return trace.build(output: nil)
                    }

                    availableCapacity = accepted.totalCoolingCapacity
                    compressorPowerAtFullLoad = accepted.totalPowerInput

                case .parametricEnvelope(
                    let ratedCoolingCapacity,
                    let ratedCompressorPower,
                    let condenserApproachDT,
                    let minAllowedCondensingTemp,
                    let maxAllowedCondensingTemp,
                    let hasHeadPressureControl,
                    let minControlledCondensingTemp
                ):
                    guard ratedCoolingCapacity > .zero else {
                        trace.addBlocker(code: "M09_NON_POSITIVE_RATED_CAPACITY", message: "ratedCoolingCapacity must be > 0 kW.")
                        return trace.build(output: nil)
                    }
                    let floatingCond = try bin.ambientTemp + condenserApproachDT
                    if hasHeadPressureControl, let minCtrl = minControlledCondensingTemp, floatingCond < minCtrl {
                        tCondUsed = minCtrl
                        if !fixedHeadPressureWarningEmitted {
                            trace.addWarning(
                                code: "M09_FIXED_HEAD_PRESSURE_LIMIT",
                                message: "Condensing temperature clamped at \(minCtrl.value(in: .celsius)) °C in cold bins."
                            )
                            fixedHeadPressureWarningEmitted = true
                        }
                    } else {
                        tCondUsed = floatingCond
                    }

                    if tCondUsed < minAllowedCondensingTemp || tCondUsed > maxAllowedCondensingTemp {
                        trace.addBlocker(
                            code: "M09_BIN_OUT_OF_ENVELOPE",
                            message: "Condensing temp \(String(format: "%.1f", tCondUsed.value(in: .celsius))) °C in bin '\(bin.id)' (T_amb=\(bin.ambientTemp.value(in: .celsius)) °C) falls outside compressor envelope [\(minAllowedCondensingTemp.value(in: .celsius)) .. \(maxAllowedCondensingTemp.value(in: .celsius))] °C.",
                            parameter: bin.id
                        )
                        return trace.build(output: nil)
                    }

                    availableCapacity = ratedCoolingCapacity
                    compressorPowerAtFullLoad = bin.compressorPowerOverride ?? ratedCompressorPower
                }

                let qLoadKW = binLoad.value(in: .kilowatt)
                let qAvailKW = availableCapacity.value(in: .kilowatt)
                let ratioRaw: Double
                if qLoadKW == 0.0 {
                    ratioRaw = 0.0
                    trace.addInfo(
                        code: "M09_ZERO_LOAD_BIN",
                        message: "Bin '\(bin.id)' has zero cooling load; compressor runtime ratio is 0.",
                        parameter: bin.id
                    )
                } else {
                    ratioRaw = qLoadKW / qAvailKW
                    if ratioRaw > 1.0 + 1e-6 {
                        trace.addWarning(
                            code: "M09_BIN_CAPACITY_EXCEEDED",
                            message: "Bin '\(bin.id)' cooling load (\(String(format: "%.2f", qLoadKW)) kW) exceeds available compressor capacity (\(String(format: "%.2f", qAvailKW)) kW).",
                            parameter: bin.id
                        )
                    }
                }

                let runtimeRatio = try DimensionlessRatio(rawRatio: ratioRaw)
                let binCoolingThermal = binLoad * bin.duration
                let compEnergyKWh = compressorPowerAtFullLoad.value(in: .kilowatt) * ratioRaw * binHours

                // Condenser fans track compressor runtime ratio; evaporator fans run continuously across bin hours;
                // defrost/crankcase annual energy is apportioned by bin hours fraction.
                let auxFansKWh = (resolvedAux.condenserFansPower.value(in: .kilowatt) * ratioRaw
                    + resolvedAux.evaporatorFansPower.value(in: .kilowatt)) * binHours
                let binDefrostKWh = defrostBaseKWh * (binHours / expectedHours)
                let auxEnergyKWh = auxFansKWh + binDefrostKWh
                let totalBinKWh = compEnergyKWh + auxEnergyKWh

                let compEnergy = try ElectricalEnergy.kWh(compEnergyKWh)
                let auxEnergy = try ElectricalEnergy.kWh(auxEnergyKWh)
                let totalBinEnergy = try ElectricalEnergy.kWh(totalBinKWh)

                let binCOP: COP? = totalBinEnergy.value(in: .kilowattHour) > 0.0
                    ? try binCoolingThermal / totalBinEnergy
                    : nil

                totalCoolingKWh += binCoolingThermal.value(in: .kilowattHour)
                totalCompressorKWh += compEnergyKWh
                totalAuxKWh += auxEnergyKWh

                binEvaluations.append(
                    M09BinEvaluation(
                        binId: bin.id,
                        label: bin.label,
                        ambientTemp: bin.ambientTemp,
                        duration: bin.duration,
                        condensingTempUsed: tCondUsed,
                        coolingLoad: binLoad,
                        availableCapacity: availableCapacity,
                        runtimeRatio: runtimeRatio,
                        thermalCoolingEnergy: binCoolingThermal,
                        compressorElectricalEnergy: compEnergy,
                        auxiliaryElectricalEnergy: auxEnergy,
                        totalElectricalEnergy: totalBinEnergy,
                        binCOP: binCOP,
                        envelopeWithinBounds: true
                    )
                )
            }

            let annualCooling = try ThermalEnergy.kWh(totalCoolingKWh)
            let compAnnual = try ElectricalEnergy.kWh(totalCompressorKWh)
            let auxAnnual = try ElectricalEnergy.kWh(totalAuxKWh)
            let totalAnnualEl = compAnnual + auxAnnual

            let compOnlyCOP: COP? = compAnnual.value(in: .kilowattHour) > 0.0
                ? try annualCooling / compAnnual
                : nil
            let seasonalCOP: COP? = totalAnnualEl.value(in: .kilowattHour) > 0.0
                ? try annualCooling / totalAnnualEl
                : nil

            if totalCoolingKWh <= 0.0 {
                trace.addWarning(
                    code: "M09_ZERO_ANNUAL_COOLING_ENERGY",
                    message: "Total annual cooling energy is 0 kWh_th; specific cooling cost is undefined."
                )
            }

            let annualCost = try effectiveRate.cost(for: totalAnnualEl)
            let annualCoolingMWh = annualCooling.value(in: .megawattHour)
            let specificCost: CurrencyAmount? = annualCoolingMWh > 0.0
                ? try CurrencyAmount(amount: annualCost.amount / annualCoolingMWh, currency: annualCost.currency)
                : nil

            trace.addStep(
                id: "M09-01",
                description: "Annual bin energy & cost integration",
                equation: "E_el = sum((P_comp,i * r_i + P_aux,i) * tau_i); SCOP = Q_th / E_el; Cost = E_el * Tariff",
                result: "Q_th=\(String(format: "%.1f", totalCoolingKWh)) kWh, E_el=\(String(format: "%.1f", totalAnnualEl.value(in: .kilowattHour))) kWh, SCOP=\(seasonalCOP.map { String(format: "%.2f", $0.rawValue) } ?? "n/a"), Cost=\(String(format: "%.2f", annualCost.amount)) \(annualCost.currency.rawValue)",
                sourceRef: "SP 131.13330 / EN 14825"
            )

            return trace.build(
                output: M09Output(
                    binEvaluations: binEvaluations,
                    annualCoolingEnergy: annualCooling,
                    compressorElectricalEnergy: compAnnual,
                    auxiliaryElectricalEnergy: auxAnnual,
                    annualElectricalEnergy: totalAnnualEl,
                    compressorOnlySeasonalCOP: compOnlyCOP,
                    seasonalCOP: seasonalCOP,
                    annualElectricityCost: annualCost,
                    specificCoolingCostPerMWh: specificCost
                )
            )
        } catch let err as UnitError {
            trace.addBlocker(code: "M09_UNIT_ERROR", message: err.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M09_UNEXPECTED_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func resolveCoolingLoad(
        bin: M09TemperatureBin,
        profile: M09CoolingLoadProfile
    ) throws -> ThermalPower {
        if let override = bin.coolingLoadOverride {
            return override
        }
        switch profile {
        case .constant(let q):
            return q
        case .ambientLinear(let designLoad, let designAmb, let balanceAmb, let minLoadFraction):
            let denom = (designAmb - balanceAmb).value(in: .kelvinDelta)
            let num = (bin.ambientTemp - balanceAmb).value(in: .kelvinDelta)
            let rawFrac = max(minLoadFraction.fraction, min(1.0, num / denom))
            return try ThermalPower.kW(designLoad.value(in: .kilowatt) * rawFrac)
        }
    }
}
