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
}
