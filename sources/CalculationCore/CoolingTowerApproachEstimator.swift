import CoreUnits
import Foundation

// MARK: - Cooling Tower Approach Types (Zero Bare Double)

public struct CoolingTowerInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let ambientDryBulbTemp: Temperature
    public let ambientRelativeHumidity: Percentage
    public let waterInletTemp: Temperature
    public let waterOutletTemp: Temperature
    public let waterMassFlow: MassFlow
    public let waterSpecificHeat: SpecificHeatCapacity
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode = .detailed,
        ambientDryBulbTemp: Temperature,
        ambientRelativeHumidity: Percentage,
        waterInletTemp: Temperature,
        waterOutletTemp: Temperature,
        waterMassFlow: MassFlow,
        waterSpecificHeat: SpecificHeatCapacity,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.ambientDryBulbTemp = ambientDryBulbTemp
        self.ambientRelativeHumidity = ambientRelativeHumidity
        self.waterInletTemp = waterInletTemp
        self.waterOutletTemp = waterOutletTemp
        self.waterMassFlow = waterMassFlow
        self.waterSpecificHeat = waterSpecificHeat
        self.atmosphericReference = atmosphericReference
    }
}

public struct CoolingTowerOutput: Sendable, Hashable, Codable {
    public let ambientWetBulbTemp: Temperature
    public let coolingRange: TemperatureDelta
    public let approach: TemperatureDelta
    public let heatRejection: ThermalPower

    public init(
        ambientWetBulbTemp: Temperature,
        coolingRange: TemperatureDelta,
        approach: TemperatureDelta,
        heatRejection: ThermalPower
    ) {
        self.ambientWetBulbTemp = ambientWetBulbTemp
        self.coolingRange = coolingRange
        self.approach = approach
        self.heatRejection = heatRejection
    }
}

// MARK: - Cooling Tower Approach Estimator

/// Pure, deterministic, `Sendable` evaporative cooling-tower range/approach/rejection calculator
/// reusing `PsychrometricsCalculator` (ASHRAE Handbook — HVAC Systems & Equipment, Ch. 40).
public struct CoolingTowerApproachEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-cooling-tower-ch40",
        documentCode: "ASHRAE Handbook — HVAC Systems & Equipment, Ch. 40 Cooling Towers",
        version: "Range/approach vs wet-bulb (warn if approach < 3 ΔK)",
        sectionOrPage: "Q = m_dot * cp * (T_in - T_out); approach = T_out - T_wb"
    )

    public init() {}

    public func estimate(input: CoolingTowerInput) -> CalculationResult<CoolingTowerOutput> {
        let psyRes = PsychrometricsCalculator().calculate(
            input: PsychrometricsInput(
                mode: input.mode,
                dryBulbTemp: input.ambientDryBulbTemp,
                relativeHumidity: input.ambientRelativeHumidity,
                atmosphericReference: input.atmosphericReference
            )
        )

        var blockers = psyRes.blockers
        var warnings = psyRes.warnings

        let mDot = input.waterMassFlow.value(in: .kgPerSecond)
        let cp = input.waterSpecificHeat.value(in: .kilojoulePerKgK)
        let tIn = input.waterInletTemp.value(in: .celsius)
        let tOut = input.waterOutletTemp.value(in: .celsius)

        if !(mDot.isFinite && mDot > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "CT_INVALID_MASS_FLOW",
                    message: "Water mass flow must be strictly positive.",
                    affectedParameter: "waterMassFlow"
                )
            )
        }
        if !(cp.isFinite && cp > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "CT_INVALID_CP",
                    message: "Water specific heat capacity must be strictly positive.",
                    affectedParameter: "waterSpecificHeat"
                )
            )
        }
        if !(tIn.isFinite && tOut.isFinite && tIn > tOut) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "CT_INVALID_RANGE",
                    message: "Water inlet temperature must exceed outlet temperature (T_in > T_out).",
                    affectedParameter: "waterInletTemp"
                )
            )
        }

        if psyRes.status == .blocked || !blockers.isEmpty {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation] + psyRes.trace.sources
                )
            )
        }

        guard let tWB = psyRes.output?.wetBulbTemp else {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "CT_MISSING_WET_BULB",
                    message: "Unable to resolve ambient wet-bulb temperature from PsychrometricsCalculator."
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let tWBC = tWB.value(in: .celsius)
        let rangeK = tIn - tOut
        let approachK = tOut - tWBC

        guard approachK > 0.0 else {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "CT_OUTLET_BELOW_WET_BULB",
                    message: String(format: "Water outlet temperature (%.2f °C) must exceed ambient wet-bulb (%.2f °C).", tOut, tWBC),
                    affectedParameter: "waterOutletTemp"
                )
            )
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation] + psyRes.trace.sources
                )
            )
        }

        if approachK < 3.0 {
            warnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "CT_TIGHT_APPROACH",
                    message: String(format: "Cooling-tower approach %.2f ΔK is tight (< 3.0 ΔK); tower size increases sharply.", approachK),
                    affectedParameter: "approach"
                )
            )
        }

        let qKW = mDot * cp * rangeK

        do {
            let output = CoolingTowerOutput(
                ambientWetBulbTemp: tWB,
                coolingRange: try TemperatureDelta.kelvinDelta(rangeK),
                approach: try TemperatureDelta.kelvinDelta(approachK),
                heatRejection: try ThermalPower.kW(qKW)
            )
            let steps = [
                TraceStep(
                    formulaId: "ct-1",
                    description: "Cooling-tower range, approach, and heat rejection",
                    equation: "range = T_in - T_out; approach = T_out - T_wb; Q = m_dot * cp * range",
                    resultDisplay: String(format: "T_wb=%.2f C, range=%.2f dK, approach=%.2f dK, Q=%.2f kW", tWBC, rangeK, approachK, qKW),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: warnings.isEmpty ? .valid : .warning,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "waterInletTemp", label: "Water inlet temp", valueDisplay: String(format: "%.2f °C", tIn)),
                        TracedInput(key: "waterOutletTemp", label: "Water outlet temp", valueDisplay: String(format: "%.2f °C", tOut)),
                        TracedInput(key: "waterMassFlow", label: "Water mass flow", valueDisplay: String(format: "%.3f kg/s", mDot)),
                        TracedInput(key: "ambientDryBulbTemp", label: "Ambient dry-bulb", valueDisplay: String(format: "%.2f °C", input.ambientDryBulbTemp.value(in: .celsius))),
                        TracedInput(key: "ambientRelativeHumidity", label: "Ambient RH", valueDisplay: String(format: "%.1f %%", input.ambientRelativeHumidity.percent))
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
                    code: "CT_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
