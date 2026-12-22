import CalculationCore
import CanonicalCoding
import CoreUnits
import EquipmentDatabase
import Foundation
import ProjectStore
import ReportEngine
import ThermoEngine
import XCTest

final class PerformanceAndDeterminismTests: XCTestCase {

    private static let budgetSeconds: TimeInterval = 2.0

    private func verifiedDir() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        try TabulatedCoolPropBackend(
            fileURL: verifiedDir().appendingPathComponent("thermo_saturation_tables_v1.json")
        )
    }

    private func runM01(
        refrigerant: Refrigerant,
        thermo: ThermoProvider
    ) throws -> CalculationResult<M01CycleOutput> {
        M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .detailed,
                refrigerant: refrigerant,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                suctionLineSuperheat: try TemperatureDelta.kelvinDelta(0.0),
                subcooling: try TemperatureDelta.kelvinDelta(2.0),
                targetCoolingCapacity: try ThermalPower.kW(20.0),
                isentropicEfficiency: try Percentage(percent: 70.0),
                electromechanicalEfficiency: try Percentage(percent: 88.0),
                suctionPressureDrop: .zero,
                dischargePressureDrop: .zero
            ),
            thermo: thermo
        )
    }

    private func makeScenarioSnapshot(
        id: String,
        name: String,
        refrigerant: Refrigerant,
        thermo: ThermoProvider,
        capexRUB: Double
    ) throws -> PlantScenarioSnapshot {
        let res = try runM01(refrigerant: refrigerant, thermo: thermo)
        let out = try XCTUnwrap(res.output)
        let pEl = try XCTUnwrap(out.electricalPowerInput)
        let copEff = try XCTUnwrap(out.copEffective)
        let annualKWh = pEl.value(in: .kilowatt) * 5000.0
        return PlantScenarioSnapshot(
            id: id,
            name: name,
            refrigerant: refrigerant,
            coolingCapacity: try ThermalPower.kW(20.0),
            electricalPower: pEl,
            cop: copEff,
            annualEnergy: try ElectricalEnergy(value: annualKWh, unit: .kilowattHour),
            annualOperatingCost: try CurrencyAmount(amount: annualKWh * 7.0, currency: .rub),
            capex: try CurrencyAmount(amount: capexRUB, currency: .rub),
            sources: res.trace.sources
        )
    }

    private func makeReportBundle(m01Res: CalculationResult<M01CycleOutput>) throws -> ReportSourceBundle {
        let sec = try ReportSectionAdapter.adaptM01(m01Res, sectionId: "sec-m01")
        return ReportSourceBundle(
            projectId: "det-proj-01",
            projectName: "Determinism Benchmark Plant",
            generatedAtISO: "2026-12-22T12:00:00Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            requestedKind: .draft,
            language: .ru,
            sections: [sec]
        )
    }

    private func makeArchivePayload() -> ProjectArchivePayload {
        let project = ProjectRecord(
            projectId: "det-proj-01",
            name: "Determinism Archive",
            siteName: "Moscow Test Plant",
            customerName: nil,
            notes: nil,
            normativeProfile: "RU",
            createdAt: "2026-12-22T12:00:00Z",
            updatedAt: "2026-12-22T12:00:00Z",
            isArchived: false,
            revision: 1
        )
        let slot = SlotRecord(
            slotId: "slot-m01",
            projectId: project.projectId,
            moduleId: .m01,
            instanceLabel: "Cycle M01",
            createdAt: "2026-12-22T12:00:00Z"
        )
        return ProjectArchivePayload(
            project: project,
            slots: [slot],
            runs: [],
            links: [],
            catalogSnapshots: [],
            exportedAtISO: "2026-12-22T12:00:00Z",
            appVersion: "1.0.0"
        )
    }

    func testStrictByteForByteDeterminismAcrossReportSVGAndArchive() throws {
        let thermo = try loadRealCoolProp()
        let m01Res = try runM01(refrigerant: .R448A, thermo: thermo)
        let m01Out = try XCTUnwrap(m01Res.output)

        // 1. Report documentSHA256 + HTML + CSV
        let bundle = try makeReportBundle(m01Res: m01Res)
        let doc1 = try ReportDocumentBuilder.build(from: bundle)
        let doc2 = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc1.integrity.documentSHA256, doc2.integrity.documentSHA256)
        XCTAssertEqual(doc1.integrity.documentSHA256.count, 64)

        let html1 = HTMLReportExporter.export(doc1)
        let html2 = HTMLReportExporter.export(doc2)
        XCTAssertEqual(html1, html2)

        let bomItems: [M10BOMItem] = [
            M10BOMItem(
                lineNumber: 1,
                moduleId: .m03,
                category: .compressor,
                name: "BITZER 4TES-12Y",
                manufacturerOrStandard: "BITZER",
                modelOrSizingSpec: "4TES-12Y (R448A)",
                quantity: .count(1),
                hasCatalogPartNumber: true,
                sourceId: "bitzer-ecoline-v1"
            )
        ]
        XCTAssertEqual(
            CSVBOMExporter.export(items: bomItems, dialect: .excelRU),
            CSVBOMExporter.export(items: bomItems, dialect: .excelRU)
        )
        XCTAssertEqual(
            CSVBOMExporter.export(items: bomItems, dialect: .rfc4180),
            CSVBOMExporter.export(items: bomItems, dialect: .rfc4180)
        )

        // 2. Scenario Comparison HTML + CSV
        let base = try makeScenarioSnapshot(id: "r404a", name: "R404A Base", refrigerant: .R404A, thermo: thermo, capexRUB: 1_000_000)
        let alt448 = try makeScenarioSnapshot(id: "r448a", name: "R448A Alt", refrigerant: .R448A, thermo: thermo, capexRUB: 1_150_000)
        let alt290 = try makeScenarioSnapshot(id: "r290", name: "R290 Alt", refrigerant: .R290, thermo: thermo, capexRUB: 1_350_000)
        let comp = PlantScenarioComparator().compare(baseline: base, alternatives: [alt448, alt290])
        XCTAssertTrue(comp.isValid)
        XCTAssertEqual(
            ScenarioComparisonHTMLExporter.export(comp, language: .ru),
            ScenarioComparisonHTMLExporter.export(comp, language: .ru)
        )
        XCTAssertEqual(
            ScenarioComparisonCSVExporter.export(comp, dialect: .excelRU),
            ScenarioComparisonCSVExporter.export(comp, dialect: .excelRU)
        )

        // 3. lg p-h SVG
        let dome = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: thermo, sampleCount: 40)
        let svg1 = try PHDiagramSVGExporter.render(dome: dome, cycle: m01Out, title: "R448A")
        let svg2 = try PHDiagramSVGExporter.render(dome: dome, cycle: m01Out, title: "R448A")
        XCTAssertEqual(svg1, svg2)
        XCTAssertTrue(svg1.contains("<svg"))

        // 4. .rtproj archive bytes and archiveSHA256
        let payload = makeArchivePayload()
        let arch1 = try ProjectArchiveCodec.encode(payload: payload)
        let arch2 = try ProjectArchiveCodec.encode(payload: payload)
        XCTAssertEqual(arch1, arch2)

        let decoded1 = try JSONDecoder().decode(ProjectArchiveDocument.self, from: arch1)
        let decoded2 = try JSONDecoder().decode(ProjectArchiveDocument.self, from: arch2)
        XCTAssertEqual(decoded1.archiveSHA256, decoded2.archiveSHA256)
        XCTAssertEqual(decoded1.archiveSHA256.count, 64)
    }

    func testMobileResponsivenessBudgetsWithRealCoolPropData() throws {
        let dir = verifiedDir()
        let thermo = try loadRealCoolProp()

        // 1. M01 across all 9 supported refrigerants
        let t1 = Date().timeIntervalSinceReferenceDate
        for ref in Refrigerant.allCases {
            let res = try runM01(refrigerant: ref, thermo: thermo)
            XCTAssertTrue(res.isValid, "M01 failed for \(ref.rawValue): \(res.warnings)")
        }
        let m01Elapsed = Date().timeIntervalSinceReferenceDate - t1
        XCTAssertLessThan(m01Elapsed, Self.budgetSeconds, "M01 x9 took \(m01Elapsed)s")

        // 2. PlantWorkflowOrchestrator R448A cold store end-to-end
        let t2 = Date().timeIntervalSinceReferenceDate
        let wfRequest = PlantWorkflowRequest(
            mode: .fast,
            projectId: "perf-wf-r448a",
            projectName: "Perf Cold Store",
            refrigerant: .R448A,
            evaporatingTemp: try .celsius(-10.0),
            condensingTemp: try .celsius(45.0),
            tempReference: .dewPoint,
            usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
            subcooling: try TemperatureDelta.kelvinDelta(2.0),
            fallbackCoolingCapacity: try ThermalPower.kW(12.0),
            condenserFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(32.0),
                outletTemp: try .celsius(38.0)
            ),
            vesselsSpec: PlantVesselsSpec(maxDesignTemp: try .celsius(55.0)),
            chargeComponentVolumes: PlantComponentVolumes(
                evaporatorVolume: try Volume(value: 8.0, unit: .liter),
                condenserVolume: try Volume(value: 10.0, unit: .liter),
                receiverVolume: try Volume(value: 20.0, unit: .liter),
                liquidLineVolume: try Volume(value: 2.0, unit: .liter),
                suctionLineVolume: try Volume(value: 4.0, unit: .liter)
            )
        )
        let wfRes = PlantWorkflowOrchestrator().execute(request: wfRequest, thermo: thermo)
        XCTAssertTrue(wfRes.isValid)
        let wfElapsed = Date().timeIntervalSinceReferenceDate - t2
        XCTAssertLessThan(wfElapsed, Self.budgetSeconds, "PlantWorkflowOrchestrator took \(wfElapsed)s")

        // 3. PHCurveGenerator + PHDiagramSVGExporter
        let t3 = Date().timeIntervalSinceReferenceDate
        let dome = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: thermo, sampleCount: 40)
        let m01Out = try XCTUnwrap(wfRes.m01Cycle?.output)
        let svg = try PHDiagramSVGExporter.render(dome: dome, cycle: m01Out, title: "R448A")
        XCTAssertFalse(svg.isEmpty)
        let phElapsed = Date().timeIntervalSinceReferenceDate - t3
        XCTAssertLessThan(phElapsed, Self.budgetSeconds, "PHCurveGenerator + SVG took \(phElapsed)s")

        // 4. PlantScenarioComparator + ScenarioComparisonHTMLExporter
        let t4 = Date().timeIntervalSinceReferenceDate
        let base = try makeScenarioSnapshot(id: "r404a", name: "R404A Base", refrigerant: .R404A, thermo: thermo, capexRUB: 1_000_000)
        let alt448 = try makeScenarioSnapshot(id: "r448a", name: "R448A Alt", refrigerant: .R448A, thermo: thermo, capexRUB: 1_150_000)
        let alt290 = try makeScenarioSnapshot(id: "r290", name: "R290 Alt", refrigerant: .R290, thermo: thermo, capexRUB: 1_350_000)
        let comp = PlantScenarioComparator().compare(baseline: base, alternatives: [alt448, alt290])
        let compHTML = ScenarioComparisonHTMLExporter.export(comp, language: .ru)
        XCTAssertTrue(comp.isValid)
        XCTAssertFalse(compHTML.isEmpty)
        let compElapsed = Date().timeIntervalSinceReferenceDate - t4
        XCTAssertLessThan(compElapsed, Self.budgetSeconds, "ScenarioComparator + HTML took \(compElapsed)s")

        // 5. EquipmentSearchIndex search
        let loader = VerifiedCatalogJSONLoader()
        let bundle = try loader.loadBundle(fromVerifiedDirectory: dir)
        let fluidData = try Data(contentsOf: dir.appendingPathComponent("secondary_fluids_coolprop_v1.json"))
        let fluidTables = try SecondaryFluidCatalogLoader(jsonData: fluidData).tables
        let stations = try NormativeReferenceLoaders.loadRFClimateStations(
            from: dir.appendingPathComponent("rf_sp131_climate_stations_v1.json")
        )
        let foods = try NormativeReferenceLoaders.loadFoodThermalProperties(
            from: dir.appendingPathComponent("food_thermal_properties_v1.json")
        )
        let cables = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: dir.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        let index = EquipmentSearchIndex(
            compressors: bundle.ecolineV1Compressors + bundle.screwV1Compressors,
            secondaryFluids: fluidTables,
            climateStations: stations,
            foodProducts: foods,
            pue7Cables: cables
        )
        let t5 = Date().timeIntervalSinceReferenceDate
        let hits = index.search(query: "2KES")
        XCTAssertFalse(hits.isEmpty)
        let searchElapsed = Date().timeIntervalSinceReferenceDate - t5
        XCTAssertLessThan(searchElapsed, Self.budgetSeconds, "EquipmentSearchIndex.search took \(searchElapsed)s")
    }
}
