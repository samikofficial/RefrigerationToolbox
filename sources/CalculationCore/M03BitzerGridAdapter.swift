import CoreUnits
import EquipmentDatabase
import Foundation

/// Strictly typed request for `M03` real BITZER `KP-101-2-RUS` `(To, Tc)` rating-grid selection.
/// Zero extrapolation and zero hidden refrigerant substitution.
public struct M03BitzerGridRequest: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: CatalogRefrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let supplyFrequency: Frequency
    public let requiredCapacity: ThermalPower?
    public let parallelCount: Int
    public let candidateModels: [String]?

    public init(
        mode: CalculationMode = .fast,
        refrigerant: CatalogRefrigerant = .r410A,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        supplyFrequency: Frequency,
        requiredCapacity: ThermalPower? = nil,
        parallelCount: Int = 1,
        candidateModels: [String]? = nil
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.supplyFrequency = supplyFrequency
        self.requiredCapacity = requiredCapacity
        self.parallelCount = parallelCount
        self.candidateModels = candidateModels
    }
}

/// Ranked valid BITZER rating-grid candidate with full corner-citation provenance.
public struct M03BitzerGridCandidateResult: Sendable, Hashable, Codable {
    public let model: String
    public let parallelCount: Int
    public let singleCoolingCapacity: ThermalPower
    public let singlePowerInput: ElectricalPower
    public let totalCoolingCapacity: ThermalPower
    public let totalPowerInput: ElectricalPower
    public let cop: COP
    public let capacityMarginPercent: Percentage?
    public let ratingProvenance: BitzerRatingGridEvaluationResult

    public init(
        model: String,
        parallelCount: Int,
        singleCoolingCapacity: ThermalPower,
        singlePowerInput: ElectricalPower,
        totalCoolingCapacity: ThermalPower,
        totalPowerInput: ElectricalPower,
        cop: COP,
        capacityMarginPercent: Percentage?,
        ratingProvenance: BitzerRatingGridEvaluationResult
    ) {
        self.model = model
        self.parallelCount = parallelCount
        self.singleCoolingCapacity = singleCoolingCapacity
        self.singlePowerInput = singlePowerInput
        self.totalCoolingCapacity = totalCoolingCapacity
        self.totalPowerInput = totalPowerInput
        self.cop = cop
        self.capacityMarginPercent = capacityMarginPercent
        self.ratingProvenance = ratingProvenance
    }
}

public struct M03BitzerGridRejectedCandidate: Sendable, Hashable, Codable {
    public let model: String
    public let errorCode: String
    public let reason: String

    public init(model: String, errorCode: String, reason: String) {
        self.model = model
        self.errorCode = errorCode
        self.reason = reason
    }
}

public struct M03BitzerGridSelectionOutput: Sendable, Hashable, Codable {
    public let refrigerant: CatalogRefrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let accepted: [M03BitzerGridCandidateResult]
    public let rejected: [M03BitzerGridRejectedCandidate]

    public init(
        refrigerant: CatalogRefrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        accepted: [M03BitzerGridCandidateResult],
        rejected: [M03BitzerGridRejectedCandidate]
    ) {
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.accepted = accepted
        self.rejected = rejected
    }
}

/// Connects `BitzerRatingGridEvaluator` (`KP-101-2-RUS`, 256 verified points) directly into `M03` selection.
public enum M03BitzerGridAdapter {

