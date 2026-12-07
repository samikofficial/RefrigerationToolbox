import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine

// MARK: - Input & Envelope Types

public enum M10ReportLanguage: String, Sendable, Hashable, Codable, CaseIterable {
    case ru
    case en
}

/// Wraps an upstream module `CalculationResult` together with `ProjectStore` staleness tracking.
public struct M10StageEnvelope<Output: Sendable & Hashable & Codable>: Sendable, Hashable, Codable {
    public let result: CalculationResult<Output>
    public let isStale: Bool

    public init(result: CalculationResult<Output>, isStale: Bool = false) {
        self.result = result
        self.isStale = isStale
    }
}

public struct M10Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let projectId: String
    public let projectName: String
    public let language: M10ReportLanguage
    public let isFinalSignedReport: Bool

    public let m02ColdRoom: M10StageEnvelope<M02ColdRoomOutput>?
    public let m01Cycle: M10StageEnvelope<M01CycleOutput>?
    public let m03Compressor: M10StageEnvelope<M03SelectionOutput>?
    public let selectedM03CandidateIndex: Int
    public let m04Evaporator: M10StageEnvelope<M04HeatExchangerOutput>?
    public let m04Condenser: M10StageEnvelope<M04HeatExchangerOutput>?
    public let m05PipingAndValve: M10StageEnvelope<M05ExpansionAndPipingOutput>?
    public let m06Vessels: M10StageEnvelope<M06VesselsOutput>?
    public let m07TwoStage: M10StageEnvelope<M07TwoStageOutput>?
    public let m08ChargeAndRetrofit: M10StageEnvelope<M08Output>?
    public let m09EnergyAndCost: M10StageEnvelope<M09Output>?

    public init(
        mode: CalculationMode,
        projectId: String,
        projectName: String,
        language: M10ReportLanguage = .ru,
        isFinalSignedReport: Bool = false,
        m02ColdRoom: M10StageEnvelope<M02ColdRoomOutput>? = nil,
        m01Cycle: M10StageEnvelope<M01CycleOutput>? = nil,
        m03Compressor: M10StageEnvelope<M03SelectionOutput>? = nil,
        selectedM03CandidateIndex: Int = 0,
        m04Evaporator: M10StageEnvelope<M04HeatExchangerOutput>? = nil,
        m04Condenser: M10StageEnvelope<M04HeatExchangerOutput>? = nil,
        m05PipingAndValve: M10StageEnvelope<M05ExpansionAndPipingOutput>? = nil,
        m06Vessels: M10StageEnvelope<M06VesselsOutput>? = nil,
        m07TwoStage: M10StageEnvelope<M07TwoStageOutput>? = nil,
        m08ChargeAndRetrofit: M10StageEnvelope<M08Output>? = nil,
        m09EnergyAndCost: M10StageEnvelope<M09Output>? = nil
    ) {
        self.mode = mode
        self.projectId = projectId
        self.projectName = projectName
        self.language = language
        self.isFinalSignedReport = isFinalSignedReport
        self.m02ColdRoom = m02ColdRoom
        self.m01Cycle = m01Cycle
        self.m03Compressor = m03Compressor
        self.selectedM03CandidateIndex = selectedM03CandidateIndex
        self.m04Evaporator = m04Evaporator
        self.m04Condenser = m04Condenser
        self.m05PipingAndValve = m05PipingAndValve
        self.m06Vessels = m06Vessels
        self.m07TwoStage = m07TwoStage
        self.m08ChargeAndRetrofit = m08ChargeAndRetrofit
        self.m09EnergyAndCost = m09EnergyAndCost
    }
}

// MARK: - Output Types

public enum M10BOMCategory: String, Sendable, Hashable, Codable {
    case compressor
    case evaporator
    case condenser
    case expansionValve = "expansion_valve"
    case piping
    case vessel
    case refrigerantCharge = "refrigerant_charge"
    case energySystem = "energy_system"
}

public enum M10BOMQuantity: Sendable, Hashable, Codable {
    case count(Int)
    case mass(Mass)
    case length(Length)
    case volume(Volume)
    case area(Area)
    case electricalEnergy(ElectricalEnergy)

