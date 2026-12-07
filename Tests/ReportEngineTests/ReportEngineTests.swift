import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

final class ReportEngineTests: XCTestCase {
    private func makeSampleBundle(
        projectName: String = "Cold Chamber #1",
        requestedKind: ReportDocumentKind = .final,
        isStaleForFinal: Bool = false,
        hasCatalogChangeWarning: Bool = false,
        hasUserSuppliedData: Bool = false,
        includeTraceSource: Bool = true,
        additionalSources: [ReportSourceEntry] = [],
        bomSourceId: String? = "gost-sp109",
        language: ReportLanguage = .ru
    ) throws -> ReportSourceBundle {
        let citation = SourceCitation(
            sourceId: "gost-sp109",
            documentCode: "SP 109.13330",
            version: "2012",
            sectionOrPage: "5.2"
        )
        let assumption = CalculationAssumption(
            parameter: "safetyFactor",
            assumedValueDisplay: "1.10",
            justification: "Fast Mode safety margin",
            normativeBasis: "01-ten-modules-spec.md §2"
        )
        let step = TraceStep(
            formulaId: "M02-01",
            description: "Transmission load",
            equation: "Q1 = U * A * dT",
            resultDisplay: "4.50 kW",
            sourceRef: "SP 109.13330"
        )
        let warning = CalculationWarning(
            severity: .warning,
            code: "M02_HIGH_INFILTRATION",
            message: "Frequent door openings"
        )
        let trace = CalculationTrace(
            traceId: UUID(),
            moduleId: .m02,
            mode: .fast,
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            thermoBackend: "CoolProp",
            inputs: [TracedInput(key: "chamberTemp", label: "Chamber Temp", valueDisplay: "-18.0 °C")],
            assumptions: [assumption],
            steps: [step],
            warnings: [warning],
            blockers: [],
            sources: includeTraceSource ? [citation] : []
        )
        let state = ThermodynamicState(
            refrigerant: .R448A,
            pressure: try AbsolutePressure.bar(3.5),
            temperature: try Temperature.celsius(-10.0),
            enthalpy: try Enthalpy.kJPerKg(370.0),
            entropy: try Entropy.kJPerKgK(1.65),
            density: try Density.kgPerM3(15.0),
            quality: .saturatedVapor,
            phase: .twoPhase,
            backendId: "CoolProp"
        )
        let statePoint = try ReportStatePoint(
            pointId: "1",
            description: "Evaporator outlet",
            state: state,
            atmosphericReference: .standardSeaLevel
        )

        let section = ReportSourceSection(
            sectionId: "M02",
            moduleId: .m02,
            title: "Cold Room Heat Load",
            runId: "run-0001",
            runResultDigest: String(repeating: "d", count: 64),
            status: .warning,
            isStaleForDraft: false,
            isStaleForFinal: isStaleForFinal,
            hasCatalogChangeWarning: hasCatalogChangeWarning,
            hasUserSuppliedData: hasUserSuppliedData,
            trace: trace,
            typedResults: [
                ReportValueRow(key: "requiredCapacity", label: "Required Cooling Capacity", typedValue: .thermalPower(try ThermalPower.kW(12.5))),
                ReportValueRow(key: "pressure", label: "Suction Pressure", typedValue: .pressure(.gauge(statePoint.pressureGauge))),
                ReportValueRow(key: "rollLimit", label: "Marine Roll Limit", typedValue: .angle(try Angle.degrees(22.5))),
                ReportValueRow(key: "oilViscosity", label: "Oil Viscosity", typedValue: .kinematicViscosity(try KinematicViscosity.cSt(68.0))),
                ReportValueRow(key: "powerFactor", label: "Power Factor", typedValue: .powerFactor(try PowerFactor(rawValue: 0.85))),
                ReportValueRow(key: "cableResistivity", label: "Copper Resistivity", typedValue: .electricalResistivity(try ElectricalResistivity.ohmSquareMillimeterPerMeter(0.0175))),
                ReportValueRow(key: "productDiffusivity", label: "Thermal Diffusivity", typedValue: .thermalDiffusivity(try ThermalDiffusivity(value: 0.14, unit: .squareMillimeterPerSecond)))
            ],
            statePoints: [statePoint],
            lineage: [],
            charts: [
                ReportChart(
                    chartId: "loads",
                    title: "Load Breakdown",
                    xAxisLabel: "Component",
                    yAxisLabel: "kW",
                    points: [
                        ReportChartSeriesPoint(label: "Q1", x: 1, y: 4.5),
                        ReportChartSeriesPoint(label: "Q3", x: 2, y: 8.0)
                    ]
                )
            ]
        )

        let bom = [
            M10BOMItem(
                lineNumber: 1,
                moduleId: .m02,
                category: .evaporator,
                name: "Unit Cooler, 12.5 kW",
                manufacturerOrStandard: "EN 12900 / GOST",
                modelOrSizingSpec: "Q0 = 12.50 kW",
                quantity: .count(1),
                hasCatalogPartNumber: false,
                sourceId: bomSourceId
            ),
            M10BOMItem(
                lineNumber: 2,
                moduleId: .m08,
                category: .refrigerantCharge,
                name: "Refrigerant R448A",
                manufacturerOrStandard: "GOST EN 378-1",
                modelOrSizingSpec: "System charge",
                quantity: .mass(try Mass.kg(12.5)),
                hasCatalogPartNumber: false,
                sourceId: bomSourceId
            )
        ]

        return ReportSourceBundle(
            projectId: "proj-1",
            projectName: projectName,
            generatedAtISO: "2026-12-07T08:00:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: ReportCatalogIdentity(catalogVersion: "2026.12.07.1", catalogSHA256: String(repeating: "a", count: 64), channel: "release"),
            requestedKind: requestedKind,
            language: language,
            sections: [section],
            missingModules: [.m09],
            billOfMaterials: bom,
            additionalSources: additionalSources
        )
    }

