import CalculationCore
import CanonicalCoding
import Foundation

// MARK: - Decoupled Input Bundle (ADR-03-02: Zero Dependency on ProjectStore)

public struct ReportSourceSection: Sendable, Hashable {
    public let sectionId: String
    public let moduleId: ModuleID
    public let title: String
    public let runId: String
    public let runResultDigest: String
    public let status: CalculationStatus
    public let isStaleForDraft: Bool
    public let isStaleForFinal: Bool
    public let hasCatalogChangeWarning: Bool
    public let hasUserSuppliedData: Bool
    public let trace: CalculationTrace
    public let typedResults: [ReportValueRow]
    public let statePoints: [ReportStatePoint]
    public let lineage: [ReportLineageRow]
    public let charts: [ReportChart]

    public init(
        sectionId: String,
        moduleId: ModuleID,
        title: String,
        runId: String,
        runResultDigest: String,
        status: CalculationStatus,
        isStaleForDraft: Bool = false,
        isStaleForFinal: Bool = false,
        hasCatalogChangeWarning: Bool = false,
        hasUserSuppliedData: Bool = false,
        trace: CalculationTrace,
        typedResults: [ReportValueRow] = [],
        statePoints: [ReportStatePoint] = [],
        lineage: [ReportLineageRow] = [],
        charts: [ReportChart] = []
    ) {
        self.sectionId = sectionId
        self.moduleId = moduleId
        self.title = title
        self.runId = runId
        self.runResultDigest = runResultDigest
        self.status = status
        self.isStaleForDraft = isStaleForDraft
        self.isStaleForFinal = isStaleForFinal
        self.hasCatalogChangeWarning = hasCatalogChangeWarning
        self.hasUserSuppliedData = hasUserSuppliedData
        self.trace = trace
        self.typedResults = typedResults
        self.statePoints = statePoints
        self.lineage = lineage
        self.charts = charts
    }
}

public struct ReportSourceBundle: Sendable, Hashable {
    public let projectId: String?
    public let projectName: String
    public let generatedAtISO: String
    public let appVersion: String
    public let coreVersion: String
    public let catalog: ReportCatalogIdentity?
    public let requestedKind: ReportDocumentKind
    public let language: ReportLanguage
    public let sections: [ReportSourceSection]
    public let missingModules: [ModuleID]
    public let billOfMaterials: [M10BOMItem]
    public let additionalSources: [ReportSourceEntry]
    public let embeddedPHDiagramSVG: String?

    public init(
        projectId: String?,
        projectName: String,
        generatedAtISO: String,
        appVersion: String,
        coreVersion: String,
        catalog: ReportCatalogIdentity? = nil,
        requestedKind: ReportDocumentKind,
        language: ReportLanguage = .ru,
        sections: [ReportSourceSection],
        missingModules: [ModuleID] = [],
        billOfMaterials: [M10BOMItem] = [],
        additionalSources: [ReportSourceEntry] = [],
        embeddedPHDiagramSVG: String? = nil
    ) {
        self.projectId = projectId
        self.projectName = projectName
        self.generatedAtISO = generatedAtISO
        self.appVersion = appVersion
        self.coreVersion = coreVersion
        self.catalog = catalog
        self.requestedKind = requestedKind
        self.language = language
        self.sections = sections
        self.missingModules = missingModules
        self.billOfMaterials = billOfMaterials
        self.additionalSources = additionalSources
        self.embeddedPHDiagramSVG = embeddedPHDiagramSVG
    }
}

// MARK: - Validation Errors

public enum ReportValidationError: Error, Sendable, Equatable, LocalizedError {
    case noSections
    case missingAssumptions(expectedCount: Int, actualCount: Int)
    case missingDiagnostics(expectedCount: Int, actualCount: Int)
    case missingSourceCitation(sourceId: String)
    case missingSectionMarker(moduleId: ModuleID)
    case missingDraftWatermark
    case documentIntegrityMismatch(expected: String, actual: String)
    case runIntegrityMismatch(sectionId: String)
    case finalReportViolatesInvariants(reasons: [String])
    case unsafeEmbeddedSVG(String)

