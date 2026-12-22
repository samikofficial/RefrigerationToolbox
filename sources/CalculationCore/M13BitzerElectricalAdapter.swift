import CoreUnits
import EquipmentDatabase
import Foundation

// MARK: - Request Type

public struct M13BitzerElectricalRequest: Sendable, Hashable {
    public let mode: CalculationMode
    public let compressor: CompressorRecord
    public let lockedRotorCurrentLRA: ElectricCurrent?
    public let motorNominalVoltage: Voltage
    public let gridVoltage: Voltage
    public let supplyFrequency: Frequency
    public let powerFactor: PowerFactor?
    public let startingMethod: M13StartingMethod
    public let hasMechanicalCR: Bool
    public let hasSlideValveCR: Bool
    public let hasCMSW01: Bool
    public let isTandem: Bool
    public let cableLineLength: Length
    public let pue7Dataset: PUE7CopperCableDataset
    public let maxAllowedVoltageDrop: Percentage?
    public let ambientTempForCable: Temperature?
    public let tempCorrectionFactor: DimensionlessRatio?

    public init(
        mode: CalculationMode,
        compressor: CompressorRecord,
        lockedRotorCurrentLRA: ElectricCurrent? = nil,
        motorNominalVoltage: Voltage,
        gridVoltage: Voltage,
        supplyFrequency: Frequency,
        powerFactor: PowerFactor? = nil,
        startingMethod: M13StartingMethod = .directOnLine,
        hasMechanicalCR: Bool = false,
        hasSlideValveCR: Bool = false,
        hasCMSW01: Bool = false,
        isTandem: Bool = false,
        cableLineLength: Length,
        pue7Dataset: PUE7CopperCableDataset,
        maxAllowedVoltageDrop: Percentage? = nil,
        ambientTempForCable: Temperature? = nil,
        tempCorrectionFactor: DimensionlessRatio? = nil
    ) {
        self.mode = mode
        self.compressor = compressor
        self.lockedRotorCurrentLRA = lockedRotorCurrentLRA
        self.motorNominalVoltage = motorNominalVoltage
        self.gridVoltage = gridVoltage
        self.supplyFrequency = supplyFrequency
        self.powerFactor = powerFactor
        self.startingMethod = startingMethod
        self.hasMechanicalCR = hasMechanicalCR
        self.hasSlideValveCR = hasSlideValveCR
        self.hasCMSW01 = hasCMSW01
        self.isTandem = isTandem
        self.cableLineLength = cableLineLength
        self.pue7Dataset = pue7Dataset
        self.maxAllowedVoltageDrop = maxAllowedVoltageDrop
        self.ambientTempForCable = ambientTempForCable
        self.tempCorrectionFactor = tempCorrectionFactor
    }
}

// MARK: - Adapter

/// Connects a verified BITZER `CompressorRecord` + verified `PUE7CopperCableDataset` directly into
/// `M13ElectricalAndAutomationCalculator`. Never fabricates missing `MRA`/`LRA` (`AGENTS.md` §2.1).
public struct M13BitzerElectricalAdapter: Sendable {
    private let calculator: M13ElectricalAndAutomationCalculator

    public init(calculator: M13ElectricalAndAutomationCalculator = .init()) {
        self.calculator = calculator
    }