    func testDeterministicJSONCSVHTMLAndTextExports_RET01() throws {
        let bundle = try makeSampleBundle()
        let doc1 = try ReportDocumentBuilder.build(from: bundle)
        let doc2 = try ReportDocumentBuilder.build(from: bundle)

        XCTAssertEqual(doc1.reportKind, .final)
        XCTAssertNil(doc1.header.draftWatermark)
        XCTAssertEqual(doc1.integrity.documentSHA256, doc2.integrity.documentSHA256)

        let json1 = try CanonicalJSONReportExporter.export(doc1)
        let json2 = try CanonicalJSONReportExporter.export(doc2)
        XCTAssertEqual(json1, json2)

        let csvRU = CSVBOMExporter.export(items: doc1.billOfMaterials, dialect: .excelRU)
        XCTAssertEqual(Array(csvRU.prefix(3)), [0xEF, 0xBB, 0xBF]) // UTF-8 BOM
        let csvRUStr = String(decoding: csvRU.dropFirst(3), as: UTF8.self)
        XCTAssertTrue(csvRUStr.contains(";"))
        XCTAssertTrue(csvRUStr.contains("12,500 kg"))

        let csvRFC = String(decoding: CSVBOMExporter.export(items: doc1.billOfMaterials, dialect: .rfc4180), as: UTF8.self)
        XCTAssertTrue(csvRFC.contains("12.500 kg"))

        let txt = PlainTextReportExporter.export(doc1)
        XCTAssertTrue(txt.contains("bar(a)"))
        XCTAssertTrue(txt.contains("bar(g)"))
        XCTAssertTrue(txt.contains("M09 OMITTED"))

        let html = String(decoding: HTMLReportExporter.export(doc1), as: UTF8.self)
        XCTAssertTrue(html.contains("<svg"))
    }

    func testValidatorRejectsDroppedAssumptionsAndUnregisteredBOMSource_RET02() throws {
        let bundle = try makeSampleBundle()
        let doc = try ReportDocumentBuilder.build(from: bundle)

        let tamperedDoc = EngineeringReportDocument(
            reportKind: doc.reportKind,
            language: doc.language,
            header: doc.header,
            sections: doc.sections,
            assumptionsRegister: [],
            diagnosticsRegister: doc.diagnosticsRegister,
            sourcesRegister: doc.sourcesRegister,
            billOfMaterials: doc.billOfMaterials,
            integrity: doc.integrity
        )
        XCTAssertThrowsError(try ReportDocumentBuilder.validate(tamperedDoc, against: bundle)) { err in
            XCTAssertEqual(err as? ReportValidationError, .missingAssumptions(expectedCount: 1, actualCount: 0))
        }

        let badSourceBundle = try makeSampleBundle(bomSourceId: "unregistered-source")
        XCTAssertThrowsError(try ReportDocumentBuilder.build(from: badSourceBundle)) { err in
            XCTAssertEqual(err as? ReportValidationError, .missingSourceCitation(sourceId: "unregistered-source"))
        }
    }

