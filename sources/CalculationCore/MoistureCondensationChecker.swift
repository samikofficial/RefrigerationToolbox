import CoreUnits
import Foundation

// MARK: - Moisture Condensation Checker Types (Zero Bare Double)

public struct MoistureCondensationInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let ambientDryBulbTemp: Temperature
    public let ambientRelativeHumidity: Percentage
    public let surfaceTemp: Temperature
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode = .detailed,
        ambientDryBulbTemp: Temperature,
        ambientRelativeHumidity: Percentage,
        surfaceTemp: Temperature,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.ambientDryBulbTemp = ambientDryBulbTemp
        self.ambientRelativeHumidity = ambientRelativeHumidity
        self.surfaceTemp = surfaceTemp
        self.atmosphericReference = atmosphericReference
    }
}

public struct MoistureCondensationOutput: Sendable, Hashable, Codable {
    public let dewPointTemp: Temperature
    public let surfaceTemp: Temperature
    /// Signed margin `surfaceTemp - dewPointTemp` in `ΔK` (`<= 0` = condensation/frost).
    public let marginAboveDewPoint: TemperatureDelta
    public let isCondensing: Bool
    public let isFrosting: Bool

    public init(
        dewPointTemp: Temperature,
        surfaceTemp: Temperature,
        marginAboveDewPoint: TemperatureDelta,
        isCondensing: Bool,
        isFrosting: Bool
    ) {
        self.dewPointTemp = dewPointTemp
        self.surfaceTemp = surfaceTemp
        self.marginAboveDewPoint = marginAboveDewPoint
        self.isCondensing = isCondensing
        self.isFrosting = isFrosting
    }
}

// MARK: - Moisture Condensation Checker

/// Pure, deterministic, `Sendable` surface condensation and frost checker
/// reusing `PsychrometricsCalculator` (ASHRAE Fundamentals Ch. 1).
public struct MoistureCondensationChecker: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-condensation-margin-ch1",
        documentCode: "ASHRAE Handbook — Fundamentals, Ch. 1 Psychrometrics",
        version: "Surface dew-point margin check (warn < 2 ΔK, condense <= 0 ΔK)",
        sectionOrPage: "Dew-Point Temperature Margin"
    )

    public init() {}

    public func check(input: MoistureCondensationInput) -> CalculationResult<MoistureCondensationOutput> {
        let psyRes = PsychrometricsCalculator().calculate(
            input: PsychrometricsInput(
                mode: input.mode,
                dryBulbTemp: input.ambientDryBulbTemp,
                relativeHumidity: input.ambientRelativeHumidity,
                atmosphericReference: input.atmosphericReference,
                surfaceTemp: input.surfaceTemp
            )
        )

        if psyRes.status == .blocked {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: psyRes.warnings,
                blockers: psyRes.blockers,
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    warnings: psyRes.warnings,
                    blockers: psyRes.blockers,
                    sources: [Self.sourceCitation] + psyRes.trace.sources
                )
            )
        }

        guard let dewPoint = psyRes.output?.dewPointTemp else {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "COND_MISSING_DEW_POINT",
                    message: "Unable to resolve dew-point temperature from PsychrometricsCalculator."
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: psyRes.warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    warnings: psyRes.warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let tSurf = input.surfaceTemp.value(in: .celsius)
        let tDew = dewPoint.value(in: .celsius)
        let marginK = tSurf - tDew
        let isCondensing = marginK <= 0.0
        let isFrosting = isCondensing && tSurf <= 0.0

        var warnings = psyRes.warnings
        if isCondensing {
            if !warnings.contains(where: { $0.code == "PSY_CONDENSATION_RISK" || $0.code == "PSY_FROST_RISK" }) {
                warnings.append(
                    CalculationWarning(
                        severity: .warning,
                        code: isFrosting ? "COND_FROST_DETECTED" : "COND_SURFACE_CONDENSATION",
                        message: String(format: "Surface temperature (%.2f °C) <= dew point (%.2f °C); margin %.2f ΔK.", tSurf, tDew, marginK),
                        affectedParameter: "surfaceTemp"
                    )
                )
            }
        } else if marginK < 2.0 {
            warnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "COND_LOW_MARGIN",
                    message: String(format: "Low margin above dew point: %.2f ΔK (< 2.0 ΔK safety buffer).", marginK),
                    affectedParameter: "surfaceTemp"
                )
            )
        }

        do {
            let output = MoistureCondensationOutput(
                dewPointTemp: dewPoint,
                surfaceTemp: input.surfaceTemp,
                marginAboveDewPoint: try TemperatureDelta.kelvinDelta(marginK),
                isCondensing: isCondensing,
                isFrosting: isFrosting
            )
            let steps = [
                TraceStep(
                    formulaId: "cond-1",
                    description: "Dew-point margin evaluation",
                    equation: "margin = T_surface - T_dew",
                    resultDisplay: String(format: "T_surf=%.2f C, T_dew=%.2f C, margin=%.2f dK, condensing=%@", tSurf, tDew, marginK, isCondensing ? "true" : "false"),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: warnings.isEmpty ? .valid : .warning,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "ambientDryBulbTemp", label: "Ambient dry-bulb", valueDisplay: String(format: "%.2f °C", input.ambientDryBulbTemp.value(in: .celsius))),
                        TracedInput(key: "ambientRelativeHumidity", label: "Ambient RH", valueDisplay: String(format: "%.1f %%", input.ambientRelativeHumidity.percent)),
                        TracedInput(key: "surfaceTemp", label: "Surface temperature", valueDisplay: String(format: "%.2f °C", tSurf))
                    ],
                    assumptions: psyRes.trace.assumptions,
                    steps: psyRes.trace.steps + steps,
                    warnings: warnings,
                    blockers: [],
                    sources: [Self.sourceCitation] + psyRes.trace.sources
                )
            )
        } catch {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "COND_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
