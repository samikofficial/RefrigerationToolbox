import CoreUnits
import Foundation

// MARK: - Heat Recovery Input / Output Types (Zero Bare Double)

public struct HeatRecoveryInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerantMassFlow: MassFlow
    public let refrigerantInletEnthalpy: Enthalpy
    public let refrigerantOutletEnthalpy: Enthalpy
    public let refrigerantInletTemp: Temperature
    public let recoveryEfficiency: Percentage
    public let waterInletTemp: Temperature
    public let waterOutletTemp: Temperature
    public let waterSpecificHeat: SpecificHeatCapacity

    public init(
        mode: CalculationMode = .detailed,
        refrigerantMassFlow: MassFlow,
        refrigerantInletEnthalpy: Enthalpy,
        refrigerantOutletEnthalpy: Enthalpy,
        refrigerantInletTemp: Temperature,
        recoveryEfficiency: Percentage,
        waterInletTemp: Temperature,
        waterOutletTemp: Temperature,
        waterSpecificHeat: SpecificHeatCapacity
    ) {
        self.mode = mode
        self.refrigerantMassFlow = refrigerantMassFlow
        self.refrigerantInletEnthalpy = refrigerantInletEnthalpy
        self.refrigerantOutletEnthalpy = refrigerantOutletEnthalpy
        self.refrigerantInletTemp = refrigerantInletTemp
        self.recoveryEfficiency = recoveryEfficiency
        self.waterInletTemp = waterInletTemp
        self.waterOutletTemp = waterOutletTemp
        self.waterSpecificHeat = waterSpecificHeat
    }
}

public struct HeatRecoveryOutput: Sendable, Hashable, Codable {
    public let recoveredThermalPower: ThermalPower
    public let availableRefrigerantHeat: ThermalPower
    public let waterMassFlow: MassFlow
    public let waterTempRise: TemperatureDelta
    public let hotEndApproach: TemperatureDelta

    public init(
        recoveredThermalPower: ThermalPower,
        availableRefrigerantHeat: ThermalPower,
        waterMassFlow: MassFlow,
        waterTempRise: TemperatureDelta,
        hotEndApproach: TemperatureDelta
    ) {
        self.recoveredThermalPower = recoveredThermalPower
        self.availableRefrigerantHeat = availableRefrigerantHeat
        self.waterMassFlow = waterMassFlow
        self.waterTempRise = waterTempRise
        self.hotEndApproach = hotEndApproach
    }
}

// MARK: - Heat Recovery Estimator

