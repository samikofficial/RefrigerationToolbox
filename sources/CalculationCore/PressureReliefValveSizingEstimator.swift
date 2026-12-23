import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Typed PRV Discharge Factor (Zero Bare Double)

/// Refrigerant-specific minimum required discharge factor `f` in `kg / (s · m²)` (ASHRAE 15 / EN 13136).
public struct PRVDischargeFactor: Sendable, Hashable, Codable {
    public let valueKgPerSM2: Double

    public init(kgPerSM2: Double) throws {
        guard kgPerSM2.isFinite, kgPerSM2 > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "PRVDischargeFactor", value: kgPerSM2)
        }
        self.valueKgPerSM2 = kgPerSM2
    }
}

// MARK: - EN 13136 / ASHRAE 15 PRV Sizing Input & Output

public struct PressureReliefValveSizingInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    /// Vessel outside diameter `D`.
    public let vesselDiameter: Length
    /// Vessel overall length `L`.
    public let vesselLength: Length
    /// Explicit refrigerant discharge factor `f` (`kg/(s·m²)`, zero hidden defaults).
    public let dischargeFactor: PRVDischargeFactor

    public init(
        mode: CalculationMode = .detailed,
        refrigerant: Refrigerant,
        vesselDiameter: Length,
        vesselLength: Length,
        dischargeFactor: PRVDischargeFactor
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.vesselDiameter = vesselDiameter
        self.vesselLength = vesselLength
        self.dischargeFactor = dischargeFactor
    }
}

public struct PressureReliefValveSizingOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let projectedAreaDL: Area
    public let externalCylindricalArea: Area
    public let minimumRequiredMassFlow: MassFlow
}

// MARK: - Estimator

/// Deterministic EN 13136 / ASHRAE 15 pressure-relief valve minimum discharge capacity estimator:
/// `Q_m = f * D * L`.
/// Requires explicit refrigerant discharge factor `f` (zero hidden defaults / lookup tables).
public struct PressureReliefValveSizingEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "en-13136-ashrae-15-prv",
        documentCode: "EN 13136 / ANSI/ASHRAE 15",
        version: "Pressure relief discharge capacity",
        sectionOrPage: "Q_m = f * D * L (explicit refrigerant factor f)"
    )

    public init() {}

    public func estimate(input: PressureReliefValveSizingInput) -> CalculationResult<PressureReliefValveSizingOutput> {
        var trace = TraceBuilder(moduleId: .m06, mode: input.mode)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("vesselDiameter", label: "Vessel Diameter (D)", value: String(format: "%.3f m", input.vesselDiameter.value(in: .meter)))
        trace.addInput("vesselLength", label: "Vessel Length (L)", value: String(format: "%.3f m", input.vesselLength.value(in: .meter)))
        trace.addInput("dischargeFactor", label: "Discharge Factor (f)", value: String(format: "%.5f kg/(s·m²)", input.dischargeFactor.valueKgPerSM2))
        trace.addSource(Self.sourceCitation)

        let dM = input.vesselDiameter.value(in: .meter)
        guard dM.isFinite, dM > 0.0 else {
            trace.addBlocker(code: "PRV_NON_POSITIVE_DIAMETER", message: "vesselDiameter (D) must be finite and > 0 m.")
            return trace.build(output: nil)
        }

        let lM = input.vesselLength.value(in: .meter)
        guard lM.isFinite, lM > 0.0 else {
            trace.addBlocker(code: "PRV_NON_POSITIVE_LENGTH", message: "vesselLength (L) must be finite and > 0 m.")
            return trace.build(output: nil)
        }

        let fKgSM2 = input.dischargeFactor.valueKgPerSM2
        guard fKgSM2.isFinite, fKgSM2 > 0.0 else {
            trace.addBlocker(code: "PRV_NON_POSITIVE_FACTOR", message: "dischargeFactor (f) must be finite and > 0 kg/(s·m²).")
            return trace.build(output: nil)
        }

        let areaDL = dM * lM
        let extCylArea = Double.pi * areaDL
        let qmKgS = fKgSM2 * areaDL

        do {
            let output = PressureReliefValveSizingOutput(
                refrigerant: input.refrigerant,
                projectedAreaDL: try Area(value: areaDL, unit: .squareMeter),
                externalCylindricalArea: try Area(value: extCylArea, unit: .squareMeter),
                minimumRequiredMassFlow: try MassFlow(value: qmKgS, unit: .kgPerSecond)
            )

            trace.addStep(
                id: "prv-ashrae15-capacity",
                description: "Calculate minimum required pressure-relief mass flow capacity",
                equation: "Q_m = f * D * L",
                result: String(format: "D*L=%.3f m², Q_m=%.5f kg/s (%.2f kg/h)", areaDL, qmKgS, qmKgS * 3600.0),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "PRV_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