    public func calculate(request: M13BitzerElectricalRequest) -> CalculationResult<M13Output> {
        let comp = request.compressor
        var preTrace = TraceBuilder(moduleId: .m13, mode: request.mode)
        preTrace.addInput("model", label: "BITZER Model", value: "\(comp.manufacturer.rawValue) \(comp.model)")
        preTrace.addInput("series", label: "Series", value: comp.series)
        preTrace.addSource(SourceCitation(sourceId: comp.sourceId, documentCode: "BITZER \(comp.sourceId)"))
        preTrace.addSource(
            SourceCitation(
                sourceId: request.pue7Dataset.header.sourceId,
                documentCode: request.pue7Dataset.resistivityStandard
            )
        )

        // AGENTS.md §2.1: Never invent missing MRA from displacement or heuristic power.
        guard let catalogMRA = comp.maxOperatingCurrent else {
            preTrace.addBlocker(
                code: "M13_MISSING_CATALOG_MRA",
                message: "BITZER model '\(comp.model)' (\(comp.series)) has no verified maxOperatingCurrent (MRA) in the catalog; refusing to fabricate electrical current.",
                parameter: "maxOperatingCurrent"
            )
            return preTrace.build(output: nil)
        }

        let conductorRows = request.pue7Dataset.cables.map { entry in
            M13VerifiedConductorRow(
                crossSection: entry.crossSection,
                material: .copper,
                maxAmpacity: entry.maxContinuousCurrent,
                resistivity: request.pue7Dataset.copperResistivity20C,
                sourceCitation: SourceCitation(
                    sourceId: request.pue7Dataset.header.sourceId,
                    documentCode: entry.sourceCitation
                )
            )
        }

        let seriesFamily = mapSeriesFamily(comp.series)
        let loadItem = M13ElectricalLoadItem(
            id: comp.compressorId,
            category: .compressor,
            maxOperatingCurrentMRA: catalogMRA,
            lockedRotorCurrentLRA: request.lockedRotorCurrentLRA,
            powerFactor: request.powerFactor,
            startingMethod: request.startingMethod,
            seriesFamily: seriesFamily,
            hasMechanicalCR: request.hasMechanicalCR,
            hasSlideValveCR: request.hasSlideValveCR,
            hasCMSW01: request.hasCMSW01,
            isTandem: request.isTandem
        )

        let input = M13Input(
            mode: request.mode,
            supply: M13SupplySpec(
                phaseCount: .threePhase,
                motorNominalVoltage: request.motorNominalVoltage,
                gridVoltage: request.gridVoltage,
                supplyFrequency: request.supplyFrequency,
                powerFactor: request.powerFactor
            ),
            loads: [loadItem],
            cableSizing: M13CableSizingSpec(
                lineLength: request.cableLineLength,
                material: .copper,
                maxAllowedVoltageDrop: request.maxAllowedVoltageDrop,
                ambientTemp: request.ambientTempForCable,
                tempCorrectionFactor: request.tempCorrectionFactor,
                verifiedConductorTable: conductorRows
            )
        )

        let baseResult = calculator.calculate(input: input)
        if request.lockedRotorCurrentLRA == nil && baseResult.isValid {
            let warn = CalculationWarning(
                severity: .warning,
                code: "M13_MISSING_CATALOG_LRA",
                message: "Locked rotor current (LRA) not provided for '\(comp.model)'; effectiveStartingCurrent reflects MRA only.",
                affectedParameter: "lockedRotorCurrentLRA"
            )
            let updatedWarnings = baseResult.warnings + [warn]
            let updatedTrace = CalculationTrace(
                traceId: baseResult.trace.traceId,
                moduleId: baseResult.trace.moduleId,
                mode: baseResult.trace.mode,
                timestamp: baseResult.trace.timestamp,
                thermoBackend: baseResult.trace.thermoBackend,
                inputs: baseResult.trace.inputs,
                assumptions: baseResult.trace.assumptions,
                steps: baseResult.trace.steps,
                warnings: baseResult.trace.warnings + [warn],
                blockers: baseResult.trace.blockers,
                sources: baseResult.trace.sources + preTrace.sources.filter { !baseResult.trace.sources.contains($0) }
            )
            return CalculationResult(
                output: baseResult.output,
                status: .warning,
                warnings: updatedWarnings,
                blockers: baseResult.blockers,
                trace: updatedTrace
            )
        }
        return baseResult
    }

    private func mapSeriesFamily(_ series: String) -> M13CompressorSeriesFamily {
        if series.hasPrefix("ECOLINE") {
            return .ecoline
        }
        if series.hasPrefix("HS") {
            return .screwHS
        }
        if series.hasPrefix("CSH") {
            return .screwCSH
        }
        if series.hasPrefix("CSW") || series.hasPrefix("CSV") {
            return .screwCS
        }
        return .other
    }
}
