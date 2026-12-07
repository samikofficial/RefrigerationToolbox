import CoreUnits
import Foundation

/// Engineering module identifier (`M01`..`M15` per `01-ten-modules-spec.md` & `02-extended-modules-spec.md`).
public enum ModuleID: String, Sendable, Hashable, Codable, CaseIterable {
    case m01 = "M01"
    case m02 = "M02"
    case m03 = "M03"
    case m04 = "M04"
    case m05 = "M05"
    case m06 = "M06"
    case m07 = "M07"
    case m08 = "M08"
    case m09 = "M09"
    case m10 = "M10"
    case m11 = "M11"
    case m12 = "M12"
    case m13 = "M13"
    case m14 = "M14"
    case m15 = "M15"
}

/// Calculation mode: `.fast` applies explicitly logged standard assumptions;
/// `.detailed` requires explicit user parameters with zero silent defaults.
public enum CalculationMode: String, Sendable, Hashable, Codable {
    case fast
    case detailed
}

/// Overall validity status of a module calculation.
public enum CalculationStatus: String, Sendable, Hashable, Codable {
    case valid
    case warning
    case blocked
}

/// Recorded input parameter with explicit display unit for auditability.
public struct TracedInput: Sendable, Hashable, Codable {
    public let key: String
    public let label: String
    public let valueDisplay: String

    public init(key: String, label: String, valueDisplay: String) {
        self.key = key
        self.label = label
        self.valueDisplay = valueDisplay
    }
}

/// Explicit standard engineering assumption applied in `.fast` mode (AGENTS.md §2.2).
public struct CalculationAssumption: Sendable, Hashable, Codable {
    public let parameter: String
    public let assumedValueDisplay: String
    public let justification: String
    public let normativeBasis: String

    public init(
        parameter: String,
        assumedValueDisplay: String,
        justification: String,
        normativeBasis: String
    ) {
        self.parameter = parameter
        self.assumedValueDisplay = assumedValueDisplay
        self.justification = justification
        self.normativeBasis = normativeBasis
    }
}

/// Single traceable formula evaluation step.
public struct TraceStep: Sendable, Hashable, Codable {
    public let formulaId: String
    public let description: String
    public let equation: String
    public let resultDisplay: String
    public let sourceRef: String?

    public init(
        formulaId: String,
        description: String,
        equation: String,
        resultDisplay: String,
        sourceRef: String? = nil
    ) {
        self.formulaId = formulaId
        self.description = description
        self.equation = equation
        self.resultDisplay = resultDisplay
        self.sourceRef = sourceRef
    }
}

/// Provenance citation linking calculations to verified standards or manufacturer catalogs (AGENTS.md §2.6).
public struct SourceCitation: Sendable, Hashable, Codable {
    public let sourceId: String
    public let documentCode: String
    public let version: String?
    public let sectionOrPage: String?
    public let sha256: String?

    public init(
        sourceId: String,
        documentCode: String,
        version: String? = nil,
        sectionOrPage: String? = nil,
        sha256: String? = nil
    ) {
        self.sourceId = sourceId
        self.documentCode = documentCode
        self.version = version
        self.sectionOrPage = sectionOrPage
        self.sha256 = sha256
    }
}

/// Diagnostic message emitted during validation or calculation.
public struct CalculationWarning: Sendable, Hashable, Codable {
    public enum Severity: String, Sendable, Hashable, Codable {
        case info
        case warning
        case blocker
    }

    public let severity: Severity
    public let code: String
    public let message: String
    public let affectedParameter: String?

    public init(
        severity: Severity,
        code: String,
        message: String,
        affectedParameter: String? = nil
    ) {
        self.severity = severity
        self.code = code
        self.message = message
        self.affectedParameter = affectedParameter
    }
}

/// Complete audit trail returned with every calculation result (AGENTS.md §2.7).
public struct CalculationTrace: Sendable, Hashable, Codable {
    public let traceId: UUID
    public let moduleId: ModuleID
    public let mode: CalculationMode
    public let timestamp: Date
    public let thermoBackend: String?
    public let inputs: [TracedInput]
    public let assumptions: [CalculationAssumption]
    public let steps: [TraceStep]
    public let warnings: [CalculationWarning]
    public let blockers: [CalculationWarning]
    public let sources: [SourceCitation]

