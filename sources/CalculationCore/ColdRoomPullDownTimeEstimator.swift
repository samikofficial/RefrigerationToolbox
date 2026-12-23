import CoreUnits
import Foundation

// MARK: - Cold-Room Pull-Down Time Types (Zero Bare Double)

public struct ColdRoomPullDownInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let productMass: Mass
    public let productSpecificHeat: SpecificHeatCapacity
    public let initialTemp: Temperature
    public let targetTemp: Temperature
    public let evaporatorCapacity: ThermalPower
    public let baseHeatLoad: ThermalPower

    public init(
        mode: CalculationMode = .detailed,
        productMass: Mass,
        productSpecificHeat: SpecificHeatCapacity,
        initialTemp: Temperature,
        targetTemp: Temperature,
        evaporatorCapacity: ThermalPower,
        baseHeatLoad: ThermalPower
    ) {
        self.mode = mode
        self.productMass = productMass
        self.productSpecificHeat = productSpecificHeat
        self.initialTemp = initialTemp
        self.targetTemp = targetTemp
        self.evaporatorCapacity = evaporatorCapacity
        self.baseHeatLoad = baseHeatLoad
    }
}

public struct ColdRoomPullDownOutput: Sendable, Hashable, Codable {
    public let netCoolingPower: ThermalPower
    public let specificSensibleEnergy: Enthalpy
    public let temperatureDrop: TemperatureDelta
    public let pullDownDuration: TimeDuration

    public init(
        netCoolingPower: ThermalPower,
        specificSensibleEnergy: Enthalpy,
        temperatureDrop: TemperatureDelta,
        pullDownDuration: TimeDuration
    ) {
        self.netCoolingPower = netCoolingPower
        self.specificSensibleEnergy = specificSensibleEnergy
        self.temperatureDrop = temperatureDrop
        self.pullDownDuration = pullDownDuration
    }
}

// MARK: - Cold-Room Pull-Down Time Estimator

/// Pure, deterministic, `Sendable` sensible product pull-down duration estimator
/// using strictly typed `CoreUnits` (ASHRAE Handbook — Refrigeration, Ch. 24).
public struct ColdRoomPullDownTimeEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-refrigeration-ch24-pulldown",
        documentCode: "ASHRAE Handbook — Refrigeration, Ch. 24",
        version: "t = m * cp * (T_init - T_target) / (Q_evap - Q_base)",
        sectionOrPage: "Sensible Product Pull-Down Time"
    )

    public init() {}

    public func estimate(input: ColdRoomPullDownInput) -> CalculationResult<ColdRoomPullDownOutput> {
        var blockers: [CalculationWarning] = []
        let warnings: [CalculationWarning] = []

        let massKg = input.productMass.value(in: .kilogram)
        let cpKJ = input.productSpecificHeat.value(in: .kilojoulePerKgK)
        let tInitC = input.initialTemp.value(in: .celsius)
        let tTargetC = input.targetTemp.value(in: .celsius)
        let qEvapKW = input.evaporatorCapacity.value(in: .kilowatt)
        let qBaseKW = input.baseHeatLoad.value(in: .kilowatt)

        if !(massKg.isFinite && massKg > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PD_INVALID_MASS",
                    message: "Product mass must be strictly positive.",
                    affectedParameter: "productMass"
                )
            )
        }
        if !(cpKJ.isFinite && cpKJ > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PD_INVALID_CP",
                    message: "Product specific heat capacity must be strictly positive.",
                    affectedParameter: "productSpecificHeat"
                )
            )
        }
        if !(tInitC.isFinite && tTargetC.isFinite && tInitC > tTargetC) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PD_INVALID_TEMP_DROP",
                    message: "Initial temperature must exceed target temperature (T_init > T_target).",
                    affectedParameter: "targetTemp"
                )
            )
        }
        if !(qEvapKW.isFinite && qBaseKW.isFinite && qBaseKW >= 0.0 && qEvapKW > qBaseKW) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PD_INSUFFICIENT_COOLING_CAPACITY",
                    message: "Evaporator capacity must strictly exceed base heat load (Q_evap > Q_base >= 0).",
                    affectedParameter: "evaporatorCapacity"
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
                    moduleId: .m12,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let dTK = tInitC - tTargetC
        let specificEnergyKJ = cpKJ * dTK
        let totalEnergyKJ = massKg * specificEnergyKJ
        let netPowerKW = qEvapKW - qBaseKW
        let durationSeconds = totalEnergyKJ / netPowerKW

        do {
            let output = ColdRoomPullDownOutput(
                netCoolingPower: try ThermalPower.kW(netPowerKW),
                specificSensibleEnergy: try Enthalpy(value: specificEnergyKJ, unit: .kilojoulePerKg),
                temperatureDrop: try TemperatureDelta.kelvinDelta(dTK),
                pullDownDuration: try TimeDuration.seconds(durationSeconds)
            )
            let steps = [
                TraceStep(
                    formulaId: "pd-1",
                    description: "Sensible pull-down energy and duration",
                    equation: "t = m * cp * (T_init - T_target) / (Q_evap - Q_base)",
                    resultDisplay: String(
                        format: "E=%.1f kJ, Q_net=%.2f kW, t=%.2f h (%.0f s)",
                        totalEnergyKJ,
                        netPowerKW,
                        durationSeconds / 3600.0,
                        durationSeconds
                    ),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: .valid,
                warnings: warnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m12,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "productMass", label: "Product mass", valueDisplay: String(format: "%.1f kg", massKg)),
                        TracedInput(key: "productSpecificHeat", label: "Product cp", valueDisplay: String(format: "%.3f kJ/(kg·K)", cpKJ)),
                        TracedInput(key: "initialTemp", label: "Initial temp", valueDisplay: String(format: "%.2f °C", tInitC)),
                        TracedInput(key: "targetTemp", label: "Target temp", valueDisplay: String(format: "%.2f °C", tTargetC)),
                        TracedInput(key: "evaporatorCapacity", label: "Evaporator capacity", valueDisplay: String(format: "%.2f kW", qEvapKW)),
                        TracedInput(key: "baseHeatLoad", label: "Base heat load", valueDisplay: String(format: "%.2f kW", qBaseKW))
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
                    code: "PD_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m12,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