    public var displayString: String {
        switch self {
        case .count(let n):
            return "\(n) pcs"
        case .mass(let m):
            return String(format: "%.3f kg", m.value(in: .kilogram))
        case .length(let l):
            return String(format: "%.2f m", l.value(in: .meter))
        case .volume(let v):
            return String(format: "%.2f L", v.value(in: .liter))
        case .area(let a):
            return String(format: "%.2f m²", a.value(in: .squareMeter))
        case .electricalEnergy(let e):
            return String(format: "%.1f kWh/yr", e.value(in: .kilowattHour))
        }
    }
}

public struct M10BOMItem: Sendable, Hashable, Codable {
    public let lineNumber: Int
    public let moduleId: ModuleID
    public let category: M10BOMCategory
    public let name: String
    public let manufacturerOrStandard: String
    public let modelOrSizingSpec: String
    public let quantity: M10BOMQuantity
    public let hasCatalogPartNumber: Bool
    public let sourceId: String?

    public init(
        lineNumber: Int,
        moduleId: ModuleID,
        category: M10BOMCategory,
        name: String,
        manufacturerOrStandard: String,
        modelOrSizingSpec: String,
        quantity: M10BOMQuantity,
        hasCatalogPartNumber: Bool,
        sourceId: String?
    ) {
        self.lineNumber = lineNumber
        self.moduleId = moduleId
        self.category = category
        self.name = name
        self.manufacturerOrStandard = manufacturerOrStandard
        self.modelOrSizingSpec = modelOrSizingSpec
        self.quantity = quantity
        self.hasCatalogPartNumber = hasCatalogPartNumber
        self.sourceId = sourceId
    }
}

public struct M10SystemBalance: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant?
    public let requiredCoolingCapacity: ThermalPower?
    public let selectedCompressorCapacity: ThermalPower?
    public let evaporatorDuty: ThermalPower?
    public let condenserDuty: ThermalPower?
    public let maxElectricalPower: ElectricalPower?
    public let nominalCurrent: ElectricCurrent?
    public let designCOP: COP?
    public let seasonalCOP: COP?
    public let totalRefrigerantCharge: Mass?
    public let annualElectricalEnergy: ElectricalEnergy?
    public let annualElectricityCost: CurrencyAmount?

    public init(
        refrigerant: Refrigerant?,
        requiredCoolingCapacity: ThermalPower?,
        selectedCompressorCapacity: ThermalPower?,
        evaporatorDuty: ThermalPower?,
        condenserDuty: ThermalPower?,
        maxElectricalPower: ElectricalPower?,
        nominalCurrent: ElectricCurrent?,
        designCOP: COP?,
        seasonalCOP: COP?,
        totalRefrigerantCharge: Mass?,
        annualElectricalEnergy: ElectricalEnergy?,
        annualElectricityCost: CurrencyAmount?
    ) {
        self.refrigerant = refrigerant
        self.requiredCoolingCapacity = requiredCoolingCapacity
        self.selectedCompressorCapacity = selectedCompressorCapacity
        self.evaporatorDuty = evaporatorDuty
        self.condenserDuty = condenserDuty
        self.maxElectricalPower = maxElectricalPower
        self.nominalCurrent = nominalCurrent
        self.designCOP = designCOP
        self.seasonalCOP = seasonalCOP
        self.totalRefrigerantCharge = totalRefrigerantCharge
        self.annualElectricalEnergy = annualElectricalEnergy
        self.annualElectricityCost = annualElectricityCost
    }
}

public struct M10EngineeringDiagnostic: Sendable, Hashable, Codable {
    public let severity: CalculationWarning.Severity
    public let code: String
    public let message: String
    public let relatedModules: [ModuleID]

    public init(
        severity: CalculationWarning.Severity,
        code: String,
        message: String,
        relatedModules: [ModuleID]
    ) {
        self.severity = severity
        self.code = code
        self.message = message
        self.relatedModules = relatedModules
    }
}