    public init(
        traceId: UUID = UUID(),
        moduleId: ModuleID,
        mode: CalculationMode,
        timestamp: Date = Date(),
        thermoBackend: String? = nil,
        inputs: [TracedInput] = [],
        assumptions: [CalculationAssumption] = [],
        steps: [TraceStep] = [],
        warnings: [CalculationWarning] = [],
        blockers: [CalculationWarning] = [],
        sources: [SourceCitation] = []
    ) {
        self.traceId = traceId
        self.moduleId = moduleId
        self.mode = mode
        self.timestamp = timestamp
        self.thermoBackend = thermoBackend
        self.inputs = inputs
        self.assumptions = assumptions
        self.steps = steps
        self.warnings = warnings
        self.blockers = blockers
        self.sources = sources
    }
}

/// Envelope returned by every `CalculationCore` solver.
/// `output` is strictly `nil` when `status == .blocked`.
public struct CalculationResult<Output: Sendable & Hashable & Codable>: Sendable, Hashable, Codable {
    public let output: Output?
    public let status: CalculationStatus
    public let warnings: [CalculationWarning]
    public let blockers: [CalculationWarning]
    public let trace: CalculationTrace

    public var isValid: Bool {
        status != .blocked && output != nil
    }

    public init(
        output: Output?,
        status: CalculationStatus,
        warnings: [CalculationWarning],
        blockers: [CalculationWarning],
        trace: CalculationTrace
    ) {
        self.output = output
        self.status = status
        self.warnings = warnings
        self.blockers = blockers
        self.trace = trace
    }
}

// MARK: - Internal Shared Trace Builder

internal struct TraceBuilder {
    let moduleId: ModuleID
    let mode: CalculationMode
    var thermoBackend: String?
    var inputs: [TracedInput] = []
    var assumptions: [CalculationAssumption] = []
    var steps: [TraceStep] = []
    var warnings: [CalculationWarning] = []
    var blockers: [CalculationWarning] = []
    var sources: [SourceCitation] = []

    init(moduleId: ModuleID, mode: CalculationMode, thermoBackend: String? = nil) {
        self.moduleId = moduleId
        self.mode = mode
        self.thermoBackend = thermoBackend
    }

    mutating func addInput(_ key: String, label: String, value: String) {
        inputs.append(TracedInput(key: key, label: label, valueDisplay: value))
    }

    mutating func addAssumption(
        parameter: String,
        value: String,
        justification: String,
        normativeBasis: String
    ) {
        assumptions.append(
            CalculationAssumption(
                parameter: parameter,
                assumedValueDisplay: value,
                justification: justification,
                normativeBasis: normativeBasis
            )
        )
    }

    mutating func addStep(
        id: String,
        description: String,
        equation: String,
        result: String,
        sourceRef: String? = nil
    ) {
        steps.append(
            TraceStep(
                formulaId: id,
                description: description,
                equation: equation,
                resultDisplay: result,
                sourceRef: sourceRef
            )
        )
    }

    mutating func addInfo(code: String, message: String, parameter: String? = nil) {
        warnings.append(
            CalculationWarning(severity: .info, code: code, message: message, affectedParameter: parameter)
        )
    }

    mutating func addWarning(code: String, message: String, parameter: String? = nil) {
        warnings.append(
            CalculationWarning(severity: .warning, code: code, message: message, affectedParameter: parameter)
        )
    }

    mutating func addBlocker(code: String, message: String, parameter: String? = nil) {
        blockers.append(
            CalculationWarning(severity: .blocker, code: code, message: message, affectedParameter: parameter)
        )
    }

    mutating func addSource(_ citation: SourceCitation) {
        if !sources.contains(citation) {
            sources.append(citation)
        }
    }

    func build<Output: Sendable & Hashable & Codable>(output: Output?) -> CalculationResult<Output> {
        let finalOutput: Output?
        let status: CalculationStatus
        if !blockers.isEmpty {
            finalOutput = nil
            status = .blocked
        } else if output == nil {
            finalOutput = nil
            status = .blocked
        } else if warnings.contains(where: { $0.severity == .warning }) {
            finalOutput = output
            status = .warning
        } else {
            finalOutput = output
            status = .valid
        }

        let trace = CalculationTrace(
            moduleId: moduleId,
            mode: mode,
            thermoBackend: thermoBackend,
            inputs: inputs,
            assumptions: assumptions,
            steps: steps,
            warnings: warnings,
            blockers: blockers,
            sources: sources
        )

        return CalculationResult(
            output: finalOutput,
            status: status,
            warnings: warnings,
            blockers: blockers,
            trace: trace
        )
    }
}