    public static func select(
        request: M03BitzerGridRequest,
        evaluator: BitzerRatingGridEvaluator
    ) -> CalculationResult<M03BitzerGridSelectionOutput> {
        var trace = TraceBuilder(
            moduleId: .m03,
            mode: request.mode,
            thermoBackend: "BitzerRatingGrid(KP-101-2-RUS)"
        )
        trace.addInput("refrigerant", label: "Refrigerant", value: request.refrigerant.rawValue)
        trace.addInput(
            "evaporatingTemp",
            label: "Evaporating Temp (To)",
            value: String(format: "%.2f °C", request.evaporatingTemp.value(in: .celsius))
        )
        trace.addInput(
            "condensingTemp",
            label: "Condensing Temp (Tc)",
            value: String(format: "%.2f °C", request.condensingTemp.value(in: .celsius))
        )
        trace.addInput(
            "supplyFrequency",
            label: "Supply Frequency",
            value: String(format: "%.1f Hz", request.supplyFrequency.value(in: .hertz))
        )
        trace.addInput("parallelCount", label: "Parallel Units", value: "\(request.parallelCount)")
        if let reqCap = request.requiredCapacity {
            trace.addInput(
                "requiredCapacity",
                label: "Required Cooling Capacity",
                value: String(format: "%.2f kW", reqCap.value(in: .kilowatt))
            )
        }

        guard request.parallelCount >= 1 else {
            trace.addBlocker(
                code: "M03_INVALID_PARALLEL_COUNT",
                message: "parallelCount must be >= 1.",
                parameter: "parallelCount"
            )
            return trace.build(output: nil)
        }

        // Strict refrigerant check: zero hidden refrigerant substitution.
        guard request.refrigerant == .r410A else {
            trace.addBlocker(
                code: "M03_GRID_UNSUPPORTED_REFRIGERANT",
                message: "Verified BITZER KP-101-2-RUS rating grid contains R410A only; requested '\(request.refrigerant.rawValue)' cannot be substituted.",
                parameter: "refrigerant"
            )
            return trace.build(output: nil)
        }

        let modelsToEvaluate = request.candidateModels ?? evaluator.availableModels
        guard !modelsToEvaluate.isEmpty else {
            trace.addBlocker(
                code: "M03_NO_MODELS_TO_EVALUATE",
                message: "No BITZER models supplied or available in the rating grid.",
                parameter: "candidateModels"
            )
            return trace.build(output: nil)
        }

        var accepted: [M03BitzerGridCandidateResult] = []
        var rejected: [M03BitzerGridRejectedCandidate] = []
        var seenSources: Set<String> = []

        for model in modelsToEvaluate {
            do {
                let eval = try evaluator.evaluate(
                    model: model,
                    refrigerant: request.refrigerant,
                    frequency: request.supplyFrequency,
                    evaporatingTemp: request.evaporatingTemp,
                    condensingTemp: request.condensingTemp
                )

                let totalQoW = eval.coolingCapacity.value(in: .watt) * Double(request.parallelCount)
                let totalPeW = eval.powerInput.value(in: .watt) * Double(request.parallelCount)
                let totalQo = try ThermalPower.watt(totalQoW)
                let totalPe = try ElectricalPower.watt(totalPeW)

                var marginPct: Percentage?
                if let reqCap = request.requiredCapacity {
                    let reqW = reqCap.value(in: .watt)
                    if totalQoW + 1e-9 < reqW {
                        rejected.append(
                            M03BitzerGridRejectedCandidate(
                                model: model,
                                errorCode: "M03_INSUFFICIENT_CAPACITY",
                                reason: String(
                                    format: "Total capacity %.2f kW (%d unit(s)) is below required %.2f kW.",
                                    totalQoW / 1000.0,
                                    request.parallelCount,
                                    reqW / 1000.0
                                )
                            )
                        )
                        continue
                    }
                    let rawPct = ((totalQoW - reqW) / reqW) * 100.0
                    marginPct = try? Percentage(percent: max(0.0, min(100.0, rawPct)))
                }

                if seenSources.insert(eval.sourceId).inserted {
                    trace.addSource(
                        SourceCitation(
                            sourceId: eval.sourceId,
                            documentCode: "BITZER KP-101-2-RUS",
                            version: "KP-101-2-RUS",
                            sectionOrPage: eval.cornerCitations.first.flatMap { $0.page.map { "p.\($0)" } }
                        )
                    )
                }

                accepted.append(
                    M03BitzerGridCandidateResult(
                        model: model,
                        parallelCount: request.parallelCount,
                        singleCoolingCapacity: eval.coolingCapacity,
                        singlePowerInput: eval.powerInput,
                        totalCoolingCapacity: totalQo,
                        totalPowerInput: totalPe,
                        cop: eval.cop,
                        capacityMarginPercent: marginPct,
                        ratingProvenance: eval
                    )
                )
            } catch let dbError as EquipmentDatabaseError {
                let code: String
                switch dbError {
                case .outOfPolynomialBounds: code = "M03_OUT_OF_GRID_BOUNDS"
                case .envelopeMismatch: code = "M03_ENVELOPE_OR_NOTCH_MISMATCH"
                case .unsupportedFrequency: code = "M03_UNSUPPORTED_FREQUENCY"
                default: code = "M03_GRID_EVALUATION_ERROR"
                }
                rejected.append(
                    M03BitzerGridRejectedCandidate(
                        model: model,
                        errorCode: code,
                        reason: dbError.localizedDescription
                    )
                )
            } catch {
                rejected.append(
                    M03BitzerGridRejectedCandidate(
                        model: model,
                        errorCode: "M03_UNEXPECTED_ERROR",
                        reason: error.localizedDescription
                    )
                )
            }
        }

        // Rank by COP descending, then smallest capacity overshoot ascending
        accepted.sort { lhs, rhs in
            if abs(lhs.cop.rawValue - rhs.cop.rawValue) > 1e-6 {
                return lhs.cop.rawValue > rhs.cop.rawValue
            }
            return lhs.totalCoolingCapacity.value(in: .watt) < rhs.totalCoolingCapacity.value(in: .watt)
        }

        trace.addStep(
            id: "M03-BITZER-GRID-01",
            description: "Bilinear evaluation across verified BITZER R410A rating grid (zero extrapolation)",
            equation: "Qo_total = n * Qo_grid(To, Tc); COP = Qo / Pe",
            result: "accepted=\(accepted.count), rejected=\(rejected.count)",
            sourceRef: "bitzer-kp-101-rus"
        )

        guard !accepted.isEmpty else {
            trace.addBlocker(
                code: "M03_NO_VALID_BITZER_CANDIDATE",
                message: "No BITZER R410A model satisfied the operating point and capacity requirements (\(rejected.count) rejected)."
            )
            return trace.build(output: nil)
        }

        let output = M03BitzerGridSelectionOutput(
            refrigerant: request.refrigerant,
            evaporatingTemp: request.evaporatingTemp,
            condensingTemp: request.condensingTemp,
            accepted: accepted,
            rejected: rejected
        )
        return trace.build(output: output)
    }
}
