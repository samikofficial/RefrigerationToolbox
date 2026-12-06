import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine

/// Suction condition specification for `M03` compressor selection.
public enum M03SuctionCondition: Sendable, Hashable, Codable {
    case suctionGasTemperature(Temperature)
    case superheat(useful: TemperatureDelta, suctionLine: TemperatureDelta)
}

/// Complete catalog bundle for one candidate compressor evaluated by `M03`.
public struct M03CompressorCandidateData: Sendable, Hashable, Codable {
    public let compressor: CompressorRecord
    public let envelope: OperatingEnvelopeRecord
    public let capacityPolynomial: PolynomialRecord
    public let powerPolynomial: PolynomialRecord
    public let massFlowPolynomial: PolynomialRecord?
    public let currentPolynomial: PolynomialRecord?
    public let dataSource: DataSourceRecord?

    public init(
        compressor: CompressorRecord,
        envelope: OperatingEnvelopeRecord,
        capacityPolynomial: PolynomialRecord,
        powerPolynomial: PolynomialRecord,
        massFlowPolynomial: PolynomialRecord? = nil,
        currentPolynomial: PolynomialRecord? = nil,
        dataSource: DataSourceRecord? = nil
    ) {
        self.compressor = compressor
        self.envelope = envelope
        self.capacityPolynomial = capacityPolynomial
        self.powerPolynomial = powerPolynomial
        self.massFlowPolynomial = massFlowPolynomial
        self.currentPolynomial = currentPolynomial
        self.dataSource = dataSource
    }
}

/// Strictly typed inputs for `M03` Compressor Selection & Operating Envelope Check.
public struct M03SelectionInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let evapTempReference: TemperatureReference?
    public let condensingTemp: Temperature
    public let condTempReference: TemperatureReference?
    public let suctionCondition: M03SuctionCondition
    public let subcooling: TemperatureDelta
    public let requiredCapacity: ThermalPower?
    public let supplyFrequency: Frequency
    public let isVfdOperation: Bool
    public let parallelCount: Int
    public let providedCoolingMethods: Set<String>
    public let atmosphericReference: AtmosphericReference
    public let candidates: [M03CompressorCandidateData]

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        evapTempReference: TemperatureReference? = nil,
        condensingTemp: Temperature,
        condTempReference: TemperatureReference? = nil,
        suctionCondition: M03SuctionCondition,
        subcooling: TemperatureDelta,
        requiredCapacity: ThermalPower? = nil,
        supplyFrequency: Frequency,
        isVfdOperation: Bool = false,
        parallelCount: Int = 1,
        providedCoolingMethods: Set<String> = [],
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        candidates: [M03CompressorCandidateData]
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.evapTempReference = evapTempReference
        self.condensingTemp = condensingTemp
        self.condTempReference = condTempReference
        self.suctionCondition = suctionCondition
        self.subcooling = subcooling
        self.requiredCapacity = requiredCapacity
        self.supplyFrequency = supplyFrequency
        self.isVfdOperation = isVfdOperation
        self.parallelCount = parallelCount
        self.providedCoolingMethods = providedCoolingMethods
        self.atmosphericReference = atmosphericReference
        self.candidates = candidates
    }
}

/// Verified valid compressor selection result.
public struct M03AcceptedCandidate: Sendable, Hashable, Codable {
    public let compressorId: String
    public let manufacturer: Manufacturer
    public let model: String
    public let motorVersion: MotorVersion
    public let sstUsedInPolynomial: Temperature
    public let sdtUsedInPolynomial: Temperature
    public let coolingCapacityPerUnit: ThermalPower
    public let totalCoolingCapacity: ThermalPower
    public let powerInputPerUnit: ElectricalPower
    public let totalPowerInput: ElectricalPower
    public let massFlowPerUnit: MassFlow?
    public let operatingCurrentPerUnit: ElectricCurrent?
    public let cop: COP
    public let capacityMatchRatio: DimensionlessRatio?
    public let envelopeEvaluation: EnvelopeEvaluationResult
    public let correctionApplied: Bool
    public let sourceId: String