/// Pure, deterministic, `Sendable` desuperheating / condenser heat-recovery calculator
/// using strictly typed `CoreUnits` (zero bare `Double`).
public struct HeatRecoveryEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-hvac-systems-heat-recovery",
        documentCode: "ASHRAE Handbook — HVAC Systems & Equipment / Energy Balance",
        version: "First-law sensible/desuperheating recovery balance",
        sectionOrPage: "Q_rec = m_dot * (h_in - h_out) * eta"
    )

    public init() {}

    public func estimate(input: HeatRecoveryInput) -> CalculationResult<HeatRecoveryOutput> {
        var blockers: [CalculationWarning] = []
        var warnings: [CalculationWarning] = []

        let mDot = input.refrigerantMassFlow.value(in: .kgPerSecond)
        let hIn = input.refrigerantInletEnthalpy.value(in: .kilojoulePerKg)
        let hOut = input.refrigerantOutletEnthalpy.value(in: .kilojoulePerKg)
        let eta = input.recoveryEfficiency.fraction
        let tRefIn = input.refrigerantInletTemp.value(in: .celsius)
        let tWaterIn = input.waterInletTemp.value(in: .celsius)
        let tWaterOut = input.waterOutletTemp.value(in: .celsius)
        let cpWater = input.waterSpecificHeat.value(in: .kilojoulePerKgK)

        if !(mDot.isFinite && mDot > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_INVALID_MASS_FLOW",
                    message: "Refrigerant mass flow must be strictly positive.",
                    affectedParameter: "refrigerantMassFlow"
                )
            )
        }
        if !(eta.isFinite && eta > 0.0 && eta <= 1.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_INVALID_EFFICIENCY",
                    message: "Recovery efficiency must be in (0, 100]%.",
                    affectedParameter: "recoveryEfficiency"
                )
            )
        }
        if !(hIn.isFinite && hOut.isFinite && hIn > hOut) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_INVALID_ENTHALPY_DROP",
                    message: "Refrigerant inlet enthalpy must exceed outlet enthalpy (h_in > h_out).",
                    affectedParameter: "refrigerantEnthalpy"
                )
            )
        }
        if !(tWaterOut.isFinite && tRefIn.isFinite && tWaterOut < tRefIn) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_WATER_OUT_EXCEEDS_REF_IN",
                    message: "Water outlet temperature must be strictly below refrigerant inlet temperature.",
                    affectedParameter: "waterOutletTemp"
                )
            )
        }
        if !(tWaterOut.isFinite && tWaterIn.isFinite && tWaterOut > tWaterIn) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_INVALID_WATER_TEMP_RISE",
                    message: "Water outlet temperature must exceed water inlet temperature.",
                    affectedParameter: "waterTemp"
                )
            )
        }
        if !(cpWater.isFinite && cpWater > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "HR_INVALID_CP",
                    message: "Water specific heat capacity must be strictly positive.",
                    affectedParameter: "waterSpecificHeat"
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

        let qAvailKW = mDot * (hIn - hOut)
        let qRecKW = qAvailKW * eta
        let dTWater = tWaterOut - tWaterIn
        let mDotWater = qRecKW / (cpWater * dTWater)
        let approach = tRefIn - tWaterOut

        if approach < 5.0 {
            warnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "HR_TIGHT_APPROACH",
                    message: String(format: "Hot-end approach %.2f ΔK is tight (< 5.0 ΔK); verify heat-exchanger area.", approach),
                    affectedParameter: "hotEndApproach"
                )
            )
        }

        do {
            let output = HeatRecoveryOutput(
                recoveredThermalPower: try ThermalPower.kW(qRecKW),
                availableRefrigerantHeat: try ThermalPower.kW(qAvailKW),
                waterMassFlow: try MassFlow(value: mDotWater, unit: .kgPerSecond),
                waterTempRise: try TemperatureDelta.kelvinDelta(dTWater),
                hotEndApproach: try TemperatureDelta.kelvinDelta(approach)
            )
            let steps = [
                TraceStep(
                    formulaId: "hr-1",
                    description: "Available and recovered refrigerant heat",
                    equation: "Q_rec = m_dot * (h_in - h_out) * eta",
                    resultDisplay: String(format: "Q_avail=%.2f kW, Q_rec=%.2f kW", qAvailKW, qRecKW),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "hr-2",
                    description: "Required DHW water mass flow",
                    equation: "m_dot_w = Q_rec / (cp_w * (T_w_out - T_w_in))",
                    resultDisplay: String(format: "m_dot_w=%.4f kg/s, dT=%.2f dK, approach=%.2f dK", mDotWater, dTWater, approach),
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
                        TracedInput(key: "refrigerantMassFlow", label: "Refrigerant mass flow", valueDisplay: String(format: "%.4f kg/s", mDot)),
                        TracedInput(key: "recoveryEfficiency", label: "Recovery efficiency", valueDisplay: String(format: "%.1f %%", input.recoveryEfficiency.percent)),
                        TracedInput(key: "waterInletTemp", label: "Water inlet temp", valueDisplay: String(format: "%.2f °C", tWaterIn)),
                        TracedInput(key: "waterOutletTemp", label: "Water outlet temp", valueDisplay: String(format: "%.2f °C", tWaterOut))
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
                    code: "HR_UNIT_ERROR",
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
