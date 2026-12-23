import CoreUnits
import Foundation

// MARK: - Anti-Condensation Flat-Wall Insulation Thickness Estimator (Zero Bare Double)

public struct InsulationThicknessInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let ambientTemp: Temperature
    public let ambientRelativeHumidity: Percentage
    public let coldSurfaceTemp: Temperature
    /// Explicit insulation thermal conductivity `k` (W/(m·K)), no hidden defaults.
    public let thermalConductivity: ThermalConductivity
    /// Explicit external surface convective+radiative heat transfer coefficient `h_out` (W/(m²·K)), no hidden defaults.
    public let externalHeatTransferCoeff: HeatTransferCoeff
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode = .detailed,
        ambientTemp: Temperature,
        ambientRelativeHumidity: Percentage,
        coldSurfaceTemp: Temperature,
        thermalConductivity: ThermalConductivity,
        externalHeatTransferCoeff: HeatTransferCoeff,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.ambientTemp = ambientTemp
        self.ambientRelativeHumidity = ambientRelativeHumidity
        self.coldSurfaceTemp = coldSurfaceTemp
        self.thermalConductivity = thermalConductivity
        self.externalHeatTransferCoeff = externalHeatTransferCoeff
        self.atmosphericReference = atmosphericReference
    }
}

public struct InsulationThicknessOutput: Sendable, Hashable, Codable {
    public let dewPointTemp: Temperature
    public let minimumThickness: Length
    public let requiredThermalResistance: ThermalResistance
    public let overallHeatTransferCoeffAtMinThickness: HeatTransferCoeff
}

// MARK: - Estimator

/// Deterministic 1D flat-wall anti-condensation insulation thickness estimator.
/// Reuses `PsychrometricsCalculator` for dew point and solves:
/// `L_min = (k / h_out) * (T_dew - T_cold) / (T_amb - T_dew)`.
public struct InsulationThicknessEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "iso-12241-anti-condensation",
        documentCode: "ISO 12241 / ASHRAE Fundamentals Ch. 23",
        version: "Flat-wall steady-state",
        sectionOrPage: "Minimum insulation thickness to prevent surface condensation"
    )

    public init() {}

    public func estimate(input: InsulationThicknessInput) -> CalculationResult<InsulationThicknessOutput> {
        var trace = TraceBuilder(moduleId: .m02, mode: input.mode)
        trace.addInput("ambientTemp", label: "Ambient Temp", value: String(format: "%.2f °C", input.ambientTemp.value(in: .celsius)))
        trace.addInput("ambientRH", label: "Ambient RH", value: String(format: "%.1f %%", input.ambientRelativeHumidity.percent))
        trace.addInput("coldSurfaceTemp", label: "Cold Surface Temp", value: String(format: "%.2f °C", input.coldSurfaceTemp.value(in: .celsius)))
        trace.addInput("k", label: "Thermal Conductivity", value: String(format: "%.4f W/(m·K)", input.thermalConductivity.value(in: .wPerMK)))
        trace.addInput("hOut", label: "External h_out", value: String(format: "%.2f W/(m²·K)", input.externalHeatTransferCoeff.value(in: .wPerM2K)))
        trace.addSource(Self.sourceCitation)
        trace.addSource(PsychrometricsCalculator.sourceCitation)

        let k = input.thermalConductivity.value(in: .wPerMK)
        guard k.isFinite, k > 0.0 else {
            trace.addBlocker(code: "INSUL_NON_POSITIVE_K", message: "thermalConductivity must be finite and > 0 W/(m·K).")
            return trace.build(output: nil)
        }

        let hOut = input.externalHeatTransferCoeff.value(in: .wPerM2K)
        guard hOut.isFinite, hOut > 0.0 else {
            trace.addBlocker(code: "INSUL_NON_POSITIVE_H", message: "externalHeatTransferCoeff must be finite and > 0 W/(m²·K).")
            return trace.build(output: nil)
        }

        let psyRes = PsychrometricsCalculator().calculate(
            input: PsychrometricsInput(
                mode: input.mode,
                dryBulbTemp: input.ambientTemp,
                relativeHumidity: input.ambientRelativeHumidity,
                atmosphericReference: input.atmosphericReference
            )
        )
        guard psyRes.isValid, let psy = psyRes.output else {
            for b in psyRes.blockers {
                trace.addBlocker(code: b.code, message: b.message)
            }
            return trace.build(output: nil)
        }

        let tAmbC = input.ambientTemp.value(in: .celsius)
        let tColdC = input.coldSurfaceTemp.value(in: .celsius)
        let tDewC = psy.dewPointTemp.value(in: .celsius)

        do {
            if tColdC >= tDewC {
                let output = InsulationThicknessOutput(
                    dewPointTemp: psy.dewPointTemp,
                    minimumThickness: try Length(value: 0.0, unit: .millimeter),
                    requiredThermalResistance: try ThermalResistance(value: 0.0, unit: .squareMeterKelvinPerWatt),
                    overallHeatTransferCoeffAtMinThickness: input.externalHeatTransferCoeff
                )
                trace.addStep(
                    id: "insul-not-required",
                    description: "Cold surface temperature is at or above ambient dew point; no anti-condensation insulation required",
                    equation: "T_cold >= T_dew => L_min = 0",
                    result: String(format: "T_cold=%.2f °C >= T_dew=%.2f °C", tColdC, tDewC),
                    sourceRef: Self.sourceCitation.sourceId
                )
                return trace.build(output: output)
            }

            let denom = tAmbC - tDewC
            guard denom > 1e-6 else {
                trace.addBlocker(
                    code: "INSUL_NO_FINITE_THICKNESS",
                    message: String(format: "Ambient temperature (%.2f °C) equals dew point (%.2f °C, ~100%% RH); finite insulation cannot prevent condensation.", tAmbC, tDewC)
                )
                return trace.build(output: nil)
            }

            let rMin = (tDewC - tColdC) / (hOut * denom)
            let lMinM = k * rMin
            let uOverall = 1.0 / (rMin + (1.0 / hOut))

            let output = InsulationThicknessOutput(
                dewPointTemp: psy.dewPointTemp,
                minimumThickness: try Length(value: lMinM, unit: .meter),
                requiredThermalResistance: try ThermalResistance(value: rMin, unit: .squareMeterKelvinPerWatt),
                overallHeatTransferCoeffAtMinThickness: try HeatTransferCoeff.wPerM2K(uOverall)
            )

            trace.addStep(
                id: "insul-min-thickness",
                description: "Compute minimum flat-wall insulation thickness so outer surface stays at or above dew point",
                equation: "L_min = (k / h_out) * (T_dew - T_cold) / (T_amb - T_dew)",
                result: String(format: "T_dew=%.2f °C, L_min=%.1f mm, R_min=%.3f m²K/W, U=%.3f W/m²K", tDewC, lMinM * 1000.0, rMin, uOverall),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "INSUL_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
