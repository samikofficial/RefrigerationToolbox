import CalculationCore
import CanonicalCoding
import CoreUnits
import EquipmentDatabase
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

// MARK: - Read-Only Golden DTOs

private struct HHKOperatingPointDTO: Codable {
    let refrigerant: String
    let ratingStandard: String
    let referenceTemperatureType: String
    let sstC: Double
    let sdtC: Double
    let suctionGasTempC: Double
    let liquidSubcoolingK: Double
    let supplyFrequencyHz: Int
    let supplyVoltageV: Int

    private enum CodingKeys: String, CodingKey {
        case refrigerant
        case ratingStandard = "rating_standard"
        case referenceTemperatureType = "reference_temperature_type"
        case sstC = "sst_c"
        case sdtC = "sdt_c"
        case suctionGasTempC = "suction_gas_temp_c"
        case liquidSubcoolingK = "liquid_subcooling_k"
        case supplyFrequencyHz = "supply_frequency_hz"
        case supplyVoltageV = "supply_voltage_v"
    }
}

private struct HHKExpectedDTO: Codable {
    let coolingCapacityKW: Double
    let powerInputKW: Double
    let copEER: Double
    let massFlowKgH: Double
    let dischargeGasTempWoCoolingC: Double

    private enum CodingKeys: String, CodingKey {
        case coolingCapacityKW = "cooling_capacity_kw"
        case powerInputKW = "power_input_kw"
        case copEER = "cop_eer"
        case massFlowKgH = "mass_flow_kg_h"
        case dischargeGasTempWoCoolingC = "discharge_gas_temp_wo_cooling_c"
    }
}

private struct HHKCaseDTO: Codable {
    let id: String
    let manufacturer: String
    let model: String
    let expected: HHKExpectedDTO
}

private struct HHKGoldenDatasetDTO: Codable {
    let status: String
    let operatingPoint: HHKOperatingPointDTO
    let cases: [HHKCaseDTO]

    private enum CodingKeys: String, CodingKey {
        case status
        case operatingPoint = "operating_point"
        case cases
    }
}

private struct M02GoldenDimsDTO: Codable {
    let length: Double
    let width: Double
    let height: Double
}

private struct M02GoldenInputsDTO: Codable {
    let dimensionsM: M02GoldenDimsDTO
    let tRoomC: Double
    let rhRoomRatio: Double
    let workHoursH: Double
    let tAmbientC: Double
    let rhAmbientRatio: Double
    let tFloorC: Double
    let insulatedFloor: Bool
    let panelThicknessMm: Double
    let massPerDayKg: Double
    let tProductInC: Double
    let totalMassKg: Double
    let lightW: Double
    let fansW: Double
    let peoplePerDay: Int

    private enum CodingKeys: String, CodingKey {
        case dimensionsM = "dimensions_m"
        case tRoomC = "t_room_c"
        case rhRoomRatio = "rh_room_ratio"
        case workHoursH = "work_hours_h"
        case tAmbientC = "t_ambient_c"
        case rhAmbientRatio = "rh_ambient_ratio"
        case tFloorC = "t_floor_c"
        case insulatedFloor = "insulated_floor"
        case panelThicknessMm = "panel_thickness_mm"
        case massPerDayKg = "mass_per_day_kg"
        case tProductInC = "t_product_in_c"
        case totalMassKg = "total_mass_kg"
        case lightW = "light_w"
        case fansW = "fans_w"
        case peoplePerDay = "people_per_day"
    }
}

private struct M02GoldenExpectedDTO: Codable {
    let qTotalKW: Double

    private enum CodingKeys: String, CodingKey {
        case qTotalKW = "Q_total_kw"
    }
}

private struct M02GoldenCaseDTO: Codable {
    let id: String
    let inputs: M02GoldenInputsDTO
    let expected: M02GoldenExpectedDTO
}

private struct M02GoldenDatasetDTO: Codable {
    let cases: [M02GoldenCaseDTO]
}

// MARK: - BITZER Official Golden & Real-Data Thermodynamic Cross-Verification

final class BitzerOfficialGoldenTests: XCTestCase {