/// Deterministic serializable report bundle (excludes random UUID/Date so JSON output is strictly reproducible).
public struct M10DeterministicReportBundle: Sendable, Hashable, Codable {
    public let projectId: String
    public let projectName: String
    public let language: M10ReportLanguage
    public let mode: CalculationMode
    public let includedModules: [ModuleID]
    public let missingModules: [ModuleID]
    public let systemBalance: M10SystemBalance
    public let billOfMaterials: [M10BOMItem]
    public let consistencyDiagnostics: [M10EngineeringDiagnostic]
    public let assumptions: [CalculationAssumption]
    public let steps: [TraceStep]
    public let sources: [SourceCitation]
}

public struct M10ProjectOutput: Sendable, Hashable, Codable {
    public let projectId: String
    public let projectName: String
    public let includedModules: [ModuleID]
    public let missingModules: [ModuleID]
    public let systemBalance: M10SystemBalance
    public let billOfMaterials: [M10BOMItem]
    public let consistencyDiagnostics: [M10EngineeringDiagnostic]
    public let aggregatedAssumptions: [CalculationAssumption]
    public let aggregatedSteps: [TraceStep]
    public let aggregatedWarnings: [CalculationWarning]
    public let aggregatedSources: [SourceCitation]
    public let reportPayloadJSON: String
    public let csvBOM: String

    public init(
        projectId: String,
        projectName: String,
        includedModules: [ModuleID],
        missingModules: [ModuleID],
        systemBalance: M10SystemBalance,
        billOfMaterials: [M10BOMItem],
        consistencyDiagnostics: [M10EngineeringDiagnostic],
        aggregatedAssumptions: [CalculationAssumption],
        aggregatedSteps: [TraceStep],
        aggregatedWarnings: [CalculationWarning],
        aggregatedSources: [SourceCitation],
        reportPayloadJSON: String,
        csvBOM: String
    ) {
        self.projectId = projectId
        self.projectName = projectName
        self.includedModules = includedModules
        self.missingModules = missingModules
        self.systemBalance = systemBalance
        self.billOfMaterials = billOfMaterials
        self.consistencyDiagnostics = consistencyDiagnostics
        self.aggregatedAssumptions = aggregatedAssumptions
        self.aggregatedSteps = aggregatedSteps
        self.aggregatedWarnings = aggregatedWarnings
        self.aggregatedSources = aggregatedSources
        self.reportPayloadJSON = reportPayloadJSON
        self.csvBOM = csvBOM
    }
}

// MARK: - Composer

/// `M10` Composable Project Pipeline Aggregator, Cross-Module Consistency Checker & BOM/Report Builder.
/// Enforces staleness/blocked propagation, refrigerant consistency, and zero fabricated catalog SKUs (AGENTS.md §2.1, §2.6, §2.7).
public enum M10ProjectComposer {
    public static func compose(input: M10Input) -> CalculationResult<M10ProjectOutput> {
        var trace = TraceBuilder(moduleId: .m10, mode: input.mode)

        trace.addInput("projectId", label: "Project ID", value: input.projectId)
        trace.addInput("projectName", label: "Project Name", value: input.projectName)
        trace.addInput("language", label: "Report language", value: input.language.rawValue)
        trace.addInput("isFinalSignedReport", label: "Final signed report", value: "\(input.isFinalSignedReport)")

        trace.addSource(
            SourceCitation(
                sourceId: "gost-21-110-2013-bom",
                documentCode: "GOST 21.110-2013 / AGENTS.md §2.6-2.7",
                sectionOrPage: "Equipment & material specification BOM structure and full calculation traceability"
            )
        )

        guard !input.projectId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !input.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            trace.addBlocker(
                code: "M10_EMPTY_PROJECT_METADATA",
                message: "projectId and projectName must be non-empty."
            )
            return trace.build(output: nil)
        }

        // Collect all stage traces & check staleness / blocked status
        var includedModules: [ModuleID] = []
        var missingModules: [ModuleID] = []
        var diagnostics: [M10EngineeringDiagnostic] = []
        var aggregatedAssumptions: [CalculationAssumption] = []
        var aggregatedSteps: [TraceStep] = []
        var aggregatedWarnings: [CalculationWarning] = []
        var aggregatedSources: [SourceCitation] = []