    public init(
        compressorId: String,
        manufacturer: Manufacturer,
        model: String,
        motorVersion: MotorVersion,
        sstUsedInPolynomial: Temperature,
        sdtUsedInPolynomial: Temperature,
        coolingCapacityPerUnit: ThermalPower,
        totalCoolingCapacity: ThermalPower,
        powerInputPerUnit: ElectricalPower,
        totalPowerInput: ElectricalPower,
        massFlowPerUnit: MassFlow?,
        operatingCurrentPerUnit: ElectricCurrent?,
        cop: COP,
        capacityMatchRatio: DimensionlessRatio?,
        envelopeEvaluation: EnvelopeEvaluationResult,
        correctionApplied: Bool,
        sourceId: String
    ) {
        self.compressorId = compressorId
        self.manufacturer = manufacturer
        self.model = model
        self.motorVersion = motorVersion
        self.sstUsedInPolynomial = sstUsedInPolynomial
        self.sdtUsedInPolynomial = sdtUsedInPolynomial
        self.coolingCapacityPerUnit = coolingCapacityPerUnit
        self.totalCoolingCapacity = totalCoolingCapacity
        self.powerInputPerUnit = powerInputPerUnit
        self.totalPowerInput = totalPowerInput
        self.massFlowPerUnit = massFlowPerUnit
        self.operatingCurrentPerUnit = operatingCurrentPerUnit
        self.cop = cop
        self.capacityMatchRatio = capacityMatchRatio
        self.envelopeEvaluation = envelopeEvaluation
        self.correctionApplied = correctionApplied
        self.sourceId = sourceId
    }
}

/// Candidate rejected by operating envelope, polynomial bounds (zero extrapolation), or metadata mismatch.
public struct M03RejectedCandidate: Sendable, Hashable, Codable {
    public let compressorId: String
    public let model: String
    public let reasons: [String]

    public init(compressorId: String, model: String, reasons: [String]) {
        self.compressorId = compressorId
        self.model = model
        self.reasons = reasons
    }
}

public struct M03SelectionOutput: Sendable, Hashable, Codable {
    public let acceptedCandidates: [M03AcceptedCandidate]
    public let rejectedCandidates: [M03RejectedCandidate]

    public init(
        acceptedCandidates: [M03AcceptedCandidate],
        rejectedCandidates: [M03RejectedCandidate]
    ) {
        self.acceptedCandidates = acceptedCandidates
        self.rejectedCandidates = rejectedCandidates
    }
}

