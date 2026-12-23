import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Field Diagnostic Types (Zero Bare Double)

public enum RefrigerationDiagnosticState: String, Sendable, Hashable, Codable, CaseIterable {
    case normal
    case undercharged
    case overcharged
    case liquidSluggingRisk = "liquid_slugging_risk"
    case restrictedExpansionOrFilter = "restricted_expansion_or_filter"
    case condenserFoulingOrNonCondensables = "condenser_fouling_or_non_condensables"
}

public struct SuperheatSubcoolingInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let suctionPressure: AbsolutePressure
    public let suctionLineTemp: Temperature
    public let liquidPressure: AbsolutePressure
    public let liquidLineTemp: Temperature

    public init(
        mode: CalculationMode = .detailed,
        refrigerant: Refrigerant,
        suctionPressure: AbsolutePressure,
        suctionLineTemp: Temperature,
        liquidPressure: AbsolutePressure,
        liquidLineTemp: Temperature
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.suctionPressure = suctionPressure
        self.suctionLineTemp = suctionLineTemp
        self.liquidPressure = liquidPressure
        self.liquidLineTemp = liquidLineTemp
    }
}

public struct SuperheatSubcoolingOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let evaporatingDewTemp: Temperature
    public let condensingBubbleTemp: Temperature
    public let superheat: TemperatureDelta
    public let subcooling: TemperatureDelta
    public let primaryState: RefrigerationDiagnosticState
    public let findings: [RefrigerationDiagnosticState]

    public init(
        refrigerant: Refrigerant,
        evaporatingDewTemp: Temperature,
        condensingBubbleTemp: Temperature,
        superheat: TemperatureDelta,
        subcooling: TemperatureDelta,
        primaryState: RefrigerationDiagnosticState,
        findings: [RefrigerationDiagnosticState]
    ) {
        self.refrigerant = refrigerant
        self.evaporatingDewTemp = evaporatingDewTemp
        self.condensingBubbleTemp = condensingBubbleTemp
        self.superheat = superheat
        self.subcooling = subcooling
        self.primaryState = primaryState
        self.findings = findings
    }
}

// MARK: - Advisor (Built on M11RefrigerantPTCalculator)