        func appendSourceDedup(_ source: SourceCitation) {
            if !aggregatedSources.contains(source) {
                aggregatedSources.append(source)
            }
            trace.addSource(source)
        }

        func inspectStage<T>(_ moduleId: ModuleID, envelope: M10StageEnvelope<T>?) {
            guard let env = envelope else {
                missingModules.append(moduleId)
                return
            }
            if !includedModules.contains(moduleId) {
                includedModules.append(moduleId)
            }

            if env.isStale {
                let msg = "Module \(moduleId.rawValue) is stale relative to upstream project parameters and must be recalculated."
                diagnostics.append(
                    M10EngineeringDiagnostic(
                        severity: .blocker,
                        code: "M10_STALE_MODULE_STAGE",
                        message: msg,
                        relatedModules: [moduleId]
                    )
                )
                trace.addBlocker(code: "M10_STALE_MODULE_STAGE", message: msg, parameter: moduleId.rawValue)
            }

            if !env.result.isValid {
                let blockerDetail = env.result.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; ")
                let msg = "Upstream module \(moduleId.rawValue) is blocked/invalid: \(blockerDetail.isEmpty ? "no output" : blockerDetail)"
                diagnostics.append(
                    M10EngineeringDiagnostic(
                        severity: .blocker,
                        code: "M10_UPSTREAM_STAGE_BLOCKED",
                        message: msg,
                        relatedModules: [moduleId]
                    )
                )
                trace.addBlocker(code: "M10_UPSTREAM_STAGE_BLOCKED", message: msg, parameter: moduleId.rawValue)
            }

            aggregatedAssumptions.append(contentsOf: env.result.trace.assumptions)
            aggregatedSteps.append(contentsOf: env.result.trace.steps)
            aggregatedWarnings.append(contentsOf: env.result.warnings)
            for s in env.result.trace.sources {
                appendSourceDedup(s)
            }
        }

        inspectStage(.m02, envelope: input.m02ColdRoom)
        inspectStage(.m01, envelope: input.m01Cycle)
        inspectStage(.m03, envelope: input.m03Compressor)

        // M04 can hold Evaporator and/or Condenser; track M04 presence cleanly
        if input.m04Evaporator == nil && input.m04Condenser == nil {
            missingModules.append(.m04)
        } else {
            if let evap = input.m04Evaporator {
                inspectStage(.m04, envelope: evap)
            }
            if let cond = input.m04Condenser {
                inspectStage(.m04, envelope: cond)
            }
        }

        inspectStage(.m05, envelope: input.m05PipingAndValve)
        inspectStage(.m06, envelope: input.m06Vessels)
        inspectStage(.m07, envelope: input.m07TwoStage)
        inspectStage(.m08, envelope: input.m08ChargeAndRetrofit)
        inspectStage(.m09, envelope: input.m09EnergyAndCost)

        guard !includedModules.isEmpty else {
            trace.addBlocker(
                code: "M10_NO_MODULES_PROVIDED",
                message: "At least one module result (M01–M09) must be provided to compose a project."
            )
            return trace.build(output: nil)
        }

        if !missingModules.isEmpty {
            let missingList = missingModules.map(\.rawValue).joined(separator: ", ")
            let msg = "Partial project report: omitted modules [\(missingList)]."
            diagnostics.append(
                M10EngineeringDiagnostic(
                    severity: .info,
                    code: "M10_PARTIAL_PROJECT_SECTIONS",
                    message: msg,
                    relatedModules: missingModules
                )
            )
            trace.addInfo(code: "M10_PARTIAL_PROJECT_SECTIONS", message: msg)
        }

        func tracedRefrigerant<T>(from envelope: M10StageEnvelope<T>?) -> Refrigerant? {
            guard let raw = envelope?.result.trace.inputs.first(where: { $0.key == "refrigerant" })?.valueDisplay else {
                return nil
            }
            return Refrigerant(rawValue: raw)
        }

