import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Standard EN 12735-1 / ASTM B280 ACR Copper Pipe Catalog (Zero Bare Double)

public struct StandardCopperPipeSize: Sendable, Hashable, Codable {
    public let nominalInch: String
    public let outerDiameter: Length
    public let wallThickness: Length
    public let innerDiameter: Length
    public let sourceCitation: SourceCitation

    public init(
        nominalInch: String,
        outerDiameter: Length,
        wallThickness: Length,
        sourceCitation: SourceCitation
    ) throws {
        let odMm = outerDiameter.value(in: .millimeter)
        let wallMm = wallThickness.value(in: .millimeter)
        let idMm = odMm - 2.0 * wallMm
        guard idMm > 0 else {
            throw UnitError.nonPositiveQuantity(quantity: "InnerDiameter", value: idMm)
        }
        self.nominalInch = nominalInch
        self.outerDiameter = outerDiameter
        self.wallThickness = wallThickness
        self.innerDiameter = try Length(value: idMm, unit: .millimeter)
        self.sourceCitation = sourceCitation
    }

    public static let en12735Citation = SourceCitation(
        sourceId: "en-12735-1",
        documentCode: "EN 12735-1 / ASTM B280",
        version: "ACR",
        sectionOrPage: "Seamless copper tubes for air conditioning and refrigeration"
    )

    /// Standard ACR seamless copper sizes `1/4"` through `3 1/8"` (OD × wall thickness, mm).
    public static let standardACRSizes: [StandardCopperPipeSize] = {
        let raw: [(String, Double, Double)] = [
            ("1/4\"",   6.35,  0.76),
            ("3/8\"",   9.52,  0.81),
            ("1/2\"",   12.70, 0.89),
            ("5/8\"",   15.88, 0.89),
            ("3/4\"",   19.05, 0.89),
            ("7/8\"",   22.22, 1.14),
            ("1 1/8\"", 28.58, 1.27),
            ("1 3/8\"", 34.92, 1.40),
            ("1 5/8\"", 41.28, 1.52),
            ("2 1/8\"", 53.98, 1.78),
            ("2 5/8\"", 66.68, 2.03),
            ("3 1/8\"", 79.38, 2.29)
        ]
        return raw.compactMap { (nom, od, wall) in
            try? StandardCopperPipeSize(
                nominalInch: nom,
                outerDiameter: try Length(value: od, unit: .millimeter),
                wallThickness: try Length(value: wall, unit: .millimeter),
                sourceCitation: en12735Citation
            )
        }
    }()
}

// MARK: - Advisor Input & Output Models

public struct PipeSizingRequest: Sendable, Hashable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let role: M05LineRole
    public let massFlow: MassFlow
    public let suctionState: ThermodynamicState
    public let dischargeState: ThermodynamicState
    public let liquidState: ThermodynamicState
    public let straightLength: Length
    public let verticalLift: Length
    public let minLoadRatio: Percentage?
    public let maxSatTempDrop: TemperatureDelta?
    public let maxPressureDrop: PressureDelta?
    public let minOilReturnVelocityRiser: Velocity?
    public let candidateSizes: [StandardCopperPipeSize]

    public init(
        mode: CalculationMode = .fast,
        refrigerant: Refrigerant,
        role: M05LineRole,
        massFlow: MassFlow,
        suctionState: ThermodynamicState,
        dischargeState: ThermodynamicState,
        liquidState: ThermodynamicState,
        straightLength: Length,
        verticalLift: Length,
        minLoadRatio: Percentage? = nil,
        maxSatTempDrop: TemperatureDelta? = nil,
        maxPressureDrop: PressureDelta? = nil,
        minOilReturnVelocityRiser: Velocity? = nil,
        candidateSizes: [StandardCopperPipeSize] = StandardCopperPipeSize.standardACRSizes
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.role = role
        self.massFlow = massFlow
        self.suctionState = suctionState
        self.dischargeState = dischargeState
        self.liquidState = liquidState
        self.straightLength = straightLength
        self.verticalLift = verticalLift
        self.minLoadRatio = minLoadRatio
        self.maxSatTempDrop = maxSatTempDrop
        self.maxPressureDrop = maxPressureDrop
        self.minOilReturnVelocityRiser = minOilReturnVelocityRiser
        self.candidateSizes = candidateSizes
    }
}

