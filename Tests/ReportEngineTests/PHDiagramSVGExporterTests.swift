import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

final class PHDiagramSVGExporterTests: XCTestCase {

    private var saturationTableURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ReportEngineTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    func testRendersDeterministicSVGForRealR448AAndR134aCycles() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)

        for ref in [Refrigerant.R448A, Refrigerant.R134a] {
            let dome = try PHCurveGenerator.generateDome(refrigerant: ref, thermo: thermo, sampleCount: 32)
            let m01Res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: ref,
                    evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(42.0), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(7.0),
                    subcooling: try .kelvinDelta(3.0)
                ),
                thermo: thermo
            )
            let cycle = try XCTUnwrap(m01Res.output)

            let svg1 = try PHDiagramSVGExporter.render(dome: dome, cycle: cycle, atmosphericReference: .standardSeaLevel)
            let svg2 = try PHDiagramSVGExporter.render(dome: dome, cycle: cycle, atmosphericReference: .standardSeaLevel)

            XCTAssertEqual(svg1, svg2, "\(ref.rawValue) SVG must be deterministic byte-for-byte")
            XCTAssertTrue(svg1.hasPrefix("<svg "))
            XCTAssertTrue(svg1.hasSuffix("</svg>"))
            XCTAssertTrue(svg1.contains("bar(a)"))
            XCTAssertTrue(svg1.contains("bar(g)"))
            XCTAssertTrue(svg1.contains(ref.rawValue))
            XCTAssertFalse(svg1.lowercased().contains("nan"))
            XCTAssertFalse(svg1.lowercased().contains("inf"))
        }
    }

    func testEscapesXMLInTitleAndRejectsRefrigerantMismatch() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        let dome448 = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: thermo, sampleCount: 16)
        let cycle448 = try XCTUnwrap(
            M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: .R448A,
                    evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(40.0), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(5.0),
                    subcooling: try .kelvinDelta(2.0)
                ),
                thermo: thermo
            ).output
        )

        let escapedSVG = try PHDiagramSVGExporter.render(
            dome: dome448,
            cycle: cycle448,
            title: "<script>alert('xss')</script>"
        )
        XCTAssertFalse(escapedSVG.contains("<script>"))
        XCTAssertTrue(escapedSVG.contains("&lt;script&gt;"))

        let dome134 = try PHCurveGenerator.generateDome(refrigerant: .R134a, thermo: thermo, sampleCount: 16)
        XCTAssertThrowsError(try PHDiagramSVGExporter.render(dome: dome134, cycle: cycle448)) { error in
            guard case PHDiagramSVGError.refrigerantMismatch = error else {
                return XCTFail("Expected refrigerantMismatch, got \(error)")
            }
        }
    }

    func testEndToEndEmbedsPHSVGInHTMLReportAndRejectsScriptInjection() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        let dome = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: thermo, sampleCount: 24)
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(42.0), reference: .dewPoint),
                usefulSuperheat: try .kelvinDelta(7.0),
                subcooling: try .kelvinDelta(3.0)
            ),
            thermo: thermo
        )
        let cycle = try XCTUnwrap(m01Res.output)
        let phSVG = try PHDiagramSVGExporter.render(dome: dome, cycle: cycle)
        let section = try ReportSectionAdapter.adaptM01(
            m01Res,
            title: "R448A Cycle",
            runId: "m01-svg-run",
            atmosphericReference: .standardSeaLevel
        )

        let bundle = ReportSourceBundle(
            projectId: "svg-proj",
            projectName: "R448A Report with SVG",
            generatedAtISO: "2026-12-22T18:30:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            requestedKind: .draft,
            language: .ru,
            sections: [section],
            embeddedPHDiagramSVG: phSVG
        )
        let doc1 = try ReportDocumentBuilder.build(from: bundle)
        let doc2 = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc1.integrity.documentSHA256, doc2.integrity.documentSHA256)
        XCTAssertEqual(doc1.embeddedPHDiagramSVG, phSVG)

        let html = String(decoding: HTMLReportExporter.export(doc1), as: UTF8.self)
        XCTAssertTrue(html.contains("class=\"ph-diagram\""))
        XCTAssertTrue(html.contains("<svg "))
        XCTAssertTrue(html.contains("bar(g)"))

        // Injecting <script> into embeddedPHDiagramSVG MUST fail closed
        let unsafeBundle = ReportSourceBundle(
            projectId: "svg-proj",
            projectName: "Unsafe",
            generatedAtISO: "2026-12-22T18:30:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            requestedKind: .draft,
            language: .ru,
            sections: [section],
            embeddedPHDiagramSVG: "<svg><script>alert(1)</script></svg>"
        )
        XCTAssertThrowsError(try ReportDocumentBuilder.build(from: unsafeBundle)) { error in
            guard case ReportValidationError.unsafeEmbeddedSVG = error else {
                return XCTFail("Expected unsafeEmbeddedSVG, got \(error)")
            }
        }
    }
}
