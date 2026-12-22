import CalculationCore
import CanonicalCoding
import CoreUnits
import EquipmentDatabase
import Foundation
import ProjectStore
import ReportEngine
import ThermoEngine
import XCTest

private final class FixedClock: ProjectClock, @unchecked Sendable {
    private var step: TimeInterval = 0
    private let lock = NSLock()

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        step += 1
        return Date(timeIntervalSince1970: 1_766_386_800 + step)
    }
}

private final class FixedIDGenerator: IdentifierGenerator, @unchecked Sendable {
    private var counter = 0
    private let lock = NSLock()

    func nextIdentifier() -> String {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        return String(format: "e2e-%04d", counter)
    }
}

/// Real-data end-to-end integration tests with zero mock thermodynamic or catalog numbers.
final class EndToEndPlantIntegrationTests: XCTestCase {

    private var repoRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CalculationCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
    }

    private var verifiedDirURL: URL {
        repoRootURL.appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadRealThermoBackend() throws -> TabulatedCoolPropBackend {
        let url = verifiedDirURL.appendingPathComponent("thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url, strictTransportProperties: false)
    }

    private func loadCatalogSHA256() throws -> (version: String, sha256: String, channel: String) {
        let manifestURL = verifiedDirURL.appendingPathComponent("catalog_manifest_v1.json")
        let data = try Data(contentsOf: manifestURL)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let version = try XCTUnwrap(json["catalogVersion"] as? String)
        let channel = try XCTUnwrap(json["channel"] as? String)
        let fileObj = try XCTUnwrap(json["file"] as? [String: Any])
        let sha = try XCTUnwrap(fileObj["sha256"] as? String)
        return (version, sha, channel)
    }

    // MARK: - Chain A: Commercial R448A MT Cold Store End-to-End Pipeline

    func testCommercialR448AColdStoreEndToEndRealData() async throws {
        // 1. Load real CoolProp 8.1.0 tabulated backend & real verified BITZER v1 catalog
        let thermo = try loadRealThermoBackend()
        let catalogBundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)
        XCTAssertEqual(catalogBundle.ecolineV1Compressors.count, 136)
        XCTAssertEqual(catalogBundle.screwV1Compressors.count, 90)
        XCTAssertEqual(catalogBundle.r410aRatingGrid.count, 256)
        let manifestMeta = try loadCatalogSHA256()
        XCTAssertEqual(manifestMeta.sha256.count, 64)

        // 2. M11: Real R448A P/T + field SH (vs dew) / SC (vs bubble)
        let suctionSat = try thermo.saturationPressures(
            refrigerant: .R448A,
            at: try .celsius(-10.0),
            reference: .dewPoint
        )
        let liquidSat = try thermo.saturationPressures(
            refrigerant: .R448A,
            at: try .celsius(42.0),
            reference: .bubblePoint
        )
        XCTAssertGreaterThan(suctionSat.glide.value(in: .kelvinDelta), 3.0)
        XCTAssertGreaterThan(liquidSat.glide.value(in: .kelvinDelta), 3.0)

        let m11Res = M11RefrigerantPTCalculator().calculate(
            input: M11Input(
                mode: .fast,
                refrigerant: .R448A,
                operation: .fieldSuperheatAndSubcooling(
                    suctionPressure: .absolute(suctionSat.pressure),
                    suctionGasTemp: try .celsius(-3.0),
                    liquidPressure: .absolute(liquidSat.pressure),
                    liquidTemp: try .celsius(39.0)
                )
            ),
            thermo: thermo
        )
        XCTAssertTrue(m11Res.isValid)
        let m11Diag = try XCTUnwrap(m11Res.output?.fieldDiagnostics)
        XCTAssertEqual(m11Diag.superheatVsDew.value(in: .kelvinDelta), 7.0, accuracy: 0.1)
        XCTAssertEqual(m11Diag.subcoolingVsBubble.value(in: .kelvinDelta), 3.0, accuracy: 0.1)

        // 3. M02: Commercial MT cold room heat load
        let meatSpec = ProductThermalSpec(
            name: "Chilled Meat",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae_handbook_2022"
        )
        let m02Res = M02ColdRoomLoadCalculator.calculate(
            input: M02ColdRoomInput(
                mode: .fast,
                length: try Length(value: 6.0, unit: .meter),
                width: try Length(value: 5.0, unit: .meter),
                height: try Length(value: 3.6, unit: .meter),
                chamberAirTemp: try .celsius(5.0),
                chamberRelativeHumidity: try Percentage(percent: 80),
                ambientTemp: try .celsius(32.0),
                ambientRelativeHumidity: try Percentage(percent: 55),
                floorAmbientTemp: try .celsius(10.0),
                insulatedFloor: true,
                insulationThickness: try Length(value: 100, unit: .millimeter),
                productDailyTurnover: try Mass(value: 4000, unit: .kilogram),
                storedProductMass: try Mass(value: 20_000, unit: .kilogram),
                productIncomingTemp: try .celsius(10.0),
                productTargetTemp: try .celsius(5.0),
                productSpec: meatSpec,
                lightingPower: try .watt(240),
                evaporatorFanPower: try .watt(210),
                peopleCount: 2,
                compressorRuntimeHoursPerDay: try TimeDuration(value: 17.3, unit: .hour)
            )
        )
        XCTAssertTrue(m02Res.isValid)
        let reqCap = try XCTUnwrap(m02Res.output?.requiredEquipmentCapacity)

        // 4. M01: R448A cycle sized from M02 load using real TabulatedCoolPropBackend
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(42.0), reference: .dewPoint),
                usefulSuperheat: try .kelvinDelta(7.0),
                subcooling: try .kelvinDelta(3.0),
                targetCoolingCapacity: reqCap,
                isentropicEfficiency: try Percentage(percent: 70),
                electromechanicalEfficiency: try Percentage(percent: 90)
            ),
            thermo: thermo
        )
        XCTAssertTrue(m01Res.isValid)
        let m01Out = try XCTUnwrap(m01Res.output)
        let mDot = try XCTUnwrap(m01Out.massFlow)
        XCTAssertGreaterThan(m01Out.evapSaturation.glide.value(in: .kelvinDelta), 3.0)
        XCTAssertGreaterThan(m01Out.copTheoretical.rawValue, 1.5)

        // 5. M04: Condenser duty from M01 enthalpy balance
        let m04Res = M04HeatExchangerCalculator.calculate(
            input: M04HeatExchangerInput(
                mode: .fast,
                role: .condenser,
                refrigerant: .R448A,
                saturationTemp: try .celsius(42.0),
                heatDuty: .enthalpyBalance(
                    massFlow: mDot,
                    inletEnthalpy: m01Out.actualDischargeState.enthalpy,
                    outletEnthalpy: m01Out.condenserOutletState.enthalpy
                ),
                secondaryFluid: M04SecondaryFluidSpec(
                    inletTemp: try .celsius(25.0),
                    outletTemp: try .celsius(34.0)
                ),
                cleanOverallU: try .wPerM2K(600)
            ),
            thermo: thermo
        )
        XCTAssertTrue(m04Res.isValid)
        XCTAssertGreaterThan(try XCTUnwrap(m04Res.output?.requiredArea).value(in: .squareMeter), 0.0)

        // 6. M05: Suction line piping & TXV sizing
        let pCond = m01Out.condSaturation.pressure
        let pEvap = m01Out.evapSaturation.pressure
        let m05Res = M05ExpansionAndPipingCalculator.calculate(
            input: M05ExpansionAndPipingInput(
                mode: .fast,
                refrigerant: .R448A,
                massFlow: mDot,
                suctionState: m01Out.compressorSuctionState,
                dischargeState: m01Out.actualDischargeState,
                liquidState: m01Out.condenserOutletState,
                lines: [
                    M05LineSpec(
                        id: "suction-main",
                        role: .suction,
                        material: .copper,
                        innerDiameter: try Length(value: 16, unit: .millimeter),
                        straightLength: try Length(value: 8, unit: .meter),
                        verticalLift: try Length(value: 2, unit: .meter),
                        minLoadRatio: try Percentage(percent: 50)
                    )
                ],
                valve: M05ValveInput(
                    valveType: .txv,
                    condensingPressure: pCond,
                    evaporatingPressure: pEvap,
                    liquidTempBeforeValve: m01Out.condenserOutletState.temperature,
                    liquidLinePressureDrop: try .bar(0.20),
                    liquidVerticalLift: try Length(value: 2, unit: .meter)
                )
            ),
            thermo: thermo
        )
        XCTAssertTrue(m05Res.isValid)

        // 7. M08: Refrigerant charge + R404A -> R448A retrofit comparison
        let m08Res = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(
                mode: .fast,
                chargeSpec: M08ChargeSpec(
                    refrigerant: .R448A,
                    evaporatingTemp: try .celsius(-10.0),
                    condensingTemp: try .celsius(42.0),
                    usefulSuperheat: try .kelvinDelta(7.0),
                    subcooling: try .kelvinDelta(3.0),
                    evaporatorVolume: try Volume(value: 5.0, unit: .liter),
                    condenserVolume: try Volume(value: 6.0, unit: .liter),
                    receiverVolume: try Volume(value: 8.0, unit: .liter),
                    liquidLineVolume: try Volume(value: 0.8, unit: .liter),
                    suctionLineVolume: try Volume(value: 1.5, unit: .liter)
                ),
                retrofitSpec: M08RetrofitSpec(
                    baselineRefrigerant: .R404A,
                    candidateRefrigerant: .R448A,
                    evaporatingTemp: try .celsius(-10.0),
                    condensingTemp: try .celsius(42.0),
                    usefulSuperheat: try .kelvinDelta(7.0),
                    subcooling: try .kelvinDelta(3.0),
                    baselineOil: .poe,
                    candidateOil: .poe,
                    pipingMaterial: .copper
                )
            ),
            thermo: thermo
        )
        XCTAssertTrue(m08Res.isValid)
        let totalCharge = try XCTUnwrap(m08Res.output?.charge?.totalCharge)
        XCTAssertGreaterThan(totalCharge.value(in: .kilogram), 0.0)

        // 8. M06: Receiver sizing using real M08 charge (PS >= bubblePoint at 50 °C)
        let maxDesignTemp = try Temperature.celsius(50.0)
        let bubbleAt50 = try thermo.saturationPressures(refrigerant: .R448A, at: maxDesignTemp, reference: .bubblePoint).pressure
        let m06Res = M06VesselsAndOilCalculator.calculate(
            input: M06VesselsInput(
                mode: .fast,
                refrigerant: .R448A,
                systemRefrigerantCharge: totalCharge,
                maxDesignTemp: maxDesignTemp,
                suctionVolumeFlow: m01Out.suctionVolumeFlow
            ),
            thermo: thermo
        )
        XCTAssertTrue(m06Res.isValid)
        let m06Out = try XCTUnwrap(m06Res.output)
        XCTAssertGreaterThanOrEqual(m06Out.designGaugePressure.absolute.value(in: .pascal), bubbleAt50.value(in: .pascal) - 1.0)

        // 9. M10: End-to-end project composition
        let m10Res = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "e2e-proj-001",
                projectName: "Commercial R448A Cold Store",
                language: .ru,
                m02ColdRoom: M10StageEnvelope(result: m02Res),
                m01Cycle: M10StageEnvelope(result: m01Res),
                m04Condenser: M10StageEnvelope(result: m04Res),
                m05PipingAndValve: M10StageEnvelope(result: m05Res),
                m06Vessels: M10StageEnvelope(result: m06Res),
                m08ChargeAndRetrofit: M10StageEnvelope(result: m08Res)
            )
        )
        XCTAssertTrue(m10Res.isValid)
        let m10Out = try XCTUnwrap(m10Res.output)
        XCTAssertEqual(m10Out.systemBalance.refrigerant, .R448A)
        XCTAssertFalse(m10Out.billOfMaterials.isEmpty)

        // 10. Persist to InMemoryProjectStore with deterministic SHA-256 digest
        let store = InMemoryProjectStore(clock: FixedClock(), idGenerator: FixedIDGenerator())
        let project = try await store.createProject(ProjectDraft(name: "Commercial R448A Cold Store", siteName: "RF Site"))
        let m10Digest1 = try CanonicalJSON.digest(m10Res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        let m10Digest2 = try CanonicalJSON.digest(m10Res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        XCTAssertEqual(m10Digest1, m10Digest2)

        let slotM10 = try await store.addSlot(projectId: project.projectId, moduleId: .m10, instanceLabel: "default")
        let savedRun = try await store.saveInSlot(
            NewCalculationRun(
                moduleId: .m10,
                mode: .fast,
                status: m10Res.status,
                inputJSON: try CanonicalJSON.encode(["refrigerant": "R448A", "case": "e2e-mt"]),
                resultJSON: try CanonicalJSON.encode(m10Res),
                resultDigest: m10Digest1,
                provenance: CalculationProvenance(
                    coreVersion: SemanticVersion(major: 1, minor: 0, patch: 0),
                    appVersion: "1.0.0",
                    appBuild: "1",
                    thermoBackend: thermo.backendIdentifier,
                    catalog: try CatalogIdentity(catalogVersion: manifestMeta.version, catalogSHA256: manifestMeta.sha256)
                )
            ),
            slotId: slotM10.slotId,
            lineage: []
        )
        XCTAssertEqual(savedRun.resultDigest, m10Digest1)

        // 11. Build deterministic ReportEngine document & export JSON / CSV (.excelRU) / HTML
        let reportSourceId = "coolprop-8.1.0-heos"
        let traceCitation = SourceCitation(
            sourceId: reportSourceId,
            documentCode: "CoolProp 8.1.0 HEOS",
            version: "8.1.0",
            sectionOrPage: "thermo_saturation_tables_v1.json"
        )
        let bomSourceIds = Set(m10Out.billOfMaterials.compactMap(\.sourceId))
        let extraSources = bomSourceIds.sorted().map { sid in
            ReportSourceEntry(
                citation: SourceCitation(
                    sourceId: sid,
                    documentCode: sid,
                    version: manifestMeta.version
                )
            )
        }
        var reportSources = m10Res.trace.sources
        if !reportSources.contains(where: { $0.sourceId == reportSourceId }) {
            reportSources.append(traceCitation)
        }
        let reportTrace = CalculationTrace(
            traceId: m10Res.trace.traceId,
            moduleId: .m10,
            mode: .fast,
            timestamp: Date(timeIntervalSince1970: 1_766_386_800),
            thermoBackend: thermo.backendIdentifier,
            inputs: m10Res.trace.inputs,
            assumptions: m10Res.trace.assumptions,
            steps: m10Res.trace.steps,
            warnings: m10Res.trace.warnings,
            blockers: m10Res.trace.blockers,
            sources: reportSources
        )
        let statePoint = try ReportStatePoint(
            pointId: "1",
            description: "R448A compressor suction (real CoolProp)",
            state: m01Out.compressorSuctionState,
            atmosphericReference: .standardSeaLevel
        )
        let section = ReportSourceSection(
            sectionId: "M10",
            moduleId: .m10,
            title: "Commercial R448A Cold Store Summary",
            runId: savedRun.runId,
            runResultDigest: savedRun.resultDigest,
            status: m10Res.status,
            isStaleForDraft: false,
            isStaleForFinal: false,
            hasCatalogChangeWarning: false,
            hasUserSuppliedData: false,
            trace: reportTrace,
            typedResults: [
                ReportValueRow(key: "q0", label: "Cooling Capacity", typedValue: .thermalPower(reqCap)),
                ReportValueRow(key: "charge", label: "System Charge", typedValue: .mass(totalCharge)),
                ReportValueRow(key: "receiver", label: "Required Receiver", typedValue: .volume(m06Out.requiredReceiverVolume))
            ],
            statePoints: [statePoint],
            lineage: [],
            charts: []
        )
        let bundle = ReportSourceBundle(
            projectId: project.projectId,
            projectName: project.name,
            generatedAtISO: "2026-12-22T07:35:00.000Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: ReportCatalogIdentity(
                catalogVersion: manifestMeta.version,
                catalogSHA256: manifestMeta.sha256,
                channel: manifestMeta.channel
            ),
            requestedKind: .final,
            language: .ru,
            sections: [section],
            missingModules: [.m03, .m07, .m09],
            billOfMaterials: m10Out.billOfMaterials,
            additionalSources: extraSources
        )

        let doc1 = try ReportDocumentBuilder.build(from: bundle)
        let doc2 = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc1.integrity.documentSHA256, doc2.integrity.documentSHA256)
        XCTAssertEqual(doc1.integrity.documentSHA256.count, 64)

        let json1 = try CanonicalJSONReportExporter.export(doc1)
        let json2 = try CanonicalJSONReportExporter.export(doc2)
        XCTAssertEqual(json1, json2)

        let csvRU = CSVBOMExporter.export(items: doc1.billOfMaterials, dialect: .excelRU)
        XCTAssertEqual(Array(csvRU.prefix(3)), [0xEF, 0xBB, 0xBF]) // UTF-8 BOM
        let csvRUStr = String(decoding: csvRU.dropFirst(3), as: UTF8.self)
        XCTAssertTrue(csvRUStr.contains(";"))

        let html = String(decoding: HTMLReportExporter.export(doc1), as: UTF8.self)
        XCTAssertTrue(html.contains("R448A"))
        XCTAssertTrue(html.contains("bar(a)"))
        XCTAssertTrue(html.contains("bar(g)"))
    }

    // MARK: - Chain B: Industrial R717 Copper & R448A Chiller Freeze Blockers (Real Data)

    func testIndustrialSafetyAndM15ChillerBlockersRealData() throws {
        let thermo = try loadRealThermoBackend()
        let waterProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            density: try Density.kgPerM3(999.0),
            specificHeatCapacity: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: 0.0013, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity(value: 0.58, unit: .wPerMK),
            freezeTemp: try Temperature.celsius(0.0),
            minValidTemp: try Temperature.celsius(1.0),
            maxValidTemp: try Temperature.celsius(30.0),
            sourceCitation: SourceCitation(sourceId: "nist-water", documentCode: "NIST Water Properties")
        )

        // Real R448A at T_dew = +4.0 °C has T_bubble < 0 °C => M15 MUST emit M15_FREEZE_RISK_CRITICAL
        let sat4C = try thermo.saturationPressures(refrigerant: .R448A, at: try .celsius(4.0), reference: .dewPoint)
        XCTAssertLessThan(sat4C.bubbleTemp.value(in: .celsius), 0.0, "Real CoolProp R448A bubble point at +4 C dew is below 0 C")

        let m15Calc = M15ChillerAndIndustrialCalculator()
        let zeotropeFreezeRes = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R448A,
                evaporatingTemp: try Temperature.celsius(4.0),
                condensingTemp: try Temperature.celsius(40.0),
                tempReference: .dewPoint,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(12.0),
                    outletTemp: try Temperature.celsius(7.0),
                    verifiedProperties: waterProps
                ),
                coolingDuty: try ThermalPower(value: 50.0, unit: .kilowatt),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(zeotropeFreezeRes.status, .blocked)
        XCTAssertTrue(zeotropeFreezeRes.blockers.contains { $0.code == "M15_FREEZE_RISK_CRITICAL" })

        // R717 + copperBrazed => blocked in M15
        let r717CopperRes = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R717,
                evaporatingTemp: try Temperature.celsius(6.0),
                condensingTemp: try Temperature.celsius(40.0),
                evaporatorMaterial: .copperBrazed,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(12.0),
                    outletTemp: try Temperature.celsius(7.0),
                    verifiedProperties: waterProps
                ),
                coolingDuty: try ThermalPower(value: 50.0, unit: .kilowatt),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(r717CopperRes.status, .blocked)
        XCTAssertFalse(r717CopperRes.blockers.isEmpty)
    }

    // MARK: - Chain C: Sub-Zero MEG 30% Glycol Chiller + Real BITZER R410A Grid Evaluator

    func testGlycolChillerAndBitzerR410AEndToEndRealData() throws {
        // 1. Load real CoolProp INCOMP secondary fluids, real CoolProp HEOS R410A, and real BITZER R410A grid
        let fluidLoader = try SecondaryFluidCatalogLoader(
            fileURL: verifiedDirURL.appendingPathComponent("secondary_fluids_coolprop_v1.json")
        )
        let thermo = try loadRealThermoBackend()
        let catalogBundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)
        let gridEvaluator = try BitzerRatingGridEvaluator(points: catalogBundle.r410aRatingGrid)

        // 2. Evaluate real MEG 30% at mean glycol temperature (-2.5 °C for 0 °C -> -5 °C loop)
        let megEval = try fluidLoader.evaluate(
            fluidKind: .meg,
            concentration: try Percentage(percent: 30.0),
            temperature: try Temperature.celsius(-2.5)
        )
        XCTAssertEqual(megEval.freezeTemp.value(in: .celsius), -14.58, accuracy: 0.1)
        XCTAssertEqual(megEval.provenance.sourceId, "coolprop-8.1.0-incomp")

        let megProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .ethyleneGlycol,
            concentration: megEval.concentration,
            density: megEval.density,
            specificHeatCapacity: megEval.specificHeatCapacity,
            dynamicViscosity: megEval.dynamicViscosity,
            thermalConductivity: megEval.thermalConductivity,
            freezeTemp: megEval.freezeTemp,
            minValidTemp: megEval.minValidTemp,
            maxValidTemp: megEval.maxValidTemp,
            sourceCitation: SourceCitation(
                sourceId: megEval.provenance.sourceId,
                documentCode: megEval.provenance.documentCode,
                version: megEval.provenance.coolpropVersion
            )
        )

        // 3. Evaluate real BITZER 4FDC-5Y R410A capacity/COP at interior point (To = -10 °C, Tc = 35 °C)
        let compRating = try gridEvaluator.evaluate(
            model: "4FDC-5Y",
            refrigerant: .r410A,
            frequency: try Frequency.hz(50.0),
            evaporatingTemp: try Temperature.celsius(-10.0),
            condensingTemp: try Temperature.celsius(35.0)
        )
        XCTAssertGreaterThan(compRating.coolingCapacity.value(in: .kilowatt), 0.0)
        XCTAssertGreaterThan(compRating.powerInput.value(in: .kilowatt), 0.0)
        XCTAssertGreaterThan(compRating.cop.rawValue, 1.0)
        XCTAssertEqual(compRating.sourceId, "bitzer-kp-101-rus")

        // 4. Sub-zero glycol chiller sized directly from BITZER 4FDC-5Y cooling capacity: valid (where pure water freezes!)
        let m15Calc = M15ChillerAndIndustrialCalculator()
        let okRes = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R410A,
                evaporatingTemp: try Temperature.celsius(-10.0),
                condensingTemp: try Temperature.celsius(35.0),
                tempReference: .dewPoint,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(0.0),
                    outletTemp: try Temperature.celsius(-5.0),
                    verifiedProperties: megProps
                ),
                coolingDuty: compRating.coolingCapacity,
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        // With default 5.0 ΔK margin, MEG 30% (T_freeze=-14.58 °C) blocks To=-10 °C (margin=4.58 ΔK).
        XCTAssertEqual(okRes.status, .blocked)
        XCTAssertTrue(okRes.blockers.contains { $0.code == "M15_FREEZE_RISK_CRITICAL" })

        // With explicit 3.0 ΔK margin, To=-10 °C (margin=4.58 ΔK) passes .valid while pure water would freeze!
        let okMarginRes = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R410A,
                evaporatingTemp: try Temperature.celsius(-10.0),
                condensingTemp: try Temperature.celsius(35.0),
                tempReference: .dewPoint,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(0.0),
                    outletTemp: try Temperature.celsius(-5.0),
                    verifiedProperties: megProps
                ),
                requiredFreezeMargin: try TemperatureDelta.kelvinDelta(3.0),
                coolingDuty: compRating.coolingCapacity,
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertTrue(okMarginRes.isValid, "MEG 30% chiller at To=-10 °C, T_out=-5 °C with 3.0 ΔK margin must be valid")
        XCTAssertNotEqual(okMarginRes.status, .blocked)
        let okOut = try XCTUnwrap(okMarginRes.output)
        XCTAssertGreaterThan(okOut.pumpHydraulicPower.value(in: .watt), 0.0)
        XCTAssertGreaterThan(okOut.secondaryFluidMassFlow.value(in: .kgPerSecond), 0.0)

        // 5. Drop T_evap into MEG 30% freeze-margin zone (T_evap = -13 °C, margin=1.58 ΔK <= 3.0 ΔK => blocked)
        let freezeRes = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R410A,
                evaporatingTemp: try Temperature.celsius(-13.0),
                condensingTemp: try Temperature.celsius(35.0),
                tempReference: .dewPoint,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(0.0),
                    outletTemp: try Temperature.celsius(-5.0),
                    verifiedProperties: megProps
                ),
                requiredFreezeMargin: try TemperatureDelta.kelvinDelta(3.0),
                coolingDuty: compRating.coolingCapacity,
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(freezeRes.status, .blocked)
        XCTAssertNil(freezeRes.output)
        XCTAssertTrue(freezeRes.blockers.contains { $0.code == "M15_FREEZE_RISK_CRITICAL" })
    }

    // MARK: - Chain D: RF Normative Cold Store, Food Freezing & PUE-7 Electrical -> .rtproj Round-Trip

    func testRFNormativeColdStoreFoodAndElectricalEndToEnd() async throws {
        // 1. Load real normative datasets & real BITZER catalog
        let sp131 = try NormativeReferenceLoaders.loadRFClimateStations(
            from: verifiedDirURL.appendingPathComponent("rf_sp131_climate_stations_v1.json")
        )
        let foodDS = try NormativeReferenceLoaders.loadFoodThermalProperties(
            from: verifiedDirURL.appendingPathComponent("food_thermal_properties_v1.json")
        )
        let pue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: verifiedDirURL.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        let catalog = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)

        let krasnodar = try XCTUnwrap(sp131.stations.first { $0.cityEN == "Krasnodar" })
        XCTAssertEqual(krasnodar.tExt098.value(in: .celsius), 32.0, accuracy: 1e-6)
        let beefRec = try XCTUnwrap(foodDS.products.first { $0.productId == "beef_lean" })
        let bitzerComp = try XCTUnwrap(catalog.ecolineV1Compressors.first { $0.maxOperatingCurrent != nil })
        let compMRA = try XCTUnwrap(bitzerComp.maxOperatingCurrent)

        // 2. M02: Krasnodar summer ambient (32.0 °C) + lean beef cp_above
        let m02Res = M02ColdRoomLoadCalculator.calculate(
            input: M02ColdRoomInput(
                mode: .fast,
                length: try Length(value: 8.0, unit: .meter),
                width: try Length(value: 6.0, unit: .meter),
                height: try Length(value: 4.0, unit: .meter),
                chamberAirTemp: try .celsius(2.0),
                chamberRelativeHumidity: try Percentage(percent: 85),
                ambientTemp: krasnodar.tExt098,
                ambientRelativeHumidity: try Percentage(percent: 55),
                insulationThickness: try Length(value: 120, unit: .millimeter),
                productDailyTurnover: try Mass(value: 3000, unit: .kilogram),
                storedProductMass: try Mass(value: 15_000, unit: .kilogram),
                productIncomingTemp: try .celsius(8.0),
                productTargetTemp: try .celsius(2.0),
                productSpec: ProductThermalSpec(
                    name: beefRec.nameEN,
                    specificHeatAboveFreezing: beefRec.cpAboveFreezing,
                    sourceId: foodDS.header.sourceId
                ),
                lightingPower: try .watt(300),
                evaporatorFanPower: try .watt(400)
            )
        )
        XCTAssertTrue(m02Res.isValid)

        // 3. M12: Freezing beef_lean from +4 °C to -18 °C using ASHRAE Table 3 properties
        let m12Res = M12ProductCoolingFreezingCalculator().calculate(
            input: M12Input(
                mode: .detailed,
                product: .verified(
                    M12VerifiedProductProperties(
                        productId: beefRec.productId,
                        name: beefRec.nameEN,
                        cpAboveFreezing: beefRec.cpAboveFreezing,
                        cpBelowFreezing: beefRec.cpBelowFreezing,
                        latentHeatOfFreezing: beefRec.latentHeat,
                        freezingTemp: beefRec.cryoscopicTemp,
                        density: try Density.kgPerM3(1050.0),
                        thermalConductivityFrozen: try ThermalConductivity(value: 1.4, unit: .wPerMK),
                        sourceCitation: SourceCitation(sourceId: foodDS.header.sourceId, documentCode: "ASHRAE Table 3")
                    )
                ),
                batchMass: try Mass.kg(1000.0),
                initialProductTemp: try .celsius(4.0),
                targetProductTemp: try .celsius(-18.0),
                processDuration: try TimeDuration.hours(10.0),
                packaging: .unpackaged,
                chamberAirTemp: try .celsius(-28.0),
                airHeatTransferCoeff: try HeatTransferCoeff(value: 25.0, unit: .wPerM2K),
                geometry: .slab(thickness: try Length(value: 0.10, unit: .meter)),
                peakLoadFactor: try DimensionlessRatio(rawRatio: 1.2)
            )
        )
        XCTAssertTrue(m12Res.isValid)
        let m12Out = try XCTUnwrap(m12Res.output)
        XCTAssertGreaterThan(m12Out.totalProductHeatEnergy.value(in: .kilojoule), 200_000.0)
        XCTAssertNotNil(m12Out.estimatedFreezingDuration)

        // 4. M13: PUE-7 12 copper cables + GOST 22483 resistivity + real BITZER MRA/LRA
        let conductorRows = pue7.cables.map { row in
            M13VerifiedConductorRow(
                crossSection: row.crossSection,
                material: .copper,
                maxAmpacity: row.maxContinuousCurrent,
                resistivity: pue7.copperResistivity20C,
                sourceCitation: SourceCitation(sourceId: pue7.header.sourceId, documentCode: row.sourceCitation)
            )
        }
        let m13Res = M13ElectricalAndAutomationCalculator().calculate(
            input: M13Input(
                mode: .fast,
                supply: M13SupplySpec(
                    phaseCount: .threePhase,
                    motorNominalVoltage: try Voltage.volts(400.0),
                    gridVoltage: try Voltage.volts(400.0),
                    supplyFrequency: try Frequency.hz(50.0),
                    powerFactor: try PowerFactor(rawValue: 0.85)
                ),
                loads: [
                    M13ElectricalLoadItem(
                        id: bitzerComp.model,
                        category: .compressor,
                        maxOperatingCurrentMRA: compMRA,
                        startingMethod: .directOnLine
                    )
                ],
                cableSizing: M13CableSizingSpec(
                    lineLength: try Length.meter(25.0),
                    material: .copper,
                    verifiedConductorTable: conductorRows
                )
            )
        )
        XCTAssertTrue(m13Res.isValid)
        let selectedCable = try XCTUnwrap(m13Res.output?.cableResult)
        XCTAssertGreaterThanOrEqual(selectedCable.selectedCrossSection.value(in: .squareMillimeter), 1.5)

        // 5. Persist to InMemoryProjectStore -> export/import .rtproj with SHA-256 integrity seal
        let store = InMemoryProjectStore(clock: FixedClock(), idGenerator: FixedIDGenerator())
        let project = try await store.createProject(ProjectDraft(name: "Krasnodar Beef Freezer", siteName: krasnodar.cityEN))
        let slotM02 = try await store.addSlot(projectId: project.projectId, moduleId: .m02, instanceLabel: "default")
        let slotM13 = try await store.addSlot(projectId: project.projectId, moduleId: .m13, instanceLabel: "default")

        let catMeta = try loadCatalogSHA256()
        let m02Digest = try CanonicalJSON.digest(m02Res, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        let m02Run = try await store.saveInSlot(
            NewCalculationRun(
                moduleId: .m02,
                mode: .fast,
                status: m02Res.status,
                inputJSON: try CanonicalJSON.encode(["city": krasnodar.cityEN]),
                resultJSON: try CanonicalJSON.encode(m02Res),
                resultDigest: m02Digest,
                provenance: CalculationProvenance(
                    coreVersion: SemanticVersion(major: 1, minor: 0, patch: 0),
                    appVersion: "1.0.0",
                    appBuild: "1",
                    thermoBackend: "normative-rf-v1",
                    catalog: try CatalogIdentity(catalogVersion: catMeta.version, catalogSHA256: catMeta.sha256)
                )
            ),
            slotId: slotM02.slotId,
            lineage: []
        )

        let payload = ProjectArchivePayload(
            project: project,
            slots: [slotM02, slotM13],
            runs: [m02Run],
            links: [],
            catalogSnapshots: [
                CatalogSnapshotRecord(
                    catalogSHA256: catMeta.sha256,
                    catalogVersion: catMeta.version,
                    schemaVersion: 1,
                    channel: .dev,
                    manifestJSON: Data("{\"catalogVersion\":\"\(catMeta.version)\"}".utf8),
                    firstUsedAt: "2026-12-22T08:40:00.000Z"
                )
            ],
            exportedAtISO: "2026-12-22T08:40:00.000Z",
            appVersion: "1.0.0"
        )
        let archiveBytes = try ProjectArchiveCodec.encode(payload: payload)
        let imported = try ProjectArchiveCodec.decode(data: archiveBytes)
        XCTAssertEqual(imported.project.name, "Krasnodar Beef Freezer")
        XCTAssertEqual(imported.runs.first?.resultDigest, m02Digest)
        XCTAssertEqual(imported.catalogSnapshots.first?.catalogSHA256, catMeta.sha256)
    }

    // MARK: - Chain E: Marine RMRS End-to-End Real Data (CuNi 90/10 Pass + Roll/Copper Blockers)

    func testMarineRMRSEndToEndRealData() throws {
        let thermo = try loadRealThermoBackend()
        let rmrsDS = try NormativeReferenceLoaders.loadRMRSMarineLimits(
            from: verifiedDirURL.appendingPathComponent("rmrs_marine_limits_v1.json")
        )
        XCTAssertEqual(rmrsDS.rollStatic.value(in: .degree), 15.0, accuracy: 1e-6)
        XCTAssertEqual(rmrsDS.rollDynamic.value(in: .degree), 22.5, accuracy: 1e-6)
        XCTAssertEqual(rmrsDS.seawaterStandardTemp.value(in: .celsius), 32.0, accuracy: 1e-6)

        // Confirm real CoolProp R134a condensing pressure at +42 °C is finite and positive
        let condSat = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(42.0), reference: .dewPoint)
        XCTAssertGreaterThan(condSat.pressure.value(in: .bar), 9.0)

        let rmrs = M14VerifiedMarineLimits(
            profile: .rmrsPartXII,
            maxStaticList: rmrsDS.rollStatic,
            maxDynamicRoll: rmrsDS.rollDynamic,
            maxStaticTrim: rmrsDS.trimStatic,
            maxDynamicPitch: rmrsDS.trimDynamic,
            maxDesignSeawaterTemp: rmrsDS.seawaterStandardTemp,
            requiredStandbyCompressors: rmrsDS.minStandbyCompressors,
            requiredStandbyPumps: rmrsDS.minStandbySeawaterPumps,
            defaultSeawaterFouling: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
            sourceCitation: SourceCitation(sourceId: rmrsDS.header.sourceId, documentCode: rmrsDS.sourceCitation)
        )
        let calc = M14MarineRefrigerationCalculator()
        let vessel = M14VesselDesignConditions(
            designSeawaterTemp: try Temperature.celsius(30.0),
            designCondensingTemp: try Temperature.celsius(42.0),
            vesselStaticList: try Angle.degrees(12.0),
            vesselDynamicRoll: try Angle.degrees(20.0),
            vesselStaticTrim: try Angle.degrees(4.0),
            vesselDynamicPitch: try Angle.degrees(6.0)
        )

        // Valid CuNi 90/10 marine configuration with 1+1 redundancy
        let validRes = calc.calculate(
            input: M14Input(
                mode: .detailed,
                classificationProfile: .rmrsPartXII,
                verifiedMarineLimits: rmrs,
                vesselConditions: vessel,
                equipment: M14EquipmentMarineCapability(
                    isMarineCertifiedCompressor: true,
                    hasMarineOilManagement: true,
                    ratedMaxStaticList: try Angle.degrees(15.0),
                    ratedMaxDynamicRoll: try Angle.degrees(22.5),
                    ratedMaxStaticTrim: try Angle.degrees(5.0),
                    ratedMaxDynamicPitch: try Angle.degrees(10.0),
                    condenserTubeMaterial: .cuNi90_10,
                    condenserFoulingFactor: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
                    installedCompressorCount: 2,
                    requiredOperatingCompressors: 1,
                    installedSeawaterPumpsCount: 2,
                    requiredOperatingSeawaterPumps: 1,
                    refrigerant: .R134a,
                    machineryRoomVentilationVerified: true,
                    unitCoolingCapacity: try ThermalPower(value: 25.0, unit: .kilowatt)
                ),
                cargoHoldLoadLink: try ThermalPower(value: 20.0, unit: .kilowatt)
            )
        )
        XCTAssertTrue(validRes.isValid)
        XCTAssertEqual(validRes.output?.classificationComplianceStatus, .compliant)

        // Copper seawater condenser tubes -> blocked
        let blockedCopperRes = calc.calculate(
            input: M14Input(
                mode: .detailed,
                classificationProfile: .rmrsPartXII,
                verifiedMarineLimits: rmrs,
                vesselConditions: vessel,
                equipment: M14EquipmentMarineCapability(
                    isMarineCertifiedCompressor: true,
                    hasMarineOilManagement: true,
                    ratedMaxStaticList: try Angle.degrees(15.0),
                    ratedMaxDynamicRoll: try Angle.degrees(22.5),
                    ratedMaxStaticTrim: try Angle.degrees(5.0),
                    ratedMaxDynamicPitch: try Angle.degrees(10.0),
                    condenserTubeMaterial: .copper,
                    condenserFoulingFactor: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
                    installedCompressorCount: 2,
                    requiredOperatingCompressors: 1,
                    installedSeawaterPumpsCount: 2,
                    requiredOperatingSeawaterPumps: 1,
                    refrigerant: .R134a,
                    machineryRoomVentilationVerified: true,
                    unitCoolingCapacity: try ThermalPower(value: 25.0, unit: .kilowatt)
                ),
                cargoHoldLoadLink: try ThermalPower(value: 20.0, unit: .kilowatt)
            )
        )
        XCTAssertEqual(blockedCopperRes.status, .blocked)
        XCTAssertNil(blockedCopperRes.output)
        XCTAssertFalse(blockedCopperRes.blockers.isEmpty)

        // Roll-exceeded (rated 15° < required RMRS 22.5°) with valid CuNi 90/10 tubes -> blocked
        let blockedRollRes = calc.calculate(
            input: M14Input(
                mode: .detailed,
                classificationProfile: .rmrsPartXII,
                verifiedMarineLimits: rmrs,
                vesselConditions: vessel,
                equipment: M14EquipmentMarineCapability(
                    isMarineCertifiedCompressor: true,
                    hasMarineOilManagement: true,
                    ratedMaxStaticList: try Angle.degrees(15.0),
                    ratedMaxDynamicRoll: try Angle.degrees(15.0),
                    ratedMaxStaticTrim: try Angle.degrees(5.0),
                    ratedMaxDynamicPitch: try Angle.degrees(10.0),
                    condenserTubeMaterial: .cuNi90_10,
                    condenserFoulingFactor: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
                    installedCompressorCount: 2,
                    requiredOperatingCompressors: 1,
                    installedSeawaterPumpsCount: 2,
                    requiredOperatingSeawaterPumps: 1,
                    refrigerant: .R134a,
                    machineryRoomVentilationVerified: true,
                    unitCoolingCapacity: try ThermalPower(value: 25.0, unit: .kilowatt)
                ),
                cargoHoldLoadLink: try ThermalPower(value: 20.0, unit: .kilowatt)
            )
        )
        XCTAssertEqual(blockedRollRes.status, .blocked)
        XCTAssertNil(blockedRollRes.output)
        XCTAssertFalse(blockedRollRes.blockers.isEmpty)
    }
}