        // Cross-module refrigerant consistency check
        var observedRefrigerants: [(ModuleID, Refrigerant)] = []
        if let m01Out = input.m01Cycle?.result.output {
            observedRefrigerants.append((.m01, m01Out.refrigerant))
        }
        if let m03Ref = tracedRefrigerant(from: input.m03Compressor) {
            observedRefrigerants.append((.m03, m03Ref))
        }
        if let m04Evap = input.m04Evaporator?.result.output {
            observedRefrigerants.append((.m04, m04Evap.refrigerant))
        }
        if let m04Cond = input.m04Condenser?.result.output {
            observedRefrigerants.append((.m04, m04Cond.refrigerant))
        }
        if let m05Ref = tracedRefrigerant(from: input.m05PipingAndValve) {
            observedRefrigerants.append((.m05, m05Ref))
        }
        if let m06Out = input.m06Vessels?.result.output {
            observedRefrigerants.append((.m06, m06Out.refrigerant))
        }
        if let m07Out = input.m07TwoStage?.result.output {
            observedRefrigerants.append((.m07, m07Out.refrigerant))
        }
        if let m08Charge = input.m08ChargeAndRetrofit?.result.output?.charge {
            observedRefrigerants.append((.m08, m08Charge.refrigerant))
        }

        let distinctRefs = Set(observedRefrigerants.map(\.1))
        if distinctRefs.count > 1 {
            let summary = observedRefrigerants.map { "\($0.0.rawValue)=\($0.1.rawValue)" }.joined(separator: ", ")
            let msg = "Refrigerant mismatch across composed modules: \(summary). All connected stages must use the same refrigerant."
            diagnostics.append(
                M10EngineeringDiagnostic(
                    severity: .blocker,
                    code: "M10_REFRIGERANT_MISMATCH",
                    message: msg,
                    relatedModules: observedRefrigerants.map(\.0)
                )
            )
            trace.addBlocker(code: "M10_REFRIGERANT_MISMATCH", message: msg)
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        // Cross-module thermal & saturation consistency checks (non-blocking warnings where sizing mismatch occurs)
        let selectedCompressor: M03AcceptedCandidate? = {
            guard let m03Out = input.m03Compressor?.result.output else { return nil }
            guard input.selectedM03CandidateIndex >= 0,
                  input.selectedM03CandidateIndex < m03Out.acceptedCandidates.count
            else { return nil }
            return m03Out.acceptedCandidates[input.selectedM03CandidateIndex]
        }()

        if let m03Out = input.m03Compressor?.result.output, selectedCompressor == nil {
            if m03Out.acceptedCandidates.isEmpty {
                trace.addBlocker(
                    code: "M10_NO_ACCEPTED_COMPRESSOR",
                    message: "M03 compressor selection yielded 0 accepted candidates.",
                    parameter: "m03Compressor"
                )
                return trace.build(output: nil)
            } else {
                trace.addBlocker(
                    code: "M10_INVALID_CANDIDATE_INDEX",
                    message: "selectedM03CandidateIndex (\(input.selectedM03CandidateIndex)) is out of bounds for acceptedCandidates.",
                    parameter: "selectedM03CandidateIndex"
                )
                return trace.build(output: nil)
            }
        }

        if let m02Out = input.m02ColdRoom?.result.output, let comp = selectedCompressor {
            if comp.totalCoolingCapacity < m02Out.requiredEquipmentCapacity {
                let msg = "Selected compressor capacity (\(String(format: "%.2f", comp.totalCoolingCapacity.value(in: .kilowatt))) kW) is below M02 required capacity (\(String(format: "%.2f", m02Out.requiredEquipmentCapacity.value(in: .kilowatt))) kW)."
                diagnostics.append(
                    M10EngineeringDiagnostic(
                        severity: .warning,
                        code: "M10_COMPRESSOR_UNDERSIZED",
                        message: msg,
                        relatedModules: [.m02, .m03]
                    )
                )
                trace.addWarning(code: "M10_COMPRESSOR_UNDERSIZED", message: msg)
            }
        }

        if let condOut = input.m04Condenser?.result.output {
            let rejectedThermalPower: ThermalPower? =
                input.m01Cycle?.result.output?.condenserHeatRejection
                ?? input.m07TwoStage?.result.output?.condenserHeatRejection
            if let qk = rejectedThermalPower, condOut.heatDuty < qk {
                let msg = "M04 condenser duty (\(String(format: "%.2f", condOut.heatDuty.value(in: .kilowatt))) kW) is smaller than cycle heat rejection (\(String(format: "%.2f", qk.value(in: .kilowatt))) kW)."
                diagnostics.append(
                    M10EngineeringDiagnostic(
                        severity: .warning,
                        code: "M10_CONDENSER_UNDERSIZED",
                        message: msg,
                        relatedModules: [.m01, .m03, .m04]
                    )
                )
                trace.addWarning(code: "M10_CONDENSER_UNDERSIZED", message: msg)
            }
        }

        // Build BOM cleanly with zero invented catalog SKUs
        var bomItems: [M10BOMItem] = []
        var nextLine = 1
        var hasGenericSizingItems = false

        if let comp = selectedCompressor {
            let parallelCount: Int = {
                if let raw = input.m03Compressor?.result.trace.inputs.first(where: { $0.key == "parallelCount" })?.valueDisplay,
                   let parsed = Int(raw), parsed >= 1 {
                    return parsed
                }
                let unitKW = comp.coolingCapacityPerUnit.value(in: .kilowatt)
                let totalKW = comp.totalCoolingCapacity.value(in: .kilowatt)
                if unitKW > 0.0 {
                    return max(1, Int((totalKW / unitKW).rounded()))
                }
                return 1
            }()
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m03,
                    category: .compressor,
                    name: "Refrigeration Compressor (\(comp.motorVersion.rawValue))",
                    manufacturerOrStandard: comp.manufacturer.rawValue,
                    modelOrSizingSpec: comp.model,
                    quantity: .count(parallelCount),
                    hasCatalogPartNumber: true,
                    sourceId: comp.sourceId
                )
            )
            nextLine += 1
        }

        if let evap = input.m04Evaporator?.result.output {
            hasGenericSizingItems = true
            let areaText = evap.requiredArea.map { String(format: ", A = %.2f m²", $0.value(in: .squareMeter)) } ?? ""
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m04,
                    category: .evaporator,
                    name: "Evaporator Heat Exchanger (sizing spec)",
                    manufacturerOrStandard: "EN 12900 / GOST",
                    modelOrSizingSpec: "Q0 = \(String(format: "%.2f", evap.heatDuty.value(in: .kilowatt))) kW, LMTD = \(String(format: "%.2f", evap.lmtd.value(in: .kelvinDelta))) K\(areaText)",
                    quantity: .count(1),
                    hasCatalogPartNumber: false,
                    sourceId: input.m04Evaporator?.result.trace.sources.first?.sourceId
                )
            )
            nextLine += 1
        }

        if let cond = input.m04Condenser?.result.output {
            hasGenericSizingItems = true
            let areaText = cond.requiredArea.map { String(format: ", A = %.2f m²", $0.value(in: .squareMeter)) } ?? ""
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m04,
                    category: .condenser,
                    name: "Condenser Heat Exchanger (sizing spec)",
                    manufacturerOrStandard: "EN 12900 / GOST",
                    modelOrSizingSpec: "Qk = \(String(format: "%.2f", cond.heatDuty.value(in: .kilowatt))) kW, LMTD = \(String(format: "%.2f", cond.lmtd.value(in: .kelvinDelta))) K\(areaText)",
                    quantity: .count(1),
                    hasCatalogPartNumber: false,
                    sourceId: input.m04Condenser?.result.trace.sources.first?.sourceId
                )
            )
            nextLine += 1
        }

        if let m05 = input.m05PipingAndValve?.result.output {
            if let valve = m05.valve {
                hasGenericSizingItems = true
                bomItems.append(
                    M10BOMItem(
                        lineNumber: nextLine,
                        moduleId: .m05,
                        category: .expansionValve,
                        name: "Expansion Valve (\(valve.valveType.rawValue.uppercased()))",
                        manufacturerOrStandard: "Sizing specification (no catalog SKU)",
                        modelOrSizingSpec: "Kv >= \(String(format: "%.4f", valve.requiredKv.value(in: .kv))) m³/h",
                        quantity: .count(1),
                        hasCatalogPartNumber: false,
                        sourceId: input.m05PipingAndValve?.result.trace.sources.first?.sourceId
                    )
                )
                nextLine += 1
            }
            for line in m05.lines {
                hasGenericSizingItems = true
                bomItems.append(
                    M10BOMItem(
                        lineNumber: nextLine,
                        moduleId: .m05,
                        category: .piping,
                        name: "Refrigerant Line (\(line.role.rawValue) — \(line.id))",
                        manufacturerOrStandard: "Darcy-Weisbach sizing",
                        modelOrSizingSpec: "L_eq = \(String(format: "%.2f", line.equivalentLengthUsed.value(in: .meter))) m, dP = \(String(format: "%.3f", line.pressureDrop.value(in: .bar))) Δbar",
                        quantity: .length(line.equivalentLengthUsed),
                        hasCatalogPartNumber: false,
                        sourceId: input.m05PipingAndValve?.result.trace.sources.first?.sourceId
                    )
                )
                nextLine += 1
            }
        }

        if let m06 = input.m06Vessels?.result.output {
            hasGenericSizingItems = true
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m06,
                    category: .vessel,
                    name: "Liquid Receiver (TR TS 032/2013 Group \(m06.trTs032FluidGroup))",
                    manufacturerOrStandard: "TR TS 032/2013",
                    modelOrSizingSpec: "V >= \(String(format: "%.1f", m06.requiredReceiverVolume.value(in: .liter))) L, PS = \(String(format: "%.2f", m06.designGaugePressure.value(in: .bar))) bar(g)",
                    quantity: .volume(m06.requiredReceiverVolume),
                    hasCatalogPartNumber: false,
                    sourceId: input.m06Vessels?.result.trace.sources.first?.sourceId
                )
            )
            nextLine += 1
        }

        if let m08Charge = input.m08ChargeAndRetrofit?.result.output?.charge {
            hasGenericSizingItems = true
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m08,
                    category: .refrigerantCharge,
                    name: "Refrigerant Charge \(m08Charge.refrigerant.rawValue) (\(m08Charge.safetyClass.rawValue))",
                    manufacturerOrStandard: "GOST EN 378-1",
                    modelOrSizingSpec: "Total charge = \(String(format: "%.3f", m08Charge.totalCharge.value(in: .kilogram))) kg",
                    quantity: .mass(m08Charge.totalCharge),
                    hasCatalogPartNumber: false,
                    sourceId: input.m08ChargeAndRetrofit?.result.trace.sources.first?.sourceId
                )
            )
            nextLine += 1
        }

        if let m09 = input.m09EnergyAndCost?.result.output {
            hasGenericSizingItems = true
            bomItems.append(
                M10BOMItem(
                    lineNumber: nextLine,
                    moduleId: .m09,
                    category: .energySystem,
                    name: "Annual Electrical Consumption Estimate",
                    manufacturerOrStandard: "SP 131.13330 / EN 14825",
                    modelOrSizingSpec: "Cost = \(String(format: "%.2f", m09.annualElectricityCost.amount)) \(m09.annualElectricityCost.currency.rawValue)/yr",
                    quantity: .electricalEnergy(m09.annualElectricalEnergy),
                    hasCatalogPartNumber: false,
                    sourceId: input.m09EnergyAndCost?.result.trace.sources.first?.sourceId
                )
            )
            nextLine += 1
        }

        if hasGenericSizingItems {
            trace.addWarning(
                code: "M10_BOM_GENERIC_SIZING_ITEM",
                message: "One or more BOM lines represent engineering sizing specifications without manufacturer catalog part numbers."
            )
        }

        // System Balance
        let m01Out = input.m01Cycle?.result.output
        let m02Out = input.m02ColdRoom?.result.output
        let m07Out = input.m07TwoStage?.result.output
        let m08Out = input.m08ChargeAndRetrofit?.result.output
        let m09Out = input.m09EnergyAndCost?.result.output

        let systemBalance = M10SystemBalance(
            refrigerant: observedRefrigerants.first?.1,
            requiredCoolingCapacity: m02Out?.requiredEquipmentCapacity,
            selectedCompressorCapacity: selectedCompressor?.totalCoolingCapacity,
            evaporatorDuty: input.m04Evaporator?.result.output?.heatDuty,
            condenserDuty: input.m04Condenser?.result.output?.heatDuty ?? m01Out?.condenserHeatRejection ?? m07Out?.condenserHeatRejection,
            maxElectricalPower: selectedCompressor?.totalPowerInput ?? m01Out?.electricalPowerInput ?? m07Out?.totalElectricalPower,
            nominalCurrent: selectedCompressor?.operatingCurrentPerUnit,
            designCOP: selectedCompressor?.cop ?? m01Out?.copEffective ?? m01Out?.copTheoretical ?? m07Out?.systemCopEffective ?? m07Out?.systemCopShaft,
            seasonalCOP: m09Out?.seasonalCOP,
            totalRefrigerantCharge: m08Out?.charge?.totalCharge,
            annualElectricalEnergy: m09Out?.annualElectricalEnergy,
            annualElectricityCost: m09Out?.annualElectricityCost
        )

        trace.addStep(
            id: "M10-01",
            description: "Aggregated project engineering balance & BOM",
            equation: "Modules=[\(includedModules.map(\.rawValue).joined(separator: ","))], BOM lines=\(bomItems.count)",
            result: "Assumptions=\(aggregatedAssumptions.count), Steps=\(aggregatedSteps.count), Sources=\(aggregatedSources.count)",
            sourceRef: "GOST 21.110-2013"
        )

        // Deterministic JSON serialization
        let deterministicBundle = M10DeterministicReportBundle(
            projectId: input.projectId,
            projectName: input.projectName,
            language: input.language,
            mode: input.mode,
            includedModules: includedModules,
            missingModules: missingModules,
            systemBalance: systemBalance,
            billOfMaterials: bomItems,
            consistencyDiagnostics: diagnostics,
            assumptions: aggregatedAssumptions,
            steps: aggregatedSteps,
            sources: aggregatedSources
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let reportJSON: String
        do {
            let jsonData = try encoder.encode(deterministicBundle)
            reportJSON = String(data: jsonData, encoding: .utf8) ?? "{}"
        } catch {
            trace.addBlocker(code: "M10_SERIALIZATION_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }

        // Deterministic CSV BOM
        var csvLines = ["line_number,module,category,name,manufacturer_or_standard,model_or_sizing_spec,quantity,has_catalog_part_number,source_id"]
        for item in bomItems {
            let row = [
                "\(item.lineNumber)",
                item.moduleId.rawValue,
                item.category.rawValue,
                escapeCSV(item.name),
                escapeCSV(item.manufacturerOrStandard),
                escapeCSV(item.modelOrSizingSpec),
                escapeCSV(item.quantity.displayString),
                item.hasCatalogPartNumber ? "true" : "false",
                escapeCSV(item.sourceId ?? "")
            ].joined(separator: ",")
            csvLines.append(row)
        }
        let csvBOM = csvLines.joined(separator: "\n")

        // Combine local M10 warnings with upstream warnings cleanly
        let allAggregatedWarnings = aggregatedWarnings + trace.warnings

        return trace.build(
            output: M10ProjectOutput(
                projectId: input.projectId,
                projectName: input.projectName,
                includedModules: includedModules,
                missingModules: missingModules,
                systemBalance: systemBalance,
                billOfMaterials: bomItems,
                consistencyDiagnostics: diagnostics,
                aggregatedAssumptions: aggregatedAssumptions,
                aggregatedSteps: aggregatedSteps,
                aggregatedWarnings: allAggregatedWarnings,
                aggregatedSources: aggregatedSources,
                reportPayloadJSON: reportJSON,
                csvBOM: csvBOM
            )
        )
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