public struct PipeSizingCandidateEvaluation: Sendable, Hashable, Codable {
    public let size: StandardCopperPipeSize
    public let velocityFullLoad: Velocity?
    public let velocityMinLoad: Velocity?
    public let pressureDrop: PressureDelta?
    public let equivalentSatTempDrop: TemperatureDelta?
    public let oilReturnStatus: M05OilReturnStatus
    public let isCompliant: Bool
    public let rejectionReasons: [String]
}

public struct PipeSizingRecommendationOutput: Sendable, Hashable, Codable {
    public let role: M05LineRole
    public let refrigerant: Refrigerant
    public let recommendedSize: StandardCopperPipeSize
    public let recommendedEvaluation: PipeSizingCandidateEvaluation
    public let allEvaluations: [PipeSizingCandidateEvaluation]
}

// MARK: - Advisor Engine

/// Evaluates standard `EN 12735-1` / `ASTM B280` ACR copper pipe sizes through `M05ExpansionAndPipingCalculator`
/// and selects the smallest compliant diameter (zero extrapolation, strict `R717` copper blocker).
public enum PipeSizingAdvisor {

    public static func recommendStandardCopperPipe(
        request: PipeSizingRequest,
        thermo: ThermoProvider
    ) -> CalculationResult<PipeSizingRecommendationOutput> {
        var trace = TraceBuilder(
            moduleId: .m05,
            mode: request.mode,
            thermoBackend: thermo.backendIdentifier
        )
        trace.addInput("refrigerant", label: "Refrigerant", value: request.refrigerant.rawValue)
        trace.addInput("lineRole", label: "Line Role", value: request.role.rawValue)
        trace.addInput("massFlow", label: "Mass Flow", value: String(format: "%.4f kg/s", request.massFlow.value(in: .kgPerSecond)))
        trace.addInput("straightLength", label: "Straight Length", value: String(format: "%.2f m", request.straightLength.value(in: .meter)))
        trace.addInput("verticalLift", label: "Vertical Lift", value: String(format: "%.2f m", request.verticalLift.value(in: .meter)))
        trace.addSource(StandardCopperPipeSize.en12735Citation)

        // Strict material safety: ammonia (R717) is chemically incompatible with copper piping.
        guard request.refrigerant.isCopperCompatible else {
            trace.addBlocker(
                code: "M05_R717_COPPER_PROHIBITED",
                message: "Copper ACR piping (EN 12735-1) is prohibited for \(request.refrigerant.rawValue); use steel piping.",
                parameter: "refrigerant"
            )
            return trace.build(output: nil)
        }

        guard request.massFlow.value(in: .kgPerSecond) > 0 else {
            trace.addBlocker(
                code: "M05_ZERO_MASS_FLOW",
                message: "Mass flow must be strictly positive for pipe sizing.",
                parameter: "massFlow"
            )
            return trace.build(output: nil)
        }

        guard !request.candidateSizes.isEmpty else {
            trace.addBlocker(
                code: "PIPE_NO_CANDIDATE_SIZES",
                message: "No standard ACR copper pipe sizes supplied.",
                parameter: "candidateSizes"
            )
            return trace.build(output: nil)
        }

        // Standard default limits when omitted in Fast Mode (explicitly traced!)
        let maxDT: TemperatureDelta?
        if let explicitDT = request.maxSatTempDrop {
            maxDT = explicitDT
        } else if request.mode == .fast {
            let defaultK: Double = (request.role == .liquid) ? 0.5 : 1.0
            trace.addAssumption(
                parameter: "maxSatTempDrop",
                value: String(format: "%.1f ΔK", defaultK),
                justification: "Standard Fast Mode allowable saturation temperature drop for \(request.role.rawValue) line.",
                normativeBasis: "ASHRAE Refrigeration / EN 12735-1 practice"
            )
            maxDT = try? TemperatureDelta.kelvinDelta(defaultK)
        } else {
            maxDT = nil
        }

        var evaluations: [PipeSizingCandidateEvaluation] = []
        var firstCompliant: PipeSizingCandidateEvaluation?

        // Sort strictly ascending by inner diameter so the first compliant size is the smallest standard size.
        let sortedSizes = request.candidateSizes.sorted {
            $0.innerDiameter.value(in: .millimeter) < $1.innerDiameter.value(in: .millimeter)
        }

        for size in sortedSizes {
            let spec = M05LineSpec(
                id: "acr-\(size.nominalInch)",
                role: request.role,
                material: .copper,
                innerDiameter: size.innerDiameter,
                straightLength: request.straightLength,
                verticalLift: request.verticalLift,
                minLoadRatio: request.minLoadRatio
            )
            let m05Res = M05ExpansionAndPipingCalculator.calculate(
                input: M05ExpansionAndPipingInput(
                    mode: request.mode,
                    refrigerant: request.refrigerant,
                    massFlow: request.massFlow,
                    suctionState: request.suctionState,
                    dischargeState: request.dischargeState,
                    liquidState: request.liquidState,
                    lines: [spec],
                    minOilReturnVelocityRiser: request.minOilReturnVelocityRiser
                ),
                thermo: thermo
            )

            guard let lineOut = m05Res.output?.lines.first else {
                evaluations.append(
                    PipeSizingCandidateEvaluation(
                        size: size,
                        velocityFullLoad: nil,
                        velocityMinLoad: nil,
                        pressureDrop: nil,
                        equivalentSatTempDrop: nil,
                        oilReturnStatus: .notApplicable,
                        isCompliant: false,
                        rejectionReasons: m05Res.blockers.map(\.message)
                    )
                )
                continue
            }

            var reasons: [String] = []
            if lineOut.oilReturnStatus == .insufficientVelocity {
                reasons.append(
                    String(
                        format: "Insufficient oil-return velocity (min-load %.2f m/s).",
                        lineOut.velocityMinLoad.value(in: .metersPerSecond)
                    )
                )
            }
            if let limitDP = request.maxPressureDrop, lineOut.pressureDrop > limitDP {
                reasons.append(
                    String(
                        format: "Pressure drop %.3f bar exceeds limit %.3f bar.",
                        lineOut.pressureDrop.value(in: .bar),
                        limitDP.value(in: .bar)
                    )
                )
            }
            if let limitDT = maxDT, let actualDT = lineOut.equivalentSatTempDrop, actualDT > limitDT {
                reasons.append(
                    String(
                        format: "Saturation drop %.2f ΔK exceeds limit %.2f ΔK.",
                        actualDT.value(in: .kelvinDelta),
                        limitDT.value(in: .kelvinDelta)
                    )
                )
            }

            let eval = PipeSizingCandidateEvaluation(
                size: size,
                velocityFullLoad: lineOut.velocityFullLoad,
                velocityMinLoad: lineOut.velocityMinLoad,
                pressureDrop: lineOut.pressureDrop,
                equivalentSatTempDrop: lineOut.equivalentSatTempDrop,
                oilReturnStatus: lineOut.oilReturnStatus,
                isCompliant: reasons.isEmpty,
                rejectionReasons: reasons
            )
            evaluations.append(eval)
            if firstCompliant == nil && eval.isCompliant {
                firstCompliant = eval
            }
        }

        trace.addStep(
            id: "PIPE-ADVISOR-01",
            description: "Evaluated \(evaluations.count) standard EN 12735-1 ACR copper pipe sizes via M05 Darcy-Weisbach",
            equation: "Select min(ID) s.t. ΔT_sat <= limit, ΔP <= limit, oilReturn != insufficientVelocity",
            result: firstCompliant.map { "Selected \($0.size.nominalInch) (ID \(String(format: "%.2f", $0.size.innerDiameter.value(in: .millimeter))) mm)" } ?? "No compliant size",
            sourceRef: "en-12735-1"
        )

        guard let best = firstCompliant else {
            trace.addBlocker(
                code: "PIPE_NO_COMPLIANT_ACR_SIZE",
                message: "No standard EN 12735-1 ACR copper size (up to \(sortedSizes.last!.nominalInch)) satisfied pressure-drop and oil-return constraints."
            )
            return trace.build(output: nil)
        }

        return trace.build(
            output: PipeSizingRecommendationOutput(
                role: request.role,
                refrigerant: request.refrigerant,
                recommendedSize: best.size,
                recommendedEvaluation: best,
                allEvaluations: evaluations
            )
        )
    }
}