/// Field superheat/subcooling diagnostics classifier using exact saturation temperatures
/// from `M11RefrigerantPTCalculator` and explicit BITZER A-501 suction/liquid thresholds.
public struct SuperheatSubcoolingAdvisor: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "bitzer-a-501-sh-sc-thresholds",
        documentCode: "BITZER A-501 / Field Refrigeration Diagnostics",
        version: "SH<5K slugging; SC<2K low subcooling; SH>15K high SH; SC>10K high SC",
        sectionOrPage: "Superheat & Subcooling Guidance"
    )

    public init() {}

    public func diagnose(
        input: SuperheatSubcoolingInput,
        thermo: ThermoProvider
    ) -> CalculationResult<SuperheatSubcoolingOutput> {
        let ptCalc = M11RefrigerantPTCalculator()
        let suctionPT = ptCalc.calculate(
            input: M11Input(
                mode: input.mode,
                refrigerant: input.refrigerant,
                operation: .temperatureFromPressure(
                    pressure: .absolute(input.suctionPressure),
                    atmosphericReference: .standardSeaLevel
                )
            ),
            thermo: thermo
        )
        let liquidPT = ptCalc.calculate(
            input: M11Input(
                mode: input.mode,
                refrigerant: input.refrigerant,
                operation: .temperatureFromPressure(
                    pressure: .absolute(input.liquidPressure),
                    atmosphericReference: .standardSeaLevel
                )
            ),
            thermo: thermo
        )

        let blockers = suctionPT.blockers + liquidPT.blockers
        let warnings = suctionPT.warnings + liquidPT.warnings
        if suctionPT.status == .blocked || liquidPT.status == .blocked {
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m11,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation] + suctionPT.trace.sources + liquidPT.trace.sources
                )
            )
        }

        guard
            let tEvapDew = suctionPT.output?.saturationPoint?.dewTemp,
            let tCondBubble = liquidPT.output?.saturationPoint?.bubbleTemp
        else {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "SHSC_MISSING_SAT_TEMP",
                    message: "Unable to resolve evaporating dew or condensing bubble temperature from M11."
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: warnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m11,
                    mode: input.mode,
                    warnings: warnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }

        let shK = input.suctionLineTemp.value(in: .celsius) - tEvapDew.value(in: .celsius)
        let scK = tCondBubble.value(in: .celsius) - input.liquidLineTemp.value(in: .celsius)

        var findings: [RefrigerationDiagnosticState] = []
        var outWarnings = warnings

        if shK < 5.0 {
            findings.append(.liquidSluggingRisk)
            outWarnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "SHSC_SLUGGING_RISK",
                    message: String(format: "Superheat %.2f ΔK < 5.0 ΔK (BITZER A-501 liquid slugging risk).", shK),
                    affectedParameter: "superheat"
                )
            )
        }
        if shK > 15.0 && scK < 2.0 {
            findings.append(.undercharged)
        } else if shK > 15.0 && scK >= 2.0 {
            findings.append(.restrictedExpansionOrFilter)
        } else if shK < 5.0 && scK > 10.0 {
            findings.append(.overcharged)
        } else if scK > 10.0 {
            findings.append(.condenserFoulingOrNonCondensables)
        }
        if scK < 2.0 && !findings.contains(.undercharged) {
            findings.append(.undercharged)
            outWarnings.append(
                CalculationWarning(
                    severity: .warning,
                    code: "SHSC_LOW_SUBCOOLING",
                    message: String(format: "Subcooling %.2f ΔK < 2.0 ΔK (flash-gas / low charge risk).", scK),
                    affectedParameter: "subcooling"
                )
            )
        }
        if findings.isEmpty {
            findings.append(.normal)
        }

        let primary = findings[0]
        let status: CalculationStatus = (primary == .normal && outWarnings.isEmpty) ? .valid : .warning

        do {
            let output = SuperheatSubcoolingOutput(
                refrigerant: input.refrigerant,
                evaporatingDewTemp: tEvapDew,
                condensingBubbleTemp: tCondBubble,
                superheat: try TemperatureDelta.kelvinDelta(shK),
                subcooling: try TemperatureDelta.kelvinDelta(scK),
                primaryState: primary,
                findings: findings
            )
            let steps = [
                TraceStep(
                    formulaId: "shsc-1",
                    description: "Evaporating dew & condensing bubble from M11 P/T",
                    equation: "T_evap_dew = T_dew(P_s); T_cond_bub = T_bub(P_l)",
                    resultDisplay: String(
                        format: "T_evap_dew=%.2f C, T_cond_bub=%.2f C",
                        tEvapDew.value(in: .celsius),
                        tCondBubble.value(in: .celsius)
                    ),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "shsc-2",
                    description: "Superheat & subcooling vs BITZER A-501 thresholds",
                    equation: "SH = T_suc - T_evap_dew; SC = T_cond_bub - T_liq",
                    resultDisplay: String(format: "SH=%.2f dK, SC=%.2f dK -> %@", shK, scK, primary.rawValue),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]
            return CalculationResult(
                output: output,
                status: status,
                warnings: outWarnings,
                blockers: [],
                trace: CalculationTrace(
                    moduleId: .m11,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "refrigerant", label: "Refrigerant", valueDisplay: input.refrigerant.rawValue),
                        TracedInput(key: "suctionPressure", label: "Suction pressure", valueDisplay: String(format: "%.3f bar(a)", input.suctionPressure.value(in: .bar))),
                        TracedInput(key: "suctionLineTemp", label: "Suction line temp", valueDisplay: String(format: "%.2f °C", input.suctionLineTemp.value(in: .celsius))),
                        TracedInput(key: "liquidPressure", label: "Liquid pressure", valueDisplay: String(format: "%.3f bar(a)", input.liquidPressure.value(in: .bar))),
                        TracedInput(key: "liquidLineTemp", label: "Liquid line temp", valueDisplay: String(format: "%.2f °C", input.liquidLineTemp.value(in: .celsius)))
                    ],
                    assumptions: [
                        CalculationAssumption(
                            parameter: "diagnosticThresholds",
                            assumedValueDisplay: "SH<5 ΔK, SH>15 ΔK, SC<2 ΔK, SC>10 ΔK",
                            justification: "BITZER A-501 field diagnostic thresholds.",
                            normativeBasis: Self.sourceCitation.documentCode
                        )
                    ],
                    steps: steps,
                    warnings: outWarnings,
                    blockers: [],
                    sources: [Self.sourceCitation] + suctionPT.trace.sources + liquidPT.trace.sources
                )
            )
        } catch {
            let b = [
                CalculationWarning(
                    severity: .blocker,
                    code: "SHSC_UNIT_ERROR",
                    message: error.localizedDescription
                )
            ]
            return CalculationResult(
                output: nil,
                status: .blocked,
                warnings: outWarnings,
                blockers: b,
                trace: CalculationTrace(
                    moduleId: .m11,
                    mode: input.mode,
                    warnings: outWarnings,
                    blockers: b,
                    sources: [Self.sourceCitation]
                )
            )
        }
    }
}