    private var repoRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CalculationCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
    }

    private var verifiedDirURL: URL {
        repoRootURL.appendingPathComponent("data/verified", isDirectory: true)
    }

    private var goldenDirURL: URL {
        repoRootURL.appendingPathComponent("data/golden", isDirectory: true)
    }

    private func loadRealThermoBackend() throws -> TabulatedCoolPropBackend {
        try TabulatedCoolPropBackend(
            fileURL: verifiedDirURL.appendingPathComponent("thermo_saturation_tables_v1.json"),
            strictTransportProperties: false
        )
    }

    // MARK: - 1. Read-Only BITZER HHK EN 12900 & M02 Golden Cross-Check

    func testBitzerHHKEN12900GoldenAndM02Case001Consistency() throws {
        let thermo = try loadRealThermoBackend()

        // A) BITZER HHK v7.2.1.4 EN 12900 Golden Dataset (R134a, -10 / +45 °C, Tsg=20 °C, SC=0 K)
        let hhkData = try Data(contentsOf: goldenDirURL.appendingPathComponent("m03_bitzer_hhk_en12900.json"))
        let hhk = try JSONDecoder().decode(HHKGoldenDatasetDTO.self, from: hhkData)
        XCTAssertEqual(hhk.cases.count, 2)
        XCTAssertEqual(hhk.operatingPoint.refrigerant, "R134a")
        XCTAssertEqual(hhk.operatingPoint.ratingStandard, "EN12900")

        let shTotalK = hhk.operatingPoint.suctionGasTempC - hhk.operatingPoint.sstC // 20 - (-10) = 30 K
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R134a,
                evaporationSpec: .temperature(try .celsius(hhk.operatingPoint.sstC), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(hhk.operatingPoint.sdtC), reference: .dewPoint),
                usefulSuperheat: try .kelvinDelta(shTotalK),
                subcooling: try .kelvinDelta(hhk.operatingPoint.liquidSubcoolingK)
            ),
            thermo: thermo
        )
        XCTAssertTrue(m01Res.isValid)
        let copTheo = try XCTUnwrap(m01Res.output?.copTheoretical.rawValue)

        for c in hhk.cases {
            let computedCOP = c.expected.coolingCapacityKW / c.expected.powerInputKW
            XCTAssertEqual(computedCOP, c.expected.copEER, accuracy: 0.02, "\(c.model) COP = Qo/Pe")
            let isentropicSanityRatio = computedCOP / copTheo
            XCTAssertGreaterThan(isentropicSanityRatio, 0.35, "\(c.model) COP_real/COP_theo too low")
            XCTAssertLessThan(isentropicSanityRatio, 0.85, "\(c.model) COP_real/COP_theo exceeds thermodynamic bound")
        }

        // Spot-check 4CES-6Y-40S printed values
        let ces = try XCTUnwrap(hhk.cases.first { $0.model == "4CES-6Y-40S" })
        XCTAssertEqual(ces.expected.coolingCapacityKW, 9.73, accuracy: 1e-6)
        XCTAssertEqual(ces.expected.powerInputKW, 4.01, accuracy: 1e-6)
        XCTAssertEqual(ces.expected.massFlowKgH, 228.0, accuracy: 1e-6)

        // B) Read-only M02 Coolselector Golden Case 001 (meat cold room, +5 °C / +32 °C)
        let m02Data = try Data(contentsOf: goldenDirURL.appendingPathComponent("m02_cold_room_cases.json"))
        let m02Golden = try JSONDecoder().decode(M02GoldenDatasetDTO.self, from: m02Data)
        XCTAssertEqual(m02Golden.cases.count, 9)
        let c001 = try XCTUnwrap(m02Golden.cases.first { $0.id == "case_001" })

        let m02Res = M02ColdRoomLoadCalculator.calculate(
            input: M02ColdRoomInput(
                mode: .fast,
                length: try Length(value: c001.inputs.dimensionsM.length, unit: .meter),
                width: try Length(value: c001.inputs.dimensionsM.width, unit: .meter),
                height: try Length(value: c001.inputs.dimensionsM.height, unit: .meter),
                chamberAirTemp: try .celsius(c001.inputs.tRoomC),
                chamberRelativeHumidity: try Percentage(percent: c001.inputs.rhRoomRatio * 100.0),
                ambientTemp: try .celsius(c001.inputs.tAmbientC),
                ambientRelativeHumidity: try Percentage(percent: c001.inputs.rhAmbientRatio * 100.0),
                floorAmbientTemp: try .celsius(c001.inputs.tFloorC),
                insulatedFloor: c001.inputs.insulatedFloor,
                insulationThickness: try Length(value: c001.inputs.panelThicknessMm, unit: .millimeter),
                productDailyTurnover: try Mass(value: c001.inputs.massPerDayKg, unit: .kilogram),
                storedProductMass: try Mass(value: c001.inputs.totalMassKg, unit: .kilogram),
                productIncomingTemp: try .celsius(c001.inputs.tProductInC),
                productTargetTemp: try .celsius(c001.inputs.tRoomC),
                productSpec: ProductThermalSpec(
                    name: "Meat (chilled)",
                    specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
                    sourceId: "ashrae_handbook_2022"
                ),
                lightingPower: try .watt(c001.inputs.lightW),
                evaporatorFanPower: try .watt(c001.inputs.fansW),
                peopleCount: c001.inputs.peoplePerDay,
                compressorRuntimeHoursPerDay: try TimeDuration(value: c001.inputs.workHoursH, unit: .hour)
            )
        )
        XCTAssertTrue(m02Res.isValid)
        let reqKW = try XCTUnwrap(m02Res.output?.requiredEquipmentCapacity.value(in: .kilowatt))
        XCTAssertGreaterThan(reqKW, 1.5)
        XCTAssertLessThan(reqKW, c001.expected.qTotalKW * 1.5)
    }

    // MARK: - 2. Real BITZER KP-101-2-RUS R410A Grid vs CoolProp HEOS Thermodynamic Sanity

    func testBitzerKP101R410AGridVsCoolPropThermodynamicSanity() throws {
        let thermo = try loadRealThermoBackend()
        let catalog = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)
        let evaluator = try BitzerRatingGridEvaluator(points: catalog.r410aRatingGrid)

        // Printed BITZER R410A points (Tsg = 20 °C, SC = 0 K)
        let operatingPoints: [(toC: Double, tcC: Double)] = [
            (-10.0, 30.0),
            (-10.0, 40.0),
            (0.0, 40.0),
            (5.0, 40.0)
        ]

        for model in ["4FDC-5Y", "4PDC-15Y"] {
            for pt in operatingPoints {
                let gridRes = M03BitzerGridAdapter.select(
                    request: M03BitzerGridRequest(
                        refrigerant: .r410A,
                        evaporatingTemp: try .celsius(pt.toC),
                        condensingTemp: try .celsius(pt.tcC),
                        supplyFrequency: try .hz(50.0),
                        candidateModels: [model]
                    ),
                    evaluator: evaluator
                )
                XCTAssertTrue(gridRes.isValid, "\(model) at (\(pt.toC), \(pt.tcC)) should be valid")
                let candidate = try XCTUnwrap(gridRes.output?.accepted.first)

                let shK = max(0.0, 20.0 - pt.toC)
                let m01Res = M01CycleCalculator.calculate(
                    input: M01CycleInput(
                        mode: .fast,
                        refrigerant: .R410A,
                        evaporationSpec: .temperature(try .celsius(pt.toC), reference: .dewPoint),
                        condensationSpec: .temperature(try .celsius(pt.tcC), reference: .dewPoint),
                        usefulSuperheat: try .kelvinDelta(shK),
                        subcooling: try .kelvinDelta(0.0)
                    ),
                    thermo: thermo
                )
                XCTAssertTrue(m01Res.isValid)
                let copTheo = try XCTUnwrap(m01Res.output?.copTheoretical.rawValue)
                let ratio = candidate.cop.rawValue / copTheo
                XCTAssertGreaterThan(ratio, 0.35, "\(model) (\(pt.toC), \(pt.tcC)) COP_real/COP_theo = \(ratio)")
                XCTAssertLessThan(ratio, 0.85, "\(model) (\(pt.toC), \(pt.tcC)) COP_real/COP_theo = \(ratio)")
            }
        }
    }

    // MARK: - 3. Full Real BITZER R410A -> M01 + M03 + M13 + M10 -> ReportEngine Deterministic Exports

    func testRealBitzerR410AEndToEndReportEngineDeterminism() throws {
        let thermo = try loadRealThermoBackend()
        let catalog = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)
        let evaluator = try BitzerRatingGridEvaluator(points: catalog.r410aRatingGrid)
        let pue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: verifiedDirURL.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )

        // M03 real BITZER 4FDC-5Y at (-10 °C, +40 °C)
        let m03Res = M03BitzerGridAdapter.select(
            request: M03BitzerGridRequest(
                refrigerant: .r410A,
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(40.0),
                supplyFrequency: try .hz(50.0),
                candidateModels: ["4FDC-5Y"]
            ),
            evaluator: evaluator
        )
        let best = try XCTUnwrap(m03Res.output?.accepted.first)

        // M01 cycle sized directly from BITZER 4FDC-5Y cooling capacity
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R410A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(40.0), reference: .dewPoint),
                usefulSuperheat: try .kelvinDelta(30.0),
                subcooling: try .kelvinDelta(0.0),
                targetCoolingCapacity: best.totalCoolingCapacity
            ),
            thermo: thermo
        )
        XCTAssertTrue(m01Res.isValid)
        let m01Out = try XCTUnwrap(m01Res.output)

        // M13 real BITZER electrical & PUE-7 cable sizing (if model has MRA in catalog)
        let compRecord = try XCTUnwrap(catalog.ecolineV1Compressors.first { $0.model == "4FDC-5Y" || $0.maxOperatingCurrent != nil })
        let m13Res = M13BitzerElectricalAdapter().calculate(
            request: M13BitzerElectricalRequest(
                mode: .fast,
                compressor: compRecord,
                motorNominalVoltage: try .volts(400.0),
                gridVoltage: try .volts(400.0),
                supplyFrequency: try .hz(50.0),
                startingMethod: .directOnLine,
                cableLineLength: try .meter(20.0),
                pue7Dataset: pue7
            )
        )
        XCTAssertNotNil(m13Res.trace)

        // M10 project composition
        let m10Res = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "bitzer-r410a-golden",
                projectName: "BITZER 4FDC-5Y R410A Golden",
                language: .ru,
                m01Cycle: M10StageEnvelope(result: m01Res)
            )
        )
        XCTAssertTrue(m10Res.isValid)
        let m10Out = try XCTUnwrap(m10Res.output)

        // ReportEngine deterministic JSON / CSV (.excelRU) / HTML export
        let manifestData = try Data(contentsOf: verifiedDirURL.appendingPathComponent("catalog_manifest_v1.json"))
        let manifest = try XCTUnwrap(try JSONSerialization.jsonObject(with: manifestData) as? [String: Any])
        let fileObj = try XCTUnwrap(manifest["file"] as? [String: Any])
        let catSHA = try XCTUnwrap(fileObj["sha256"] as? String)
        let catVer = try XCTUnwrap(manifest["catalogVersion"] as? String)

        let bomSources = Set(m10Out.billOfMaterials.compactMap(\.sourceId)).sorted().map { sid in
            ReportSourceEntry(citation: SourceCitation(sourceId: sid, documentCode: sid, version: catVer))
        }
        let reportTrace = CalculationTrace(
            traceId: m10Res.trace.traceId,
            moduleId: .m10,
            mode: .fast,
            timestamp: Date(timeIntervalSince1970: 1_766_425_000),
            thermoBackend: thermo.backendIdentifier,
            inputs: m10Res.trace.inputs,
            assumptions: m10Res.trace.assumptions,
            steps: m10Res.trace.steps,
            warnings: m10Res.trace.warnings,
            blockers: m10Res.trace.blockers,
            sources: m10Res.trace.sources + [SourceCitation(sourceId: best.ratingProvenance.sourceId, documentCode: "BITZER KP-101-2-RUS", version: "KP-101-2-RUS")]
        )
        let statePoint = try ReportStatePoint(
            pointId: "1",
            description: "R410A suction state",
            state: m01Out.compressorSuctionState,
            atmosphericReference: .standardSeaLevel
        )
        let section = ReportSourceSection(
            sectionId: "M10",
            moduleId: .m10,
            title: "BITZER 4FDC-5Y R410A Golden",
            runId: "golden-001",
            runResultDigest: try CanonicalJSON.digest(m10Res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths),
            status: m10Res.status,
            isStaleForDraft: false,
            isStaleForFinal: false,
            hasCatalogChangeWarning: false,
            hasUserSuppliedData: false,
            trace: reportTrace,
            typedResults: [
                ReportValueRow(key: "qo", label: "Cooling Capacity", typedValue: .thermalPower(best.totalCoolingCapacity)),
                ReportValueRow(key: "pe", label: "Power Input", typedValue: .electricalPower(best.totalPowerInput))
            ],
            statePoints: [statePoint],
            lineage: [],
            charts: []
        )
        let bundle = ReportSourceBundle(
            projectId: "bitzer-r410a-golden",
            projectName: "BITZER 4FDC-5Y R410A Golden",
            generatedAtISO: "2026-12-22T15:00:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: ReportCatalogIdentity(catalogVersion: catVer, catalogSHA256: catSHA, channel: "dev"),
            requestedKind: .draft,
            language: .ru,
            sections: [section],
            missingModules: [.m02, .m04, .m05, .m06, .m07, .m08, .m09],
            billOfMaterials: m10Out.billOfMaterials,
            additionalSources: bomSources
        )

        let doc1 = try ReportDocumentBuilder.build(from: bundle)
        let doc2 = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc1.integrity.documentSHA256, doc2.integrity.documentSHA256)
        XCTAssertEqual(try CanonicalJSONReportExporter.export(doc1), try CanonicalJSONReportExporter.export(doc2))

        let csvRU = CSVBOMExporter.export(items: doc1.billOfMaterials, dialect: .excelRU)
        XCTAssertEqual(Array(csvRU.prefix(3)), [0xEF, 0xBB, 0xBF])
        let html = String(decoding: HTMLReportExporter.export(doc1), as: UTF8.self)
        XCTAssertTrue(html.contains("R410A"))
    }
}
