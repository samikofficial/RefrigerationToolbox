import CoreUnits
import Foundation

// MARK: - Pump Hydraulic Power Types (Zero Bare Double)

public struct PumpHydraulicPowerInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let volumetricFlowRate: VolumeFlow
    public let pressureRise: PressureDelta
    public let pumpEfficiency: Percentage
    public let motorEfficiency: Percentage

    public init(
        mode: CalculationMode = .detailed,
        volumetricFlowRate: VolumeFlow,
        pressureRise: PressureDelta,
        pumpEfficiency: Percentage,
        motorEfficiency: Percentage
    ) {
        self.mode = mode
        self.volumetricFlowRate = volumetricFlowRate
        self.pressureRise = pressureRise
        self.pumpEfficiency = pumpEfficiency
        self.motorEfficiency = motorEfficiency
    }
}

public struct PumpHydraulicPowerOutput: Sendable, Hashable, Codable {
    public let hydraulicPower: ElectricalPower
    public let shaftPower: ElectricalPower
    public let electricalPower: ElectricalPower
    public let overallEfficiency: Percentage

    public init(
        hydraulicPower: ElectricalPower,
        shaftPower: ElectricalPower,
        electricalPower: ElectricalPower,
        overallEfficiency: Percentage
    ) {
        self.hydraulicPower = hydraulicPower
        self.shaftPower = shaftPower
        self.electricalPower = electricalPower
        self.overallEfficiency = overallEfficiency
    }
}

// MARK: - Pump Hydraulic Power Estimator

/// Pure, deterministic, `Sendable` secondary-loop pump hydraulic, shaft, and electrical power estimator
/// using strictly typed `CoreUnits` (zero bare `Double`, explicit efficiencies).
public struct PumpHydraulicPowerEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "iso-9906-pump-hydraulic-power",
        documentCode: "ISO 9906 / ASHRAE Fundamentals — Pump Power",
        version: "P_hyd = V_dot * dP; P_shaft = P_hyd / eta_pump; P_elec = P_shaft / eta_motor",
        sectionOrPage: "Secondary-Loop Pump Sizing"
    )

    public init() {}

    public func estimate(input: PumpHydraulicPowerInput) -> CalculationResult<PumpHydraulicPowerOutput> {
        var blockers: [CalculationWarning] = []
        let warnings: [CalculationWarning] = []

        let vDotM3S = input.volumetricFlowRate.value(in: .cubicMetersPerSecond)
        let dPPa = input.pressureRise.value(in: .pascal)
        let etaPump = input.pumpEfficiency.fraction
        let etaMotor = input.motorEfficiency.fraction

        if !(vDotM3S.isFinite && vDotM3S > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PUMP_INVALID_FLOW_RATE",
                    message: "Volumetric flow rate must be strictly positive.",
                    affectedParameter: "volumetricFlowRate"
                )
            )
        }
        if !(dPPa.isFinite && dPPa > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PUMP_INVALID_PRESSURE_RISE",
                    message: "Pump pressure rise must be strictly positive.",
                    affectedParameter: "pressureRise"
                )
            )
        }
        if !(etaPump.isFinite && etaPump > 0.0 && etaPump <= 1.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PUMP_INVALID_EFFICIENCY",
                    message: "Pump efficiency must be in (0, 100]%.",
                    affectedParameter: "pumpEfficiency"
                )
            )
        }
        if !(etaMotor.isFinite && etaMotor > 0.0 && etaMotor <= 1.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PUMP_INVALID_MOTOR_EFFICIENCY",
                    message: "Motor efficiency must be in (0, 100]%.",
                    affectedParameter: "motorEfficiency"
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
                    moduleId: .m09,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let pHydW = vDotM3S * dPPa
        let pShaftW = pHydW / etaPump
        let pElecW = pShaftW / etaMotor
        let etaOverall = etaPump * etaMotor

        do {
            let output = PumpHydraulicPowerOutput(
                hydraulicPower: try ElectricalPower(value: pHydW, unit: .watt),
                shaftPower: try ElectricalPower(value: pShaftW, unit: .watt),
                electricalPower: try ElectricalPower(value: pElecW, unit: .watt),
                overallEfficiency: try Percentage.fromFraction(etaOverall)
            )
            let steps = [
                TraceStep(
                    formulaId: "pump-1",
                    description: "Hydraulic, shaft, and electrical pump power",
                    equation: "P_hyd = V_dot * dP; P_shaft = P_hyd / eta_p; P_elec = P_shaft / eta_m",
                    resultDisplay: String(format: "P_hyd=%.1f W, P_shaft=%.1f W, P_elec=%.1f W (eta=%.1f %%)", pHydW, pShaftW, pElecW, etaOverall * 100.0),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: .valid,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m09,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "volumetricFlowRate", label: "Volumetric flow rate", valueDisplay: String(format: "%.2f m³/h", input.volumetricFlowRate.value(in: .cubicMetersPerHour))),
                        TracedInput(key: "pressureRise", label: "Pressure rise", valueDisplay: String(format: "%.1f kPa", input.pressureRise.value(in: .kilopascal))),
                        TracedInput(key: "pumpEfficiency", label: "Pump efficiency", valueDisplay: String(format: "%.1f %%", input.pumpEfficiency.percent)),
                        TracedInput(key: "motorEfficiency", label: "Motor efficiency", valueDisplay: String(format: "%.1f %%", input.motorEfficiency.percent))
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
                    code: "PUMP_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m09,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