/// `M03` Compressor Selection & Operating Envelope Checker.
/// Strictly prohibits polynomial extrapolation outside verified operating envelopes and polynomial bounds (AGENTS.md §2.5).
public enum M03CompressorSelector {
    public static func select(
        input: M03SelectionInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M03SelectionOutput> {
        var trace = TraceBuilder(
            moduleId: .m03,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("evaporatingTemp", label: "Evaporating temp", value: "\(input.evaporatingTemp.value(in: .celsius)) °C")
        trace.addInput("condensingTemp", label: "Condensing temp", value: "\(input.condensingTemp.value(in: .celsius)) °C")
        trace.addInput("supplyFrequency", label: "Supply frequency", value: "\(input.supplyFrequency.value(in: .hertz)) Hz")
        trace.addInput("parallelCount", label: "Parallel compressors", value: "\(input.parallelCount)")

        if input.parallelCount < 1 {
            trace.addBlocker(code: "M03_INVALID_PARALLEL_COUNT", message: "parallelCount must be >= 1.", parameter: "parallelCount")
        }
        if input.subcooling < .zero {
            trace.addBlocker(code: "M03_NEGATIVE_SUBCOOLING", message: "subcooling must be >= 0 ΔK.", parameter: "subcooling")
        }
        if let reqCap = input.requiredCapacity, reqCap <= .zero {
            trace.addBlocker(code: "M03_NON_POSITIVE_CAPACITY", message: "requiredCapacity must be > 0 kW when specified.", parameter: "requiredCapacity")
        }

        let resolvedEvapRef: TemperatureReference
        if let r = input.evapTempReference {
            resolvedEvapRef = r
        } else if input.mode == .fast {
            resolvedEvapRef = RatingStandard.en12900.defaultReference
            trace.addAssumption(
                parameter: "evapTempReference",
                value: resolvedEvapRef.rawValue,
                justification: "EN 12900 / BITZER rating binds evaporating temperature to dewPoint.",
                normativeBasis: "EN 12900 / bitzer-hermann-notes.md §1"
            )
        } else {
            resolvedEvapRef = .dewPoint
            trace.addBlocker(code: "M03_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit evapTempReference.", parameter: "evapTempReference")
        }

        let resolvedCondRef: TemperatureReference
        if let r = input.condTempReference {
            resolvedCondRef = r
        } else if input.mode == .fast {
            resolvedCondRef = RatingStandard.en12900.defaultReference
            trace.addAssumption(
                parameter: "condTempReference",
                value: resolvedCondRef.rawValue,
                justification: "EN 12900 / BITZER rating binds condensing temperature to dewPoint.",
                normativeBasis: "EN 12900 / bitzer-hermann-notes.md §1"
            )
        } else {
            resolvedCondRef = .dewPoint
            trace.addBlocker(code: "M03_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit condTempReference.", parameter: "condTempReference")
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            let evapSat = try thermo.saturationPressures(
                refrigerant: input.refrigerant,
                at: input.evaporatingTemp,
                reference: resolvedEvapRef
            )
            let condSat = try thermo.saturationPressures(
                refrigerant: input.refrigerant,
                at: input.condensingTemp,
                reference: resolvedCondRef
            )

            guard condSat.pressure > evapSat.pressure else {
                trace.addBlocker(
                    code: "M03_INVALID_PRESSURE_ORDER",
                    message: "Condensing pressure must exceed evaporating pressure."
                )
                return trace.build(output: nil)
            }

            // Compute actual suction gas temperature & total superheat relative to dewPoint (Q=1)
            let actualSuctionTemp: Temperature
            let totalSuperheat: TemperatureDelta
            let usefulSuperheat: TemperatureDelta
            switch input.suctionCondition {
            case .suctionGasTemperature(let tSg):
                actualSuctionTemp = tSg
                totalSuperheat = tSg - evapSat.dewTemp
                usefulSuperheat = totalSuperheat
            case .superheat(let useful, let suctionLine):
                guard useful >= .zero, suctionLine >= .zero else {
                    trace.addBlocker(
                        code: "M03_NEGATIVE_SUPERHEAT",
                        message: "Useful and suction-line superheat must both be >= 0 ΔK.",
                        parameter: "suctionCondition"
                    )
                    return trace.build(output: nil)
                }
                usefulSuperheat = useful
                totalSuperheat = useful + suctionLine
                actualSuctionTemp = try evapSat.dewTemp + totalSuperheat
            }

            if totalSuperheat < .zero {
                trace.addBlocker(
                    code: "M03_WET_SUCTION",
                    message: "Suction gas temperature is below dewPoint (\(totalSuperheat.value(in: .kelvinDelta)) ΔK < 0); wet compression prohibited.",
                    parameter: "suctionCondition"
                )
                return trace.build(output: nil)
            }

            let actualSuctionState: ThermodynamicState
            if totalSuperheat == .zero {
                actualSuctionState = try thermo.stateFromPQ(
                    refrigerant: input.refrigerant,
                    pressure: evapSat.pressure,
                    quality: .saturatedVapor
                )
            } else {
                actualSuctionState = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: evapSat.pressure,
                    temperature: actualSuctionTemp
                )
            }

            let actualEvapOutState: ThermodynamicState
            if usefulSuperheat == .zero {
                actualEvapOutState = try thermo.stateFromPQ(
                    refrigerant: input.refrigerant,
                    pressure: evapSat.pressure,
                    quality: .saturatedVapor
                )
            } else {
                actualEvapOutState = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: evapSat.pressure,
                    temperature: try evapSat.dewTemp + usefulSuperheat
                )
            }

            let actualLiquidState: ThermodynamicState
            if input.subcooling == .zero {
                actualLiquidState = try thermo.stateFromPQ(
                    refrigerant: input.refrigerant,
                    pressure: condSat.pressure,
                    quality: .saturatedLiquid
                )
            } else {
                actualLiquidState = try thermo.stateFromPT(
                    refrigerant: input.refrigerant,
                    pressure: condSat.pressure,
                    temperature: try condSat.bubbleTemp - input.subcooling
                )
            }

            var accepted: [M03AcceptedCandidate] = []
            var rejected: [M03RejectedCandidate] = []

            for candidate in input.candidates {
                if let ds = candidate.dataSource {
                    trace.addSource(
                        SourceCitation(
                            sourceId: ds.sourceId,
                            documentCode: ds.documentCode,
                            version: ds.version,
                            sha256: ds.sha256
                        )
                    )
                    if ds.verificationStatus != .verified {
                        trace.addWarning(
                            code: "M03_UNVERIFIED_SOURCE",
                            message: "Catalog source '\(ds.sourceId)' for \(candidate.compressor.model) has status '\(ds.verificationStatus.rawValue)'."
                        )
                    }
                } else {
                    trace.addSource(
                        SourceCitation(
                            sourceId: candidate.compressor.sourceId,
                            documentCode: "Catalog compressor \(candidate.compressor.model)"
                        )
                    )
                }

                // Enforce strict refrigerant identity and polynomial/envelope ownership inside per-candidate do/catch
                do {
                    guard candidate.envelope.refrigerant.rawValue == input.refrigerant.rawValue else {
                        throw EquipmentDatabaseError.invalidRecord(
                            "Envelope refrigerant \(candidate.envelope.refrigerant.rawValue) does not match requested \(input.refrigerant.rawValue)."
                        )
                    }
                    try validatePolynomial(
                        candidate.capacityPolynomial,
                        expectedMetric: .coolingCapacity,
                        compressorId: candidate.compressor.compressorId,
                        refrigerant: input.refrigerant
                    )
                    try validatePolynomial(
                        candidate.powerPolynomial,
                        expectedMetric: .powerInput,
                        compressorId: candidate.compressor.compressorId,
                        refrigerant: input.refrigerant
                    )
                    if let mPoly = candidate.massFlowPolynomial {
                        try validatePolynomial(
                            mPoly,
                            expectedMetric: .massFlow,
                            compressorId: candidate.compressor.compressorId,
                            refrigerant: input.refrigerant
                        )
                    }
                    if let iPoly = candidate.currentPolynomial {
                        try validatePolynomial(
                            iPoly,
                            expectedMetric: .current,
                            compressorId: candidate.compressor.compressorId,
                            refrigerant: input.refrigerant
                        )
                    }

                    let envEvapTemp = evapSat.temperature(for: toThermoRef(candidate.envelope.refTempType))
                    let envCondTemp = condSat.temperature(for: toThermoRef(candidate.envelope.refTempType))

                    let envEval = try OperatingEnvelopeEvaluator.evaluate(
                        envelope: candidate.envelope,
                        compressor: candidate.compressor,
                        input: EnvelopeEvaluationInput(
                            tEvap: envEvapTemp,
                            tCond: envCondTemp,
                            pEvap: evapSat.pressure,
                            pCond: condSat.pressure,
                            suctionSuperheat: totalSuperheat,
                            suctionGasTemp: actualSuctionTemp,
                            dischargeTemp: nil,
                            frequency: input.supplyFrequency,
                            isVfdOperation: input.isVfdOperation,
                            providedCoolingMethods: input.providedCoolingMethods,
                            atmosphericReference: input.atmosphericReference
                        )
                    )

                    // Strictly NO polynomial evaluation if operating envelope rejects the point!
                    guard envEval.isAllowed else {
                        rejected.append(
                            M03RejectedCandidate(
                                compressorId: candidate.compressor.compressorId,
                                model: candidate.compressor.model,
                                reasons: envEval.violations
                            )
                        )
                        continue
                    }

                    let polyEvapTemp = evapSat.temperature(for: toThermoRef(candidate.capacityPolynomial.refTempType))
                    let polyCondTemp = condSat.temperature(for: toThermoRef(candidate.capacityPolynomial.refTempType))
                    let powerPolyEvapTemp = evapSat.temperature(for: toThermoRef(candidate.powerPolynomial.refTempType))
                    let powerPolyCondTemp = condSat.temperature(for: toThermoRef(candidate.powerPolynomial.refTempType))

                    guard case .coolingCapacity(let qRated) = try PolynomialEvaluator.evaluate(
                        candidate.capacityPolynomial,
                        tEvap: polyEvapTemp,
                        tCond: polyCondTemp,
                        frequency: input.supplyFrequency
                    ) else {
                        continue
                    }

                    guard case .powerInput(let pRated) = try PolynomialEvaluator.evaluate(
                        candidate.powerPolynomial,
                        tEvap: powerPolyEvapTemp,
                        tCond: powerPolyCondTemp,
                        frequency: input.supplyFrequency
                    ) else {
                        continue
                    }

                    var mRated: MassFlow? = nil
                    if let mPoly = candidate.massFlowPolynomial {
                        let mEvap = evapSat.temperature(for: toThermoRef(mPoly.refTempType))
                        let mCond = condSat.temperature(for: toThermoRef(mPoly.refTempType))
                        if case .massFlow(let mf) = try PolynomialEvaluator.evaluate(
                            mPoly,
                            tEvap: mEvap,
                            tCond: mCond,
                            frequency: input.supplyFrequency
                        ) {
                            mRated = mf
                        }
                    }

                    var iRated: ElectricCurrent? = nil
                    if let iPoly = candidate.currentPolynomial {
                        let iEvap = evapSat.temperature(for: toThermoRef(iPoly.refTempType))
                        let iCond = condSat.temperature(for: toThermoRef(iPoly.refTempType))
                        if case .current(let curr) = try PolynomialEvaluator.evaluate(
                            iPoly,
                            tEvap: iEvap,
                            tCond: iCond,
                            frequency: input.supplyFrequency
                        ) {
                            iRated = curr
                        }
                    }

                    // Check if thermodynamic correction vs polynomial rating conditions is needed
                    let (qCorrected, mCorrected, correctionApplied) = try applySuctionAndSubcoolingCorrection(
                        ratedCapacity: qRated,
                        ratedMassFlow: mRated,
                        polynomial: candidate.capacityPolynomial,
                        evapSat: evapSat,
                        condSat: condSat,
                        actualSuctionState: actualSuctionState,
                        actualEvapOutState: actualEvapOutState,
                        actualLiquidState: actualLiquidState,
                        thermo: thermo
                    )

                    if correctionApplied {
                        trace.addWarning(
                            code: "M03_RATING_CONDITION_CORRECTION",
                            message: "Applied thermodynamic density/enthalpy ratio correction for \(candidate.compressor.model) relative to \(candidate.capacityPolynomial.ratingConditionCode)."
                        )
                    }
                    for envWarn in envEval.warnings {
                        trace.addWarning(code: "M03_ENVELOPE_REQUIREMENT", message: "\(candidate.compressor.model): \(envWarn)")
                    }

                    let totalQ = try ThermalPower.watt(qCorrected.value(in: .watt) * Double(input.parallelCount))
                    let totalP = try ElectricalPower.watt(pRated.value(in: .watt) * Double(input.parallelCount))
                    let cop = try totalQ / totalP

                    var matchRatio: DimensionlessRatio? = nil
                    if let reqCap = input.requiredCapacity {
                        let ratio = totalQ.value(in: .watt) / reqCap.value(in: .watt)
                        matchRatio = try DimensionlessRatio(rawRatio: ratio)
                    }

                    accepted.append(
                        M03AcceptedCandidate(
                            compressorId: candidate.compressor.compressorId,
                            manufacturer: candidate.compressor.manufacturer,
                            model: candidate.compressor.model,
                            motorVersion: candidate.compressor.motorVersion,
                            sstUsedInPolynomial: polyEvapTemp,
                            sdtUsedInPolynomial: polyCondTemp,
                            coolingCapacityPerUnit: qCorrected,
                            totalCoolingCapacity: totalQ,
                            powerInputPerUnit: pRated,
                            totalPowerInput: totalP,
                            massFlowPerUnit: mCorrected,
                            operatingCurrentPerUnit: iRated,
                            cop: cop,
                            capacityMatchRatio: matchRatio,
                            envelopeEvaluation: envEval,
                            correctionApplied: correctionApplied,
                            sourceId: candidate.compressor.sourceId
                        )
                    )
                } catch let dbErr as EquipmentDatabaseError {
                    rejected.append(
                        M03RejectedCandidate(
                            compressorId: candidate.compressor.compressorId,
                            model: candidate.compressor.model,
                            reasons: [dbErr.localizedDescription]
                        )
                    )
                }
            }

            if accepted.isEmpty {
                trace.addWarning(
                    code: "M03_NO_VALID_CANDIDATES",
                    message: "No candidate compressor satisfied operating envelope and polynomial bounds without extrapolation."
                )
            }

            // Rank candidates by closest capacity match above target (or highest COP)
            let sortedAccepted: [M03AcceptedCandidate]
            if let reqCap = input.requiredCapacity {
                sortedAccepted = accepted.sorted { lhs, rhs in
                    let lDiff = abs(lhs.totalCoolingCapacity.value(in: .watt) - reqCap.value(in: .watt))
                    let rDiff = abs(rhs.totalCoolingCapacity.value(in: .watt) - reqCap.value(in: .watt))
                    return lDiff < rDiff
                }
            } else {
                sortedAccepted = accepted.sorted { $0.cop > $1.cop }
            }

            trace.addStep(
                id: "M03_SELECTION_SUMMARY",
                description: "Evaluated compressor candidates against envelopes and EN 12900/AHRI 540 polynomials",
                equation: "Accepted if within polygon, ΔP, Π, SH, and polynomial [To, Tc] bounds",
                result: "accepted=\(sortedAccepted.count), rejected=\(rejected.count)"
            )

            return trace.build(
                output: M03SelectionOutput(
                    acceptedCandidates: sortedAccepted,
                    rejectedCandidates: rejected
                )
            )
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M03_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M03_EVALUATION_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func validatePolynomial(
        _ polynomial: PolynomialRecord,
        expectedMetric: PolynomialMetricType,
        compressorId: String,
        refrigerant: Refrigerant
    ) throws {
        guard polynomial.compressorId == compressorId else {
            throw EquipmentDatabaseError.invalidRecord(
                "Polynomial '\(polynomial.polynomialId)' compressorId '\(polynomial.compressorId)' does not match '\(compressorId)'."
            )
        }
        guard polynomial.refrigerant.rawValue == refrigerant.rawValue else {
            throw EquipmentDatabaseError.invalidRecord(
                "Polynomial '\(polynomial.polynomialId)' refrigerant \(polynomial.refrigerant.rawValue) does not match \(refrigerant.rawValue)."
            )
        }
        guard polynomial.metricType == expectedMetric else {
            throw EquipmentDatabaseError.invalidRecord(
                "Polynomial '\(polynomial.polynomialId)' metric \(polynomial.metricType.rawValue) does not match expected \(expectedMetric.rawValue)."
            )
        }
    }

    private static func toThermoRef(_ ref: ReferenceTemperatureType) -> TemperatureReference {
        switch ref {
        case .dewPoint: return .dewPoint
        case .bubblePoint: return .bubblePoint
        case .midpoint: return .midpoint
        }
    }

    private static func applySuctionAndSubcoolingCorrection(
        ratedCapacity: ThermalPower,
        ratedMassFlow: MassFlow?,
        polynomial: PolynomialRecord,
        evapSat: SaturationPair,
        condSat: SaturationPair,
        actualSuctionState: ThermodynamicState,
        actualEvapOutState: ThermodynamicState,
        actualLiquidState: ThermodynamicState,
        thermo: any ThermoProvider
    ) throws -> (ThermalPower, MassFlow?, Bool) {
        let ratedSuctionTemp: Temperature
        switch polynomial.suctionCondition {
        case .suctionGasTemperature(let tSg):
            ratedSuctionTemp = tSg
        case .superheat(let sh):
            ratedSuctionTemp = try evapSat.dewTemp + sh
        }

        let ratedLiquidTemp = try condSat.bubbleTemp - polynomial.ratingSubcooling
        let sameSuction = abs((actualSuctionState.temperature - ratedSuctionTemp).value(in: .kelvinDelta)) <= 1e-3
        let sameEvapOut = abs((actualEvapOutState.temperature - ratedSuctionTemp).value(in: .kelvinDelta)) <= 1e-3
        let sameLiquid = abs((actualLiquidState.temperature - ratedLiquidTemp).value(in: .kelvinDelta)) <= 1e-3

        if sameSuction && sameEvapOut && sameLiquid {
            return (ratedCapacity, ratedMassFlow, false)
        }

        let ratedSuctionDeltaK = (ratedSuctionTemp - evapSat.dewTemp).value(in: .kelvinDelta)
        if ratedSuctionDeltaK < -1e-6 {
            throw EquipmentDatabaseError.invalidRecord(
                "Polynomial rating suction temperature (\(ratedSuctionTemp.value(in: .celsius)) °C) is below evaporating dewPoint (\(evapSat.dewTemp.value(in: .celsius)) °C)."
            )
        }

        let ratedSuctionState: ThermodynamicState
        if abs(ratedSuctionDeltaK) <= 1e-6 {
            ratedSuctionState = try thermo.stateFromPQ(
                refrigerant: actualSuctionState.refrigerant,
                pressure: evapSat.pressure,
                quality: .saturatedVapor
            )
        } else {
            ratedSuctionState = try thermo.stateFromPT(
                refrigerant: actualSuctionState.refrigerant,
                pressure: evapSat.pressure,
                temperature: ratedSuctionTemp
            )
        }
        let ratedLiquidState: ThermodynamicState
        if polynomial.ratingSubcooling == .zero {
            ratedLiquidState = try thermo.stateFromPQ(
                refrigerant: actualSuctionState.refrigerant,
                pressure: condSat.pressure,
                quality: .saturatedLiquid
            )
        } else {
            ratedLiquidState = try thermo.stateFromPT(
                refrigerant: actualSuctionState.refrigerant,
                pressure: condSat.pressure,
                temperature: ratedLiquidTemp
            )
        }

        let densityRatio = actualSuctionState.density.value(in: .kgPerCubicMeter) /
            ratedSuctionState.density.value(in: .kgPerCubicMeter)
        let dhRated = (ratedSuctionState.enthalpy - ratedLiquidState.enthalpy).value(in: .joulePerKg)
        let dhActual = (actualEvapOutState.enthalpy - actualLiquidState.enthalpy).value(in: .joulePerKg)

        guard dhRated > 0.0, dhActual > 0.0 else {
            throw EquipmentDatabaseError.invalidRecord(
                "Non-positive cycle enthalpy difference during rating correction (dhRated=\(dhRated) J/kg, dhActual=\(dhActual) J/kg)."
            )
        }

        let qCorrected = try ThermalPower.watt(ratedCapacity.value(in: .watt) * densityRatio * (dhActual / dhRated))
        let mCorrected: MassFlow?
        if let mR = ratedMassFlow {
            mCorrected = try MassFlow.kgPerSecond(mR.value(in: .kgPerSecond) * densityRatio)
        } else {
            mCorrected = nil
        }

        return (qCorrected, mCorrected, true)
    }
}