    public var errorDescription: String? {
        switch self {
        case .noSections:
            return "Cannot build report: at least one calculated module section is required (RV-04/RE-T05)."
        case .missingAssumptions(let expected, let actual):
            return "RV-01 violated: assumptionsRegister has \(actual) entries, expected \(expected)."
        case .missingDiagnostics(let expected, let actual):
            return "RV-02 violated: diagnosticsRegister has \(actual) entries, expected \(expected)."
        case .missingSourceCitation(let sourceId):
            return "RV-03 violated: referenced sourceId '\(sourceId)' is missing from sourcesRegister."
        case .missingSectionMarker(let moduleId):
            return "RV-04 violated: omitted module '\(moduleId.rawValue)' lacks explicit .missingSection block."
        case .missingDraftWatermark:
            return "RV-05 violated: draft report must include a non-empty draftWatermark."
        case .documentIntegrityMismatch(let expected, let actual):
            return "RV-06 violated: documentSHA256 '\(actual)' does not match recomputed digest '\(expected)'."
        case .runIntegrityMismatch(let sectionId):
            return "RV-06 violated: section '\(sectionId)' missing matching runId/runResultDigest in integrity map."
        case .finalReportViolatesInvariants(let reasons):
            return "RV-05 violated: final report cannot be certified: \(reasons.joined(separator: "; "))."
        case .unsafeEmbeddedSVG(let detail):
            return "Unsafe embedded SVG rejected: \(detail)"
        }
    }
}

// MARK: - Builder & Completeness Validator (RV-01 .. RV-07)

/// Builds and validates canonical `EngineeringReportDocument` strictly enforcing `RV-01`..`RV-07`.
/// Note `RV-07`: Accepts zero `Entitlements` parameters; report completeness is identical for Free and Pro.
public enum ReportDocumentBuilder {
    private static let fixedModuleOrder: [ModuleID: Int] = [
        .m02: 1, .m01: 2, .m03: 3, .m04: 4, .m05: 5,
        .m06: 6, .m07: 7, .m08: 8, .m09: 9, .m11: 10,
        .m12: 11, .m13: 12, .m14: 13, .m15: 14, .m10: 15
    ]

