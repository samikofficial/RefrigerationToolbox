import CoreUnits
import Foundation

// MARK: - Thermal Expansion Vessel Types (Zero Bare Double)

public struct ThermalExpansionInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let systemVolume: Volume
    public let densityAtColdTemp: Density
    public let densityAtHotTemp: Density
    public let minOperatingPressure: AbsolutePressure
    public let maxOperatingPressure: AbsolutePressure

    public init(
        mode: CalculationMode = .detailed,
        systemVolume: Volume,
        densityAtColdTemp: Density,
        densityAtHotTemp: Density,
        minOperatingPressure: AbsolutePressure,
        maxOperatingPressure: AbsolutePressure
    ) {
        self.mode = mode
        self.systemVolume = systemVolume
        self.densityAtColdTemp = densityAtColdTemp
        self.densityAtHotTemp = densityAtHotTemp
        self.minOperatingPressure = minOperatingPressure
        self.maxOperatingPressure = maxOperatingPressure
    }
}

public struct ThermalExpansionOutput: Sendable, Hashable, Codable {
    public let expansionVolume: Volume
    public let relativeExpansionFraction: DimensionlessRatio
    public let acceptanceFactor: DimensionlessRatio
    public let minimumVesselVolume: Volume

    public init(
        expansionVolume: Volume,
        relativeExpansionFraction: DimensionlessRatio,
        acceptanceFactor: DimensionlessRatio,
        minimumVesselVolume: Volume
    ) {
        self.expansionVolume = expansionVolume
        self.relativeExpansionFraction = relativeExpansionFraction
        self.acceptanceFactor = acceptanceFactor
        self.minimumVesselVolume = minimumVesselVolume
    }
}

// MARK: - Thermal Expansion Volume Estimator

/// Pure, deterministic, `Sendable` closed-loop secondary-fluid expansion vessel sizing
/// using strictly typed `CoreUnits` (EN 12828 / DIN 4807 membrane-vessel balance).
public struct ThermalExpansionVolumeEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "en-12828-din-4807-expansion-vessel",
        documentCode: "EN 12828 / DIN 4807 — Closed-Loop Expansion Vessels",
        version: "V_exp = V_sys * (rho_cold / rho_hot - 1); V_min = V_exp / (1 - P_min / P_max)",
        sectionOrPage: "Diaphragm Expansion Vessel Sizing"
    )

    public init() {}

    public func estimate(input: ThermalExpansionInput) -> CalculationResult<ThermalExpansionOutput> {
        var blockers: [CalculationWarning] = []
        let warnings: [CalculationWarning] = []

        let vSysL = input.systemVolume.value(in: .liter)
        let rhoCold = input.densityAtColdTemp.value(in: .kgPerCubicMeter)
        let rhoHot = input.densityAtHotTemp.value(in: .kgPerCubicMeter)
        let pMinPa = input.minOperatingPressure.value(in: .pascal)
        let pMaxPa = input.maxOperatingPressure.value(in: .pascal)

        if !(vSysL.isFinite && vSysL > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TE_INVALID_SYSTEM_VOLUME",
                    message: "System volume must be strictly positive.",
                    affectedParameter: "systemVolume"
                )
            )
        }
        if !(rhoCold.isFinite && rhoCold > 0.0 && rhoHot.isFinite && rhoHot > 0.0 && rhoHot < rhoCold) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TE_INVALID_DENSITY_ORDER",
                    message: "Fluid density at cold temperature must exceed density at hot temperature (rho_cold > rho_hot > 0).",
                    affectedParameter: "densityAtHotTemp"
                )
            )
        }
        if !(pMinPa.isFinite && pMinPa > 0.0 && pMaxPa.isFinite && pMaxPa > pMinPa) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "TE_INVALID_PRESSURE_RANGE",
                    message: "Maximum operating absolute pressure must exceed minimum operating absolute pressure (P_max > P_min > 0).",
                    affectedParameter: "maxOperatingPressure"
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
                    moduleId: .m06,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let relExpansion = (rhoCold / rhoHot) - 1.0
        let vExpL = vSysL * relExpansion
        let acceptance = 1.0 - (pMinPa / pMaxPa)
        let vMinVesselL = vExpL / acceptance

        do {
            let output = ThermalExpansionOutput(
                expansionVolume: try Volume(value: vExpL, unit: .liter),
                relativeExpansionFraction: try DimensionlessRatio(rawRatio: relExpansion),
                acceptanceFactor: try DimensionlessRatio(rawRatio: acceptance),
                minimumVesselVolume: try Volume(value: vMinVesselL, unit: .liter)
            )
            let steps = [
                TraceStep(
                    formulaId: "te-1",
                    description: "Fluid thermal expansion volume",
                    equation: "V_exp = V_sys * (rho_cold / rho_hot - 1)",
                    resultDisplay: String(format: "V_exp=%.2f L (%.3f %%)", vExpL, relExpansion * 100.0),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "te-2",
                    description: "Acceptance factor and minimum expansion vessel volume",
                    equation: "V_min = V_exp / (1 - P_min / P_max)",
                    resultDisplay: String(format: "eta=%.4f, V_min=%.2f L", acceptance, vMinVesselL),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: .valid,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m06,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "systemVolume", label: "System volume", valueDisplay: String(format: "%.1f L", vSysL)),
                        TracedInput(key: "densityAtColdTemp", label: "Cold density", valueDisplay: String(format: "%.2f kg/m³", rhoCold)),
                        TracedInput(key: "densityAtHotTemp", label: "Hot density", valueDisplay: String(format: "%.2f kg/m³", rhoHot)),
                        TracedInput(key: "minOperatingPressure", label: "Min pressure", valueDisplay: String(format: "%.3f bar(a)", input.minOperatingPressure.value(in: .bar))),
                        TracedInput(key: "maxOperatingPressure", label: "Max pressure", valueDisplay: String(format: "%.3f bar(a)", input.maxOperatingPressure.value(in: .bar)))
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
                    code: "TE_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m06,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
