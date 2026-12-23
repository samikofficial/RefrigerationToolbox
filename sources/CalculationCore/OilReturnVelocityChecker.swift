import CoreUnits
import Foundation

// MARK: - Oil Return Velocity Types (Zero Bare Double)

public enum SuctionLineOrientation: String, Sendable, Hashable, Codable, CaseIterable {
    case horizontal
    case verticalRiser = "vertical_riser"
}

public struct OilReturnVelocityInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let orientation: SuctionLineOrientation
    public let massFlow: MassFlow
    public let vaporDensity: Density
    public let innerDiameter: Length
    public let minRequiredVelocity: Velocity
    public let maxRecommendedVelocity: Velocity?

    public init(
        mode: CalculationMode = .detailed,
        orientation: SuctionLineOrientation,
        massFlow: MassFlow,
        vaporDensity: Density,
        innerDiameter: Length,
        minRequiredVelocity: Velocity,
        maxRecommendedVelocity: Velocity? = nil
    ) {
        self.mode = mode
        self.orientation = orientation
        self.massFlow = massFlow
        self.vaporDensity = vaporDensity
        self.innerDiameter = innerDiameter
        self.minRequiredVelocity = minRequiredVelocity
        self.maxRecommendedVelocity = maxRecommendedVelocity
    }
}

public struct OilReturnVelocityOutput: Sendable, Hashable, Codable {
    public let orientation: SuctionLineOrientation
    public let crossSectionArea: Area
    public let vaporVelocity: Velocity
    public let minRequiredVelocity: Velocity
    public let meetsOilReturnCriterion: Bool
    public let exceedsMaxVelocity: Bool?

    public init(
        orientation: SuctionLineOrientation,
        crossSectionArea: Area,
        vaporVelocity: Velocity,
        minRequiredVelocity: Velocity,
        meetsOilReturnCriterion: Bool,
        exceedsMaxVelocity: Bool?
    ) {
        self.orientation = orientation
        self.crossSectionArea = crossSectionArea
        self.vaporVelocity = vaporVelocity
        self.minRequiredVelocity = minRequiredVelocity
        self.meetsOilReturnCriterion = meetsOilReturnCriterion
        self.exceedsMaxVelocity = exceedsMaxVelocity
    }
}

// MARK: - Oil Return Velocity Checker

/// Pure, deterministic, `Sendable` suction-line oil-return velocity checker
/// using strictly typed `CoreUnits` (zero bare `Double`, explicit thresholds).
public struct OilReturnVelocityChecker: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-refrigeration-ch2-oil-return",
        documentCode: "ASHRAE Handbook — Refrigeration, Ch. 2 / BITZER Piping Guide",
        version: "Continuity v = m_dot / (rho * A) against explicit min oil-return velocity",
        sectionOrPage: "Suction Line Sizing & Oil Return"
    )

    public init() {}

    public func check(input: OilReturnVelocityInput) -> CalculationResult<OilReturnVelocityOutput> {
        var blockers: [CalculationWarning] = []
        var warnings: [CalculationWarning] = []

        let mDot = input.massFlow.value(in: .kgPerSecond)
        let rho = input.vaporDensity.value(in: .kgPerCubicMeter)
        let dM = input.innerDiameter.value(in: .meter)
        let vMin = input.minRequiredVelocity.value(in: .metersPerSecond)
        let vMax = input.maxRecommendedVelocity?.value(in: .metersPerSecond)

        if !(mDot.isFinite && mDot > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_INVALID_MASS_FLOW",
                    message: "Refrigerant mass flow must be strictly positive.",
                    affectedParameter: "massFlow"
                )
            )
        }
        if !(rho.isFinite && rho > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_INVALID_DENSITY",
                    message: "Vapor density must be strictly positive.",
                    affectedParameter: "vaporDensity"
                )
            )
        }
        if !(dM.isFinite && dM > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_INVALID_DIAMETER",
                    message: "Pipe inner diameter must be strictly positive.",
                    affectedParameter: "innerDiameter"
                )
            )
        }
        if !(vMin.isFinite && vMin > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_INVALID_MIN_VELOCITY",
                    message: "Minimum required oil-return velocity must be strictly positive.",
                    affectedParameter: "minRequiredVelocity"
                )
            )
        }
        if let maxVal = vMax, !(maxVal.isFinite && maxVal > vMin) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_INVALID_MAX_VELOCITY",
                    message: "Maximum recommended velocity must exceed minimum required velocity.",
                    affectedParameter: "maxRecommendedVelocity"
                )
            )
        }

        if !blockers.isEmpty {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let areaM2 = Double.pi * dM * dM / 4.0
        let vMS = mDot / (rho * areaM2)
        let meetsMin = vMS >= vMin
        let exceedsMax = vMax.map { vMS > $0 }

        if !meetsMin {
            warnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "OR_VELOCITY_BELOW_MIN",
                    message: String(format: "Vapor velocity %.2f m/s is below required oil-return minimum %.2f m/s (%@).", vMS, vMin, input.orientation.rawValue),
                    affectedParameter: "innerDiameter"
                )
            )
        }
        if exceedsMax == true, let maxVal = vMax {
            warnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "OR_VELOCITY_ABOVE_MAX",
                    message: String(format: "Vapor velocity %.2f m/s exceeds maximum recommended %.2f m/s (noise / ΔP risk).", vMS, maxVal),
                    affectedParameter: "innerDiameter"
                )
            )
        }

        do {
            let output = OilReturnVelocityOutput(
                orientation: input.orientation,
                crossSectionArea: try Area(value: areaM2, unit: .squareMeter),
                vaporVelocity: try Velocity(value: vMS, unit: .metersPerSecond),
                minRequiredVelocity: input.minRequiredVelocity,
                meetsOilReturnCriterion: meetsMin,
                exceedsMaxVelocity: exceedsMax
            )
            let steps = [
                TraceStep(
                    formulaId: "or-1",
                    description: "Suction vapor velocity from continuity",
                    equation: "A = pi * d^2 / 4; v = m_dot / (rho * A)",
                    resultDisplay: String(format: "A=%.6f m2, v=%.2f m/s (min=%.2f m/s, ok=%@)", areaM2, vMS, vMin, meetsMin ? "true" : "false"),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: warnings.isEmpty ? .valid : .warning,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "orientation", label: "Line orientation", valueDisplay: input.orientation.rawValue),
                        TracedInput(key: "massFlow", label: "Mass flow", valueDisplay: String(format: "%.4f kg/s", mDot)),
                        TracedInput(key: "vaporDensity", label: "Vapor density", valueDisplay: String(format: "%.3f kg/m³", rho)),
                        TracedInput(key: "innerDiameter", label: "Inner diameter", valueDisplay: String(format: "%.2f mm", input.innerDiameter.value(in: .millimeter))),
                        TracedInput(key: "minRequiredVelocity", label: "Min oil-return velocity", valueDisplay: String(format: "%.2f m/s", vMin))
                    ],
                    assumptions: [],
                    steps: steps,
                    warnings: warnings,
                    blockers: [],
                    sources: [Self.sourceCitation]
                )
            )
        } catch {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "OR_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m05,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