    func testFinalReportDowngradesToDraftWhenStaleOrUserSupplied_RET03() throws {
        let staleBundle = try makeSampleBundle(requestedKind: .final, isStaleForFinal: true)
        let staleDoc = try ReportDocumentBuilder.build(from: staleBundle)
        XCTAssertEqual(staleDoc.reportKind, .draft)
        XCTAssertTrue(staleDoc.header.draftWatermark?.contains("ЧЕРНОВИК") == true)

        let userSuppliedBundle = try makeSampleBundle(requestedKind: .final, hasUserSuppliedData: true)
        let userDoc = try ReportDocumentBuilder.build(from: userSuppliedBundle)
        XCTAssertEqual(userDoc.reportKind, .draft)

        let catWarnBundle = try makeSampleBundle(requestedKind: .final, hasCatalogChangeWarning: true)
        let catWarnDoc = try ReportDocumentBuilder.build(from: catWarnBundle)
        XCTAssertEqual(catWarnDoc.reportKind, .draft)

        // Unverified additionalSources must downgrade to .draft even when section trace sources are empty!
        let unverifiedExtraBundle = try makeSampleBundle(
            requestedKind: .final,
            includeTraceSource: false,
            additionalSources: [
                ReportSourceEntry(
                    citation: SourceCitation(sourceId: "gost-sp109", documentCode: "SP 109.13330"),
                    verificationStatus: "pending_verification",
                    isUserSupplied: false
                )
            ]
        )
        let extraDoc = try ReportDocumentBuilder.build(from: unverifiedExtraBundle)
        XCTAssertEqual(extraDoc.reportKind, .draft)

        // Tampered documentSHA256 rejected by validate(_:against:)
        let validDoc = try ReportDocumentBuilder.build(from: try makeSampleBundle(requestedKind: .final))
        let tamperedHashDoc = EngineeringReportDocument(
            reportKind: validDoc.reportKind,
            language: validDoc.language,
            header: validDoc.header,
            sections: validDoc.sections,
            assumptionsRegister: validDoc.assumptionsRegister,
            diagnosticsRegister: validDoc.diagnosticsRegister,
            sourcesRegister: validDoc.sourcesRegister,
            billOfMaterials: validDoc.billOfMaterials,
            integrity: ReportIntegrity(
                documentSHA256: String(repeating: "0", count: 64),
                runResultDigests: validDoc.integrity.runResultDigests,
                resultDigestPolicy: validDoc.integrity.resultDigestPolicy
            )
        )
        XCTAssertThrowsError(try ReportDocumentBuilder.validate(tamperedHashDoc, against: try makeSampleBundle(requestedKind: .final))) { err in
            guard case .documentIntegrityMismatch = err as? ReportValidationError else {
                XCTFail("Expected documentIntegrityMismatch, got \(err)")
                return
            }
        }
    }

    func testHTMLEscapingAndEmptySectionsBoundary_RET04_RET05() throws {
        let xssBundle = try makeSampleBundle(projectName: #"<script>alert("xss")</script>"#)
        let doc = try ReportDocumentBuilder.build(from: xssBundle)
        let html = String(decoding: HTMLReportExporter.export(doc), as: UTF8.self)
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertTrue(html.contains("&lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt;"))

        let emptyBundle = ReportSourceBundle(
            projectId: nil,
            projectName: "Empty",
            generatedAtISO: "2026-12-07T08:00:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            requestedKind: .draft,
            sections: []
        )
        XCTAssertThrowsError(try ReportDocumentBuilder.build(from: emptyBundle)) { err in
            XCTAssertEqual(err as? ReportValidationError, .noSections)
        }
    }
}