    public static func build(from bundle: ReportSourceBundle) throws -> EngineeringReportDocument {
        guard !bundle.sections.isEmpty else {
            throw ReportValidationError.noSections
        }

        let orderedSections = bundle.sections.sorted {
            let lhsRank = fixedModuleOrder[$0.moduleId] ?? 99
            let rhsRank = fixedModuleOrder[$1.moduleId] ?? 99
            if lhsRank != rhsRank { return lhsRank < rhsRank }
            return $0.sectionId < $1.sectionId
        }

        // RV-05: determine whether `.final` certification criteria (§3.9) are satisfied;
        // otherwise downgrade to `.draft` with explicit watermark.
        var finalDisqualifiers: [String] = []
        for s in orderedSections {
            if s.status == .blocked {
                finalDisqualifiers.append("\(s.sectionId) is blocked")
            }
            if s.isStaleForFinal {
                finalDisqualifiers.append("\(s.sectionId) is stale for final report")
            }
            if s.hasCatalogChangeWarning {
                finalDisqualifiers.append("\(s.sectionId) used a different catalog snapshot")
            }
            if s.hasUserSuppliedData {
                finalDisqualifiers.append("\(s.sectionId) relies on user_supplied equipment records")
            }
        }
        if bundle.additionalSources.contains(where: { $0.verificationStatus != "verified" || $0.isUserSupplied }) {
            finalDisqualifiers.append("unverified or user_supplied source cited")
        }

        let effectiveKind: ReportDocumentKind
        let watermark: String?
        if bundle.requestedKind == .final && !finalDisqualifiers.isEmpty {
            effectiveKind = .draft
            watermark = bundle.language == .ru
                ? "ЧЕРНОВИК — не для согласования (\(finalDisqualifiers.joined(separator: "; ")))"
                : "DRAFT — NOT FOR APPROVAL (\(finalDisqualifiers.joined(separator: "; ")))"
        } else if bundle.requestedKind == .draft {
            effectiveKind = .draft
            watermark = bundle.language == .ru ? "ЧЕРНОВИК — не для согласования" : "DRAFT — NOT FOR APPROVAL"
        } else {
            effectiveKind = .final
            watermark = nil
        }

        var reportSections: [ReportSection] = []
        var assumptionsRegister: [ReportAssumptionEntry] = []
        var diagnosticsRegister: [ReportDiagnosticEntry] = []
        var sourcesRegister: [ReportSourceEntry] = []
        var runDigests: [String: String] = [:]
        var modesByModule: [ModuleID: CalculationMode] = [:]
        var thermoBackends: Set<String> = []

        func registerSource(_ entry: ReportSourceEntry) {
            if !sourcesRegister.contains(where: { $0.citation.sourceId == entry.citation.sourceId }) {
                sourcesRegister.append(entry)
            }
        }

        for extra in bundle.additionalSources {
            registerSource(extra)
        }

        for src in orderedSections {
            modesByModule[src.moduleId] = src.trace.mode
            if let backend = src.trace.thermoBackend, !backend.isEmpty {
                thermoBackends.insert(backend)
            }
            runDigests[src.sectionId] = src.runResultDigest

            var blocks: [ReportBlock] = []
            let inputRows = src.trace.inputs.map {
                ReportValueRow(key: $0.key, label: $0.label, displayValue: $0.valueDisplay)
            }
            if !inputRows.isEmpty {
                blocks.append(.inputs(inputRows))
            }
            if !src.trace.assumptions.isEmpty {
                blocks.append(.assumptions(src.trace.assumptions))
                for assumption in src.trace.assumptions {
                    assumptionsRegister.append(ReportAssumptionEntry(moduleId: src.moduleId, assumption: assumption))
                }
            }
            if !src.trace.steps.isEmpty {
                blocks.append(.formulaSteps(src.trace.steps))
            }
            if !src.statePoints.isEmpty {
                blocks.append(.statePoints(src.statePoints))
            }
            if !src.typedResults.isEmpty {
                blocks.append(.results(src.typedResults))
            }
            let combinedDiagnostics = src.trace.warnings + src.trace.blockers
            if !combinedDiagnostics.isEmpty {
                blocks.append(.diagnostics(combinedDiagnostics))
                for diag in combinedDiagnostics {
                    diagnosticsRegister.append(ReportDiagnosticEntry(moduleId: src.moduleId, diagnostic: diag))
                }
            }
            if !src.lineage.isEmpty {
                blocks.append(.lineage(src.lineage))
            }
            for chart in src.charts {
                blocks.append(.chart(chart))
            }

            for citation in src.trace.sources {
                registerSource(
                    ReportSourceEntry(
                        citation: citation,
                        verificationStatus: src.hasUserSuppliedData ? "user_supplied" : "verified",
                        isUserSupplied: src.hasUserSuppliedData
                    )
                )
            }

            reportSections.append(
                ReportSection(
                    sectionId: src.sectionId,
                    moduleId: src.moduleId,
                    runId: src.runId,
                    runResultDigest: src.runResultDigest,
                    title: src.title,
                    blocks: blocks
                )
            )
        }

        // RV-04: explicit missing section markers with zero invented data
        for missing in bundle.missingModules.sorted(by: { $0.rawValue < $1.rawValue }) {
            let reason = bundle.language == .ru
                ? "Модуль не включён в состав данного проекта"
                : "Module not included in this project"
            reportSections.append(
                ReportSection(
                    sectionId: "\(missing.rawValue).missing",
                    moduleId: missing,
                    runId: nil,
                    runResultDigest: nil,
                    title: "\(missing.rawValue) (omitted)",
                    blocks: [.missingSection(moduleId: missing, reason: reason)]
                )
            )
        }

        let header = ReportHeader(
            projectId: bundle.projectId,
            projectName: bundle.projectName,
            generatedAtISO: bundle.generatedAtISO,
            appVersion: bundle.appVersion,
            coreVersion: bundle.coreVersion,
            thermoBackends: thermoBackends.sorted(),
            catalog: bundle.catalog,
            calculationModes: modesByModule,
            draftWatermark: watermark
        )

        let validatedSVG = try bundle.embeddedPHDiagramSVG.map { try validateSafeSVG($0) }

        let unsignedShell = UnsignedReportPayload(
            documentFormatVersion: 1,
            reportKind: effectiveKind,
            language: bundle.language,
            header: header,
            sections: reportSections,
            assumptionsRegister: assumptionsRegister,
            diagnosticsRegister: diagnosticsRegister,
            sourcesRegister: sourcesRegister,
            billOfMaterials: bundle.billOfMaterials,
            embeddedPHDiagramSVG: validatedSVG
        )
        let docSHA256 = try CanonicalJSON.digest(unsignedShell)

        let document = EngineeringReportDocument(
            documentFormatVersion: 1,
            reportKind: effectiveKind,
            language: bundle.language,
            header: header,
            sections: reportSections,
            assumptionsRegister: assumptionsRegister,
            diagnosticsRegister: diagnosticsRegister,
            sourcesRegister: sourcesRegister,
            billOfMaterials: bundle.billOfMaterials,
            embeddedPHDiagramSVG: validatedSVG,
            integrity: ReportIntegrity(
                documentSHA256: docSHA256,
                runResultDigests: runDigests,
                resultDigestPolicy: ResultDigestPolicy.v1Identifier
            )
        )

        try validate(document, against: bundle)
        return document
    }

