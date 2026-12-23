import CoreUnits
import Foundation

// MARK: - Subcooler / SLHX Effectiveness Types (Zero Bare Double)

public struct SubcoolerEffectivenessInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let hotLiquidInletTemp: Temperature
    public let hotLiquidOutletTemp: Temperature
    public let coldStreamInletTemp: Temperature
    public let hotLiquidMassFlow: MassFlow
    public let hotLiquidSpecificHeat: SpecificHeatCapacity

    public init(
        mode: CalculationMode = .detailed,
        hotLiquidInletTemp: Temperature,
        hotLiquidOutletTemp: Temperature,
        coldStreamInletTemp: Temperature,
        hotLiquidMassFlow: MassFlow,
        hotLiquidSpecificHeat: SpecificHeatCapacity
    ) {
        self.mode = mode
        self.hotLiquidInletTemp = hotLiquidInletTemp
        self.hotLiquidOutletTemp = hotLiquidOutletTemp
        self.coldStreamInletTemp = coldStreamInletTemp
        self.hotLiquidMassFlow = hotLiquidMassFlow
        self.hotLiquidSpecificHeat = hotLiquidSpecificHeat
    }
}

public struct SubcoolerEffectivenessOutput: Sendable, Hashable, Codable {
    public let effectiveness: Percentage
    public let subcoolingDuty: ThermalPower
    public let hotTempDrop: TemperatureDelta
    public let coldEndApproach: TemperatureDelta

    public init(
        effectiveness: Percentage,
        subcoolingDuty: ThermalPower,
        hotTempDrop: TemperatureDelta,
        coldEndApproach: TemperatureDelta
    ) {
        self.effectiveness = effectiveness
        self.subcoolingDuty = subcoolingDuty
        self.hotTempDrop = hotTempDrop
        self.coldEndApproach = coldEndApproach
    }
}

// MARK: - Subcooler / SLHX Effectiveness Estimator

/// Pure, deterministic, `Sendable` external liquid subcooler / SLHX effectiveness calculator
/// using strictly typed `CoreUnits` (zero bare `Double`).
public struct SubcoolerEffectivenessEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-slhx-effectiveness",
        documentCode: "ASHRAE Handbook — Fundamentals / Heat Exchanger Effectiveness",
        version: "eps = (T_h_in - T_h_out) / (T_h_in - T_c_in); Q_sub = m_dot * cp * dT_h",
        sectionOrPage: "Suction-Line Heat Exchanger & External Subcooler"
    )

    public init() {}

    public func estimate(input: SubcoolerEffectivenessInput) -> CalculationResult<SubcoolerEffectivenessOutput> {
        var blockers: [CalculationWarning] = []
        let warnings: [CalculationWarning] = []

        let tHIn = input.hotLiquidInletTemp.value(in: .celsius)
        let tHOut = input.hotLiquidOutletTemp.value(in: .celsius)
        let tCIn = input.coldStreamInletTemp.value(in: .celsius)
        let mDot = input.hotLiquidMassFlow.value(in: .kgPerSecond)
        let cp = input.hotLiquidSpecificHeat.value(in: .kilojoulePerKgK)

        if !(tHIn.isFinite && tCIn.isFinite && tHIn > tCIn) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "SC_INVALID_TEMP_SPAN",
                    message: "Hot liquid inlet temperature must exceed cold stream inlet temperature (T_h_in > T_c_in).",
                    affectedParameter: "hotLiquidInletTemp"
                )
            )
        }
        if !(tHOut.isFinite && tCIn.isFinite && tHOut >= tCIn) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "SC_OUTLET_BELOW_COLD_INLET",
                    message: "Hot liquid outlet temperature cannot be below cold stream inlet temperature (T_h_out >= T_c_in).",
                    affectedParameter: "hotLiquidOutletTemp"
                )
            )
        }
        if !(tHOut.isFinite && tHIn.isFinite && tHOut <= tHIn) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "SC_OUTLET_ABOVE_HOT_INLET",
                    message: "Hot liquid outlet temperature cannot exceed hot liquid inlet temperature (T_h_out <= T_h_in).",
                    affectedParameter: "hotLiquidOutletTemp"
                )
            )
        }
        if !(mDot.isFinite && mDot > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "SC_INVALID_MASS_FLOW",
                    message: "Hot liquid mass flow must be strictly positive.",
                    affectedParameter: "hotLiquidMassFlow"
                )
            )
        }
        if !(cp.isFinite && cp > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "SC_INVALID_CP",
                    message: "Hot liquid specific heat capacity must be strictly positive.",
                    affectedParameter: "hotLiquidSpecificHeat"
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
                    moduleId: .m04,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let dTHot = tHIn - tHOut
        let maxSpan = tHIn - tCIn
        let epsFraction = dTHot / maxSpan
        let qSubKW = mDot * cp * dTHot
        let coldApproach = tHOut - tCIn

        do {
            let output = SubcoolerEffectivenessOutput(
                effectiveness: try Percentage.fromFraction(epsFraction),
                subcoolingDuty: try ThermalPower.kW(qSubKW),
                hotTempDrop: try TemperatureDelta.kelvinDelta(dTHot),
                coldEndApproach: try TemperatureDelta.kelvinDelta(coldApproach)
            )
            let steps = [
                TraceStep(
                    formulaId: "sc-1",
                    description: "Thermal effectiveness and subcooling heat duty",
                    equation: "eps = (T_h_in - T_h_out) / (T_h_in - T_c_in); Q_sub = m_dot * cp * dT_h",
                    resultDisplay: String(format: "eps=%.1f %%, Q_sub=%.2f kW, dT_h=%.2f dK, approach=%.2f dK", epsFraction * 100.0, qSubKW, dTHot, coldApproach),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: .valid,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m04,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "hotLiquidInletTemp", label: "Hot liquid inlet", valueDisplay: String(format: "%.2f °C", tHIn)),
                        TracedInput(key: "hotLiquidOutletTemp", label: "Hot liquid outlet", valueDisplay: String(format: "%.2f °C", tHOut)),
                        TracedInput(key: "coldStreamInletTemp", label: "Cold stream inlet", valueDisplay: String(format: "%.2f °C", tCIn)),
                        TracedInput(key: "hotLiquidMassFlow", label: "Hot liquid mass flow", valueDisplay: String(format: "%.4f kg/s", mDot)),
                        TracedInput(key: "hotLiquidSpecificHeat", label: "Hot liquid cp", valueDisplay: String(format: "%.3f kJ/(kg·K)", cp))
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
                    code: "SC_UNIT_ERROR",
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
