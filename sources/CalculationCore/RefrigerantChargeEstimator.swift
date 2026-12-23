import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Component-Level Refrigerant Charge Estimator (Zero Bare Double)

public enum ChargeCircuitComponentKind: String, Sendable, Hashable, Codable, CaseIterable {
    case evaporator
    case condenser
    case liquidLine
    case suctionLine
    case receiver
}

public struct ChargeComponentInput: Sendable, Hashable, Codable {
    public let kind: ChargeCircuitComponentKind
    public let label: String
    public let internalVolume: Volume
    public let refrigerantDensity: Density
    /// Explicit volumetric fill fraction in `(0, 1]` (no hidden defaults).
    public let fillFraction: DimensionlessRatio

    public init(
        kind: ChargeCircuitComponentKind,
        label: String,
        internalVolume: Volume,
        refrigerantDensity: Density,
        fillFraction: DimensionlessRatio
    ) {
        self.kind = kind
        self.label = label
        self.internalVolume = internalVolume
        self.refrigerantDensity = refrigerantDensity
        self.fillFraction = fillFraction
    }
}

public struct RefrigerantChargeEstimateInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let components: [ChargeComponentInput]

    public init(
        mode: CalculationMode = .detailed,
        refrigerant: Refrigerant,
        components: [ChargeComponentInput]
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.components = components
    }
}

public struct ChargeComponentBreakdown: Sendable, Hashable, Codable {
    public let kind: ChargeCircuitComponentKind
    public let label: String
    public let internalVolume: Volume
    public let refrigerantDensity: Density
    public let fillFraction: DimensionlessRatio
    public let refrigerantMass: Mass
    public let shareOfTotal: Percentage
}

public struct RefrigerantChargeEstimateOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let totalCharge: Mass
    public let componentBreakdowns: [ChargeComponentBreakdown]
}

// MARK: - Estimator

/// Deterministic component-level refrigerant charge estimator:
/// `m_i = V_i * rho_i * f_i`, `m_total = sum(m_i)`.
/// Requires explicit `fillFraction` inputs for every component (zero hidden defaults).
public struct RefrigerantChargeEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "en-378-1-charge-mass-balance",
        documentCode: "EN 378-1 / ASHRAE Refrigeration Handbook",
        version: "Mass balance",
        sectionOrPage: "Component internal volume × fluid density × explicit fill fraction"
    )

    public init() {}

    public func estimate(input: RefrigerantChargeEstimateInput) -> CalculationResult<RefrigerantChargeEstimateOutput> {
        var trace = TraceBuilder(moduleId: .m08, mode: input.mode)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("componentCount", label: "Components", value: "\(input.components.count)")
        trace.addSource(Self.sourceCitation)

        guard !input.components.isEmpty else {
            trace.addBlocker(
                code: "CHARGE_EMPTY_COMPONENTS",
                message: "At least one circuit component is required to estimate refrigerant charge."
            )
            return trace.build(output: nil)
        }

        var rawMasses: [Double] = []
        rawMasses.reserveCapacity(input.components.count)
        var totalMassKg = 0.0

        for comp in input.components {
            let vM3 = comp.internalVolume.value(in: .cubicMeter)
            let rhoKgM3 = comp.refrigerantDensity.value(in: .kgPerCubicMeter)
            let fill = comp.fillFraction.rawRatio

            guard vM3.isFinite, vM3 > 0.0 else {
                trace.addBlocker(
                    code: "CHARGE_NON_POSITIVE_VOLUME",
                    message: "Component '\(comp.label)' (\(comp.kind.rawValue)) internalVolume must be > 0 m³."
                )
                return trace.build(output: nil)
            }
            guard rhoKgM3.isFinite, rhoKgM3 > 0.0 else {
                trace.addBlocker(
                    code: "CHARGE_NON_POSITIVE_DENSITY",
                    message: "Component '\(comp.label)' (\(comp.kind.rawValue)) refrigerantDensity must be > 0 kg/m³."
                )
                return trace.build(output: nil)
            }
            guard fill.isFinite, fill > 0.0, fill <= 1.0 else {
                trace.addBlocker(
                    code: "CHARGE_INVALID_FILL_FRACTION",
                    message: String(format: "Component '%@' (%@) fillFraction %.4f must be in (0, 1].", comp.label, comp.kind.rawValue, fill)
                )
                return trace.build(output: nil)
            }

            let mKg = vM3 * rhoKgM3 * fill
            rawMasses.append(mKg)
            totalMassKg += mKg
        }

        do {
            var breakdowns: [ChargeComponentBreakdown] = []
            breakdowns.reserveCapacity(input.components.count)

            for (comp, mKg) in zip(input.components, rawMasses) {
                let sharePct = (mKg / totalMassKg) * 100.0
                breakdowns.append(
                    ChargeComponentBreakdown(
                        kind: comp.kind,
                        label: comp.label,
                        internalVolume: comp.internalVolume,
                        refrigerantDensity: comp.refrigerantDensity,
                        fillFraction: comp.fillFraction,
                        refrigerantMass: try Mass(value: mKg, unit: .kilogram),
                        shareOfTotal: try Percentage(percent: sharePct)
                    )
                )
            }

            let totalMass = try Mass(value: totalMassKg, unit: .kilogram)
            let output = RefrigerantChargeEstimateOutput(
                refrigerant: input.refrigerant,
                totalCharge: totalMass,
                componentBreakdowns: breakdowns
            )

            trace.addStep(
                id: "charge-mass-sum",
                description: "Sum component refrigerant masses from internal volume, density, and explicit fill fraction",
                equation: "m_total = sum(V_i * rho_i * f_i)",
                result: String(format: "m_total = %.3f kg (%@)", totalMassKg, input.refrigerant.rawValue),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "CHARGE_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