    /// Independently enforces `RV-01`..`RV-07` against an already-constructed `EngineeringReportDocument`.
    public static func validate(
        _ document: EngineeringReportDocument,
        against bundle: ReportSourceBundle
    ) throws {
        // RV-01: Every assumption from every bundle trace must be present in assumptionsRegister
        let expectedAssumptions = bundle.sections.flatMap { s in
            s.trace.assumptions.map { ReportAssumptionEntry(moduleId: s.moduleId, assumption: $0) }
        }
        for entry in expectedAssumptions where !document.assumptionsRegister.contains(entry) {
            throw ReportValidationError.missingAssumptions(
                expectedCount: expectedAssumptions.count,
                actualCount: document.assumptionsRegister.count
            )
        }

        // RV-02: Every warning/blocker from every bundle trace must be present in diagnosticsRegister
        let expectedDiagnostics = bundle.sections.flatMap { s in
            (s.trace.warnings + s.trace.blockers).map { ReportDiagnosticEntry(moduleId: s.moduleId, diagnostic: $0) }
        }
        for entry in expectedDiagnostics where !document.diagnosticsRegister.contains(entry) {
            throw ReportValidationError.missingDiagnostics(
                expectedCount: expectedDiagnostics.count,
                actualCount: document.diagnosticsRegister.count
            )
        }

        // RV-03: Every cited sourceId in traces and BOM must exist in sourcesRegister
        let knownSourceIds = Set(document.sourcesRegister.map(\.citation.sourceId))
        for s in bundle.sections {
            for cit in s.trace.sources where !knownSourceIds.contains(cit.sourceId) {
                throw ReportValidationError.missingSourceCitation(sourceId: cit.sourceId)
            }
        }
        for item in document.billOfMaterials {
            if let sid = item.sourceId, !sid.isEmpty, !knownSourceIds.contains(sid) {
                throw ReportValidationError.missingSourceCitation(sourceId: sid)
            }
        }

        // RV-04: Every missingModule declared in bundle must have an explicit .missingSection block
        for missing in bundle.missingModules {
            let hasMarker = document.sections.contains { sec in
                sec.blocks.contains { block in
                    if case .missingSection(let mId, _) = block { return mId == missing }
                    return false
                }
            }
            if !hasMarker {
                throw ReportValidationError.missingSectionMarker(moduleId: missing)
            }
        }

        // RV-05: Final reports cannot contain blocked, stale, catalog-mismatch, user_supplied, or unverified sources;
        // draft reports must carry an explicit non-empty watermark.
        if document.reportKind == .final {
            var violations: [String] = []
            for s in bundle.sections {
                if s.status == .blocked { violations.append("\(s.sectionId) is blocked") }
                if s.isStaleForFinal { violations.append("\(s.sectionId) is stale") }
                if s.hasCatalogChangeWarning { violations.append("\(s.sectionId) has catalog change warning") }
                if s.hasUserSuppliedData { violations.append("\(s.sectionId) has user_supplied data") }
            }
            if document.sourcesRegister.contains(where: { $0.verificationStatus != "verified" || $0.isUserSupplied }) {
                violations.append("sourcesRegister contains unverified or user_supplied source")
            }
            if !violations.isEmpty {
                throw ReportValidationError.finalReportViolatesInvariants(reasons: violations)
            }
        } else {
            let wm = document.header.draftWatermark?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if wm.isEmpty {
                throw ReportValidationError.missingDraftWatermark
            }
        }

        // RV-06: Every non-missing section has runId + matching digest in integrity map,
        // and documentSHA256 matches recomputed CanonicalJSON digest of unsigned payload.
        for sec in document.sections {
            let isMissing = sec.blocks.contains {
                if case .missingSection = $0 { return true }
                return false
            }
            if !isMissing {
                guard let digest = sec.runResultDigest,
                      sec.runId != nil,
                      document.integrity.runResultDigests[sec.sectionId] == digest
                else {
                    throw ReportValidationError.runIntegrityMismatch(sectionId: sec.sectionId)
                }
            }
        }

        if let svg = document.embeddedPHDiagramSVG {
            _ = try validateSafeSVG(svg)
        }

        let unsignedShell = UnsignedReportPayload(
            documentFormatVersion: document.documentFormatVersion,
            reportKind: document.reportKind,
            language: document.language,
            header: document.header,
            sections: document.sections,
            assumptionsRegister: document.assumptionsRegister,
            diagnosticsRegister: document.diagnosticsRegister,
            sourcesRegister: document.sourcesRegister,
            billOfMaterials: document.billOfMaterials,
            embeddedPHDiagramSVG: document.embeddedPHDiagramSVG
        )
        let recomputedDocSHA256 = try CanonicalJSON.digest(unsignedShell)
        if recomputedDocSHA256 != document.integrity.documentSHA256 {
            throw ReportValidationError.documentIntegrityMismatch(
                expected: recomputedDocSHA256,
                actual: document.integrity.documentSHA256
            )
        }
    }

    /// Strict inline SVG safety check: must be `<svg>...</svg>` with zero script/event-handler injection.
    public static func validateSafeSVG(_ rawSVG: String) throws -> String {
        let trimmed = rawSVG.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        guard lower.hasPrefix("<svg") && lower.hasSuffix("</svg>") else {
            throw ReportValidationError.unsafeEmbeddedSVG("Embedded SVG must start with '<svg' and end with '</svg>'.")
        }
        let forbiddenTokens = ["<script", "javascript:", "onerror=", "onload=", "onclick="]
        for token in forbiddenTokens where lower.contains(token) {
            throw ReportValidationError.unsafeEmbeddedSVG("Forbidden token '\(token)' found in embedded SVG.")
        }
        return trimmed
    }

    private struct UnsignedReportPayload: Encodable {
        let documentFormatVersion: Int
        let reportKind: ReportDocumentKind
        let language: ReportLanguage
        let header: ReportHeader
        let sections: [ReportSection]
        let assumptionsRegister: [ReportAssumptionEntry]
        let diagnosticsRegister: [ReportDiagnosticEntry]
        let sourcesRegister: [ReportSourceEntry]
        let billOfMaterials: [M10BOMItem]
        let embeddedPHDiagramSVG: String?
    }
}
