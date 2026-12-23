import CoreUnits
import Foundation

// MARK: - Ventilation Cooling Load Types (Zero Bare Double)

public struct VentilationCoolingLoadInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let volumetricFlowRate: VolumeFlow
    public let outdoorDryBulbTemp: Temperature
    public let outdoorRelativeHumidity: Percentage
    public let roomDryBulbTemp: Temperature
    public let roomRelativeHumidity: Percentage
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode = .detailed,
        volumetricFlowRate: VolumeFlow,
        outdoorDryBulbTemp: Temperature,
        outdoorRelativeHumidity: Percentage,
        roomDryBulbTemp: Temperature,
        roomRelativeHumidity: Percentage,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.volumetricFlowRate = volumetricFlowRate
        self.outdoorDryBulbTemp = outdoorDryBulbTemp
        self.outdoorRelativeHumidity = outdoorRelativeHumidity
        self.roomDryBulbTemp = roomDryBulbTemp
        self.roomRelativeHumidity = roomRelativeHumidity
        self.atmosphericReference = atmosphericReference
    }
}

public struct VentilationCoolingLoadOutput: Sendable, Hashable, Codable {
    public let dryAirMassFlow: MassFlow
    public let totalLoad: ThermalPower
    public let sensibleLoad: ThermalPower
    public let latentLoad: ThermalPower
    public let outdoorEnthalpy: Enthalpy
    public let roomEnthalpy: Enthalpy
    public let outdoorHumidityRatio: DimensionlessRatio
    public let roomHumidityRatio: DimensionlessRatio

    public init(
        dryAirMassFlow: MassFlow,
        totalLoad: ThermalPower,
        sensibleLoad: ThermalPower,
        latentLoad: ThermalPower,
        outdoorEnthalpy: Enthalpy,
        roomEnthalpy: Enthalpy,
        outdoorHumidityRatio: DimensionlessRatio,
        roomHumidityRatio: DimensionlessRatio
    ) {
        self.dryAirMassFlow = dryAirMassFlow
        self.totalLoad = totalLoad
        self.sensibleLoad = sensibleLoad
        self.latentLoad = latentLoad
        self.outdoorEnthalpy = outdoorEnthalpy
        self.roomEnthalpy = roomEnthalpy
        self.outdoorHumidityRatio = outdoorHumidityRatio
        self.roomHumidityRatio = roomHumidityRatio
    }
}

// MARK: - Ventilation Cooling Load Estimator

/// Pure, deterministic, `Sendable` ventilation / infiltration air cooling-load estimator
/// reusing `PsychrometricsCalculator` (ASHRAE Handbook — Fundamentals, Ch. 1 & 18).
public struct VentilationCoolingLoadEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-fundamentals-ch18-ventilation-load",
        documentCode: "ASHRAE Handbook — Fundamentals, Ch. 1 & Ch. 18",
        version: "Q_tot = m_da*(h_o - h_i); Q_sen = m_da*1.006*(T_o - T_i); Q_lat = Q_tot - Q_sen",
        sectionOrPage: "Ventilation & Infiltration Cooling Load"
    )

    public init() {}

    public func estimate(input: VentilationCoolingLoadInput) -> CalculationResult<VentilationCoolingLoadOutput> {
        let psy = PsychrometricsCalculator()
        let outRes = psy.calculate(
            input: PsychrometricsInput(
                mode: input.mode,
                dryBulbTemp: input.outdoorDryBulbTemp,
                relativeHumidity: input.outdoorRelativeHumidity,
                atmosphericReference: input.atmosphericReference
            )
        )
        let roomRes = psy.calculate(
            input: PsychrometricsInput(
                mode: input.mode,
                dryBulbTemp: input.roomDryBulbTemp,
                relativeHumidity: input.roomRelativeHumidity,
                atmosphericReference: input.atmosphericReference
            )
        )

        var blockers = outRes.blockers + roomRes.blockers
        let warnings = outRes.warnings + roomRes.warnings

        let vDotM3S = input.volumetricFlowRate.value(in: .cubicMetersPerSecond)
        if !(vDotM3S.isFinite && vDotM3S > 0.0) {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "VENT_INVALID_FLOW_RATE",
                    message: "Ventilation volumetric flow rate must be strictly positive.",
                    affectedParameter: "volumetricFlowRate"
                )
            )
        }

        if outRes.status == .blocked || roomRes.status == .blocked || !blockers.isEmpty {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation] + outRes.trace.sources + roomRes.trace.sources
                )
            )
        }

        guard let outState = outRes.output, let roomState = roomRes.output else {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "VENT_MISSING_PSY_STATE",
                    message: "Unable to resolve outdoor or room psychrometric state."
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

        let rhoOut = outState.moistAirDensity.value(in: .kgPerCubicMeter)
        let wOut = outState.humidityRatio.rawRatio
        let hOut = outState.specificEnthalpy.value(in: .kilojoulePerKg)
        let hRoom = roomState.specificEnthalpy.value(in: .kilojoulePerKg)
        let tOut = input.outdoorDryBulbTemp.value(in: .celsius)
        let tRoom = input.roomDryBulbTemp.value(in: .celsius)

        let mDotDA = (vDotM3S * rhoOut) / (1.0 + wOut)
        let qTotalKW = mDotDA * (hOut - hRoom)
        let qSensibleKW = mDotDA * 1.006 * (tOut - tRoom)
        let qLatentKW = qTotalKW - qSensibleKW

        do {
            let output = VentilationCoolingLoadOutput(
                dryAirMassFlow: try MassFlow(value: mDotDA, unit: .kgPerSecond),
                totalLoad: try ThermalPower.kW(qTotalKW),
                sensibleLoad: try ThermalPower.kW(qSensibleKW),
                latentLoad: try ThermalPower.kW(qLatentKW),
                outdoorEnthalpy: outState.specificEnthalpy,
                roomEnthalpy: roomState.specificEnthalpy,
                outdoorHumidityRatio: outState.humidityRatio,
                roomHumidityRatio: roomState.humidityRatio
            )
            let steps = [
                TraceStep(
                    formulaId: "vent-1",
                    description: "Dry-air mass flow rate at outdoor state",
                    equation: "m_dot_da = (V_dot * rho_out) / (1 + W_out)",
                    resultDisplay: String(format: "m_dot_da=%.4f kg_da/s", mDotDA),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "vent-2",
                    description: "Total, sensible, and latent ventilation load",
                    equation: "Q_tot = m_da*(h_o - h_i); Q_sen = m_da*1.006*(T_o - T_i); Q_lat = Q_tot - Q_sen",
                    resultDisplay: String(format: "Q_tot=%.2f kW, Q_sen=%.2f kW, Q_lat=%.2f kW", qTotalKW, qSensibleKW, qLatentKW),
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
                        TracedInput(key: "volumetricFlowRate", label: "Volumetric flow rate", valueDisplay: String(format: "%.1f m³/h", input.volumetricFlowRate.value(in: .cubicMetersPerHour))),
                        TracedInput(key: "outdoorDryBulbTemp", label: "Outdoor dry-bulb", valueDisplay: String(format: "%.2f °C", tOut)),
                        TracedInput(key: "outdoorRelativeHumidity", label: "Outdoor RH", valueDisplay: String(format: "%.1f %%", input.outdoorRelativeHumidity.percent)),
                        TracedInput(key: "roomDryBulbTemp", label: "Room dry-bulb", valueDisplay: String(format: "%.2f °C", tRoom)),
                        TracedInput(key: "roomRelativeHumidity", label: "Room RH", valueDisplay: String(format: "%.1f %%", input.roomRelativeHumidity.percent))
                    ],
                    assumptions: outRes.trace.assumptions,
                    steps: outRes.trace.steps + roomRes.trace.steps + steps,
                    warnings: warnings,
                    blockers: [],
                    sources: [Self.sourceCitation] + outRes.trace.sources
                )
            )
        } catch {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "VENT_UNIT_ERROR",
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
