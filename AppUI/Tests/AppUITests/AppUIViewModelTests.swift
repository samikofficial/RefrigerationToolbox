#if canImport(SwiftUI) && canImport(XCTest)
import CalculationCore
import CoreUnits
import Entitlements
import EquipmentDatabase
import Foundation
import ReportEngine
import SwiftUI
import ThermoEngine
import XCTest
@testable import RefrigerationToolbox

@MainActor
final class AppUIViewModelTests: XCTestCase {

    func testAppEnvironmentPreviewInitializesCleanlyWithDefaultFreeTier() async {
        let env = AppEnvironment.makePreview()
        XCTAssertEqual(env.activeTier, .free)
        XCTAssertEqual(env.unitPreferences.pressureScale, .gaugeBar)
        XCTAssertEqual(env.unitPreferences.language, .ru)
        await env.bootstrap()
        XCTAssertEqual(env.activeTier, .free)
    }

    func testProductionAppEnvironmentLoadsAllBundledResourcesAndRunsCalculations() throws {
        let env = AppEnvironment()
        XCTAssertEqual(env.dataLoadErrors, [], "All bundled JSONs/SQLite must load with zero errors: \(env.dataLoadErrors)")
        if case .unavailable(let reason) = env.thermoBackendKind {
            XCTFail("Thermo backend unavailable in Bundle.main: \(reason)")
        }
        XCTAssertNotNil(env.bitzerCatalogBundle)
        XCTAssertGreaterThanOrEqual(env.compressorQueryService?.records.count ?? 0, 200)
        XCTAssertNotNil(env.secondaryFluidCatalog)
        XCTAssertNotNil(env.rfClimateDataset)
        XCTAssertNotNil(env.foodPropertiesDataset)
        XCTAssertNotNil(env.pue7CablesDataset)
        XCTAssertNotNil(env.rmrsMarineLimitsDataset)

        let m01Input = M01CycleInput(
            mode: .fast,
            refrigerant: .R448A,
            evaporationSpec: .temperature(try Temperature.celsius(-10.0), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(40.0), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
            subcooling: try TemperatureDelta.kelvinDelta(3.0),
            targetCoolingCapacity: try ThermalPower.kW(10.0),
            isentropicEfficiency: try Percentage(percent: 70.0),
            electromechanicalEfficiency: try Percentage(percent: 90.0)
        )
        let res = M01CycleCalculator.calculate(input: m01Input, thermo: env.thermo)
        XCTAssertNotEqual(res.status, CalculationStatus.blocked)
        XCTAssertNotNil(res.output?.copEffective)
        let vSuc = try XCTUnwrap(res.output?.suctionVolumeFlow)
        XCTAssertNotNil(env.seriesApprovalsLoader)
        let matches = CompressorQuickSelectorView.matchCompressors(
            env: env,
            refrigerant: .R448A,
            tEvapC: -10.0,
            tCondC: 40.0,
            suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
        )
        XCTAssertFalse(matches.isEmpty, "CompressorQuickSelectorView must find verified-series candidates for 10 kW R448A duty")
        let r32Matches = CompressorQuickSelectorView.matchCompressors(
            env: env,
            refrigerant: .R32,
            tEvapC: -10.0,
            tCondC: 40.0,
            suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
        )
        XCTAssertTrue(r32Matches.isEmpty, "R32 has no verified catalog series in v1 and must return zero candidates")
        let r410OutMatches = CompressorQuickSelectorView.matchCompressors(
            env: env,
            refrigerant: .R410A,
            tEvapC: -45.0,
            tCondC: 60.0,
            suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
        )
        XCTAssertTrue(r410OutMatches.isEmpty, "Extreme out-of-envelope (-45/+60) R410A must return zero candidates")
        let r717Matches = CompressorQuickSelectorView.matchCompressors(
            env: env,
            refrigerant: .R717,
            tEvapC: -10.0,
            tCondC: 35.0,
            suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
        )
        XCTAssertFalse(r717Matches.isEmpty, "R717 must return NH3_OPEN_WA candidates")
        XCTAssertTrue(r717Matches.allSatisfy { $0.record.series == "NH3_OPEN_WA" }, "R717 must NEVER recommend semi-hermetic compressors")
    }

    func testFastModeRecordsAssumptionsAndDetailedModeBlocksMissingConductivity() throws {
        let env = AppEnvironment.makePreview()
        let vm = ModuleWorkspaceViewModel(activeModule: .m02)
        vm.mode = .fast
        vm.insulationConductivityText = ""

        let fastInput = M02ColdRoomInput(
            mode: .fast,
            length: try Length.meter(6.0),
            width: try Length.meter(4.0),
            height: try Length.meter(3.2),
            chamberAirTemp: try Temperature.celsius(0.0),
            chamberRelativeHumidity: try Percentage(percent: 85.0),
            ambientTemp: try Temperature.celsius(32.0),
            ambientRelativeHumidity: try Percentage(percent: 60.0),
            insulationThickness: try Length.millimeter(100.0),
            insulationThermalConductivity: nil,
            productDailyTurnover: try Mass.kg(1500.0),
            storedProductMass: try Mass.kg(8000.0),
            productIncomingTemp: try Temperature.celsius(18.0),
            productTargetTemp: try Temperature.celsius(0.0),
            productSpec: ProductThermalSpec(
                name: "Chilled Meat",
                specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
                specificHeatBelowFreezing: try SpecificHeatCapacity(value: 1.72, unit: .kilojoulePerKgK),
                freezingPoint: try Temperature.celsius(-1.7),
                latentHeatOfFreezing: try Enthalpy.kJPerKg(232.0),
                respirationHeatPerTonne: nil,
                sourceId: "gost-product-meat-v1"
            ),
            lightingPower: try ElectricalPower.kW(0.24),
            evaporatorFanPower: try ElectricalPower.kW(0.60)
        )
        let fastResult = M02ColdRoomLoadCalculator.calculate(input: fastInput)
        XCTAssertNotNil(fastResult.output)
        XCTAssertFalse(fastResult.trace.assumptions.isEmpty, "Fast mode must log explicit assumptions")

        let detailedInput = M02ColdRoomInput(
            mode: .detailed,
            length: fastInput.length,
            width: fastInput.width,
            height: fastInput.height,
            chamberAirTemp: fastInput.chamberAirTemp,
            chamberRelativeHumidity: fastInput.chamberRelativeHumidity,
            ambientTemp: fastInput.ambientTemp,
            ambientRelativeHumidity: fastInput.ambientRelativeHumidity,
            insulationThickness: fastInput.insulationThickness,
            insulationThermalConductivity: nil,
            productDailyTurnover: fastInput.productDailyTurnover,
            storedProductMass: fastInput.storedProductMass,
            productIncomingTemp: fastInput.productIncomingTemp,
            productTargetTemp: fastInput.productTargetTemp,
            productSpec: fastInput.productSpec,
            lightingPower: fastInput.lightingPower,
            evaporatorFanPower: fastInput.evaporatorFanPower
        )
        let detailedResult = M02ColdRoomLoadCalculator.calculate(input: detailedInput)
        XCTAssertEqual(detailedResult.status, CalculationStatus.blocked)
        XCTAssertNil(detailedResult.output, "Blocked result must suppress output numbers")
        XCTAssertFalse(detailedResult.trace.blockers.isEmpty)

        // Verify ViewModel zero-number guard flag matches CalculationResult
        vm.payload = .m02(detailedResult)
        XCTAssertEqual(vm.payload?.status, .blocked)
        XCTAssertEqual(vm.payload?.hasOutput, false)
        _ = env
    }

    func testENTT01EntitlementsNeverAlterCalculationCoreOutputsOrBlockers() async throws {
        let freeStub = StubEntitlementProvider(initialTier: .free)
        let proStub = StubEntitlementProvider(initialTier: .pro)

        let freeTier = await freeStub.currentTier()
        let proTier = await proStub.currentTier()
        XCTAssertEqual(freeTier, .free)
        XCTAssertEqual(proTier, .pro)

        // FeatureGate controls UI-level project limits / branded PDF only
        XCTAssertTrue(FeatureGate.canCreateProject(existingCount: 0, tier: freeTier))
        XCTAssertFalse(FeatureGate.canCreateProject(existingCount: FeatureGate.maxFreeProjects, tier: freeTier))
        XCTAssertTrue(FeatureGate.canCreateProject(existingCount: FeatureGate.maxFreeProjects, tier: proTier))
        XCTAssertFalse(FeatureGate.canExportBrandedFinalPDF(tier: freeTier))
        XCTAssertTrue(FeatureGate.canExportBrandedFinalPDF(tier: proTier))

        // CalculationCore output is strictly independent of AccessTier
        let envFree = AppEnvironment(entitlements: freeStub)
        let envPro = AppEnvironment(entitlements: proStub)
        await envFree.bootstrap()
        await envPro.bootstrap()

        let input = M01CycleInput(
            mode: .fast,
            refrigerant: .R404A,
            evaporationSpec: .temperature(try Temperature.celsius(-10.0), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(40.0), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
            subcooling: try TemperatureDelta.kelvinDelta(2.0),
            targetCoolingCapacity: try ThermalPower.kW(15.0)
        )
        let resFree = M01CycleCalculator.calculate(input: input, thermo: envFree.thermo)
        let resPro = M01CycleCalculator.calculate(input: input, thermo: envPro.thermo)

        XCTAssertEqual(resFree.status, resPro.status)
        XCTAssertEqual(resFree.output, resPro.output)
        XCTAssertEqual(resFree.trace.blockers, resPro.trace.blockers)
        XCTAssertEqual(resFree.trace.assumptions, resPro.trace.assumptions)
        XCTAssertEqual(resFree.trace.sources, resPro.trace.sources)
    }

    func testEngineeringFormattingExplicitUnitsAndPowerSuffixes() throws {
        let pAbs = Pressure.absolute(try AbsolutePressure.bar(5.0))
        XCTAssertTrue(
            EngineeringFormatting.pressure(pAbs, preferredScale: .absoluteBar, atmosphericReference: .standardSeaLevel, language: .en)
                .contains("bar(a)")
        )
        XCTAssertTrue(
            EngineeringFormatting.pressure(pAbs, preferredScale: .gaugeBar, atmosphericReference: .standardSeaLevel, language: .en)
                .contains("bar(g)")
        )
        XCTAssertTrue(EngineeringFormatting.thermalPower(try ThermalPower.kW(10.0), language: .en).contains("kW (th)"))
        XCTAssertTrue(EngineeringFormatting.electricalPower(try ElectricalPower.kW(3.5), language: .en).contains("kW (el)"))
        XCTAssertTrue(EngineeringFormatting.mechanicalPower(try MechanicalPower.kW(3.2), language: .en).contains("kW (mech)"))
    }

    func testEquipmentSearchIndexFindsVerifiedCompressorAndFluid() throws {
        let comp = try CompressorRecord(
            compressorId: "bitzer_ecoline_4fdc_5y_m1",
            manufacturer: .bitzer,
            series: "ECOLINE",
            model: "4FDC-5Y",
            compressorType: .reciprocatingSemihermetic,
            motorVersion: .m1,
            sourceId: "bitzer-kp-101-rus"
        )
        let index = EquipmentSearchIndex(compressors: [comp])
        let hits = index.search(query: "4FDC", categories: [.compressor], limit: 10)
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?.sourceId, "bitzer-kp-101-rus")
    }

    func testPHDiagramSVGExporterProducesNonEmptyVectorSVG() throws {
        guard let url = Bundle.main.url(forResource: "thermo_saturation_tables_v1", withExtension: "json") else {
            return // Skip gracefully when running test target without copied app resources
        }
        let backend = try TabulatedCoolPropBackend(fileURL: url)
        let dome = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: backend, sampleCount: 20)
        let input = M01CycleInput(
            mode: .fast,
            refrigerant: .R448A,
            evaporationSpec: .temperature(try Temperature.celsius(-10.0), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(40.0), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
            subcooling: try TemperatureDelta.kelvinDelta(2.0),
            targetCoolingCapacity: try ThermalPower.kW(15.0)
        )
        let res = M01CycleCalculator.calculate(input: input, thermo: backend)
        let out = try XCTUnwrap(res.output)
        let svg = try PHDiagramSVGExporter.render(dome: dome, cycle: out, title: "R448A Test")
        XCTAssertTrue(svg.hasPrefix("<svg"))
        XCTAssertTrue(svg.hasSuffix("</svg>"))
        XCTAssertFalse(svg.contains("NaN"))
    }

    func testAdversarialInputsAndRedTeamSecurity() throws {
        let env = AppEnvironment()
        XCTAssertEqual(env.dataLoadErrors, [])

        // 1. Diagnostics Hub coverage (10 unique tools)
        let toolIds = EngineeringDiagnosticsHubView.tools.map(\.id)
        XCTAssertEqual(toolIds.count, 10)
        XCTAssertEqual(Set(toolIds).count, 10, "Diagnostic tool IDs must be unique")

        // 2. BITZER R410A exact rating grid inline check
        let r410Matches = CompressorQuickSelectorView.matchCompressors(
            env: env,
            refrigerant: .R410A,
            tEvapC: -5.0,
            tCondC: 40.0,
            suctionVolumeM3H: 10.0,
            frequencyHz: 50,
            manufacturerFilter: "BITZER"
        )
        if let rated = r410Matches.first(where: { $0.bitzerGridRating != nil }) {
            let r = try XCTUnwrap(rated.bitzerGridRating)
            XCTAssertTrue(rated.envelopeVerified)
            XCTAssertGreaterThan(r.coolingCapacity.value(in: .kilowatt), 0.0)
            XCTAssertGreaterThan(r.cop.rawValue, 1.0)
        } else {
            XCTFail("Expected at least one BITZER R410A candidate with verified rating grid")
        }

        // 3. Red-team adversarial fuzzing on ModuleWorkspaceViewModel
        let badInputs = ["", "NaN", "inf", "<script>alert(1)</script>", "-99999"]
        let vm = ModuleWorkspaceViewModel(activeModule: .m01)
        for bad in badInputs {
            vm.evapTempText = bad
            vm.runCalculation(env: env)
            vm.cancelActiveCalculation()
        }
        vm.evapTempText = "50"
        vm.condTempText = "-10"
        let invertedInput = M01CycleInput(
            mode: .fast,
            refrigerant: .R448A,
            evaporationSpec: .temperature(try Temperature.celsius(50.0), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(-10.0), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
            subcooling: try TemperatureDelta.kelvinDelta(3.0),
            targetCoolingCapacity: try ThermalPower.kW(10.0),
            isentropicEfficiency: try Percentage(percent: 70.0),
            electromechanicalEfficiency: try Percentage(percent: 90.0)
        )
        let invertedRes = M01CycleCalculator.calculate(input: invertedInput, thermo: env.thermo)
        XCTAssertEqual(invertedRes.status, .blocked, "Inverted t0 > tc must be blocked")

        // 4. Adversarial boundary attacks on CoreUnits & the 5 new diagnostic estimators
        XCTAssertThrowsError(try Density(value: 0.0, unit: .kgPerCubicMeter))
        XCTAssertThrowsError(try HeatTransferCoeff.wPerM2K(-1.0))

        let oilRes = OilReturnVelocityChecker().check(input: OilReturnVelocityInput(
            orientation: .verticalRiser,
            massFlow: try MassFlow.kgPerSecond(0.0),
            vaporDensity: try Density(value: 10.0, unit: .kgPerCubicMeter),
            innerDiameter: try Length.millimeter(0.0),
            minRequiredVelocity: try Velocity(value: 0.0, unit: .metersPerSecond)
        ))
        XCTAssertEqual(oilRes.status, .blocked)

        let fgRes = LiquidLineFlashGasChecker().check(input: LiquidLineFlashGasInput(
            refrigerant: .R448A,
            condenserOutletPressure: try AbsolutePressure.bar(1.0),
            liquidTempAtValve: try Temperature.celsius(40.0),
            liquidDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
            frictionPressureDrop: try PressureDelta(value: 500.0, unit: .kilopascal),
            verticalRise: try Length.meter(10.0)
        ), thermo: env.thermo)
        XCTAssertEqual(fgRes.status, .blocked)

        let insRes = InsulationThicknessEstimator().estimate(input: InsulationThicknessInput(
            ambientTemp: try Temperature.celsius(25.0),
            ambientRelativeHumidity: try Percentage(percent: 70.0),
            coldSurfaceTemp: try Temperature.celsius(-20.0),
            thermalConductivity: try ThermalConductivity(value: 0.0, unit: .wPerMK),
            externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(10.0)
        ))
        XCTAssertEqual(insRes.status, .blocked)

        let pdRes = ColdRoomPullDownTimeEstimator().estimate(input: ColdRoomPullDownInput(
            productMass: try Mass(value: 1000.0, unit: .kilogram),
            productSpecificHeat: try SpecificHeatCapacity(value: 3.4, unit: .kilojoulePerKgK),
            initialTemp: try Temperature.celsius(2.0),
            targetTemp: try Temperature.celsius(15.0),
            evaporatorCapacity: try ThermalPower.kW(5.0),
            baseHeatLoad: try ThermalPower.kW(10.0)
        ))
        XCTAssertEqual(pdRes.status, .blocked)

        let foulRes = CondenserFoulingImpactEstimator().estimate(input: CondenserFoulingImpactInput(
            cleanOverallU: try HeatTransferCoeff.wPerM2K(850.0),
            foulingResistance: try ThermalResistance(value: 0.0002, unit: .squareMeterKelvinPerWatt),
            cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
            powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 3.0),
            cleanCompressorPower: try ElectricalPower.kW(0.0)
        ))
        XCTAssertEqual(foulRes.status, .blocked)

        // 5. XSS Attack on HTMLReportExporter
        let xssPayload = "<script>alert('xss')</script> & Test"
        let doc = EngineeringReportDocument(
            reportKind: .draft,
            language: .ru,
            header: ReportHeader(
                projectId: "p-xss",
                projectName: xssPayload,
                generatedAtISO: "2026-12-31T14:00:00Z",
                appVersion: "1.0.0",
                coreVersion: "1.0.0",
                thermoBackends: ["test"],
                catalog: nil,
                calculationModes: [.m01: .fast],
                draftWatermark: nil
            ),
            sections: [],
            assumptionsRegister: [],
            diagnosticsRegister: [],
            sourcesRegister: [],
            billOfMaterials: [],
            integrity: ReportIntegrity(documentSHA256: "abc123", runResultDigests: [:])
        )
        let html = String(decoding: HTMLReportExporter.export(doc), as: UTF8.self)
        XCTAssertFalse(html.contains("<script>"), "HTMLReportExporter must escape raw <script> tags")
        XCTAssertTrue(html.contains("&lt;script&gt;"), "HTMLReportExporter must HTML-escape script tags")
    }

    func testM02CustomSurfacesDetailedMode() async throws {
        let env = AppEnvironment()
        XCTAssertEqual(env.dataLoadErrors, [])

        let vm = ModuleWorkspaceViewModel(activeModule: .m02)
        vm.mode = .detailed
        vm.m02UseCustomSurfaces = true
        vm.m02RoofAmbientTempCText = "35.0"
        vm.m02RoofSolarXiText = "1.20"
        vm.m02RoofUValueText = "0.22"
        vm.m02SouthWallAreaM2Text = "18.0"
        vm.m02SouthWallTempCText = "32.0"
        vm.m02SouthWallSolarXiText = "1.15"
        vm.m02FloorUValueText = "0.25"
        vm.m02FloorAmbientTempCText = "10.0"

        // 1. Missing λ in Detailed mode must fail loudly (no silent 0.022 fallback)
        vm.insulationConductivityText = ""
        vm.runCalculation(env: env)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNotNil(vm.inputValidationMessage, "Missing λ must report validation error")

        // 2. Out-of-range south wall area must fail loudly (no silent clamping)
        vm.insulationConductivityText = "0.022"
        vm.m02SouthWallAreaM2Text = "999.0"
        vm.runCalculation(env: env)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNotNil(vm.inputValidationMessage, "Out-of-range south wall area must report validation error")

        // 3. Valid custom surfaces produce a VALID M02 Detailed result end-to-end (zero blockers)
        vm.m02SouthWallAreaM2Text = "18.0"
        vm.runCalculation(env: env)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(vm.inputValidationMessage)
        guard case .m02(let baseRes) = vm.payload else {
            XCTFail("Expected M02 payload for valid custom surfaces")
            return
        }
        XCTAssertTrue(baseRes.isValid, "Expected zero blockers in M02 Detailed mode, got: \(baseRes.blockers)")
        let q1Base = try XCTUnwrap(baseRes.output?.q1Transmission.value(in: .watt))

        // 4. Raising roof & south wall temperatures strictly increases Q1
        vm.m02RoofAmbientTempCText = "45.0"
        vm.m02SouthWallTempCText = "42.0"
        vm.runCalculation(env: env)
        try await Task.sleep(for: .milliseconds(200))
        guard case .m02(let hotRes) = vm.payload else {
            XCTFail("Expected M02 payload for hot custom surfaces")
            return
        }
        XCTAssertTrue(hotRes.isValid, "Unexpected blockers: \(hotRes.blockers)")
        let q1Hot = try XCTUnwrap(hotRes.output?.q1Transmission.value(in: .watt))
        XCTAssertGreaterThan(q1Hot, q1Base)
    }

    func testAllFourCompressorBrandsInSQLiteCatalog() throws {
        let env = AppEnvironment()
        XCTAssertEqual(env.dataLoadErrors, [])
        let manifest = try XCTUnwrap(env.catalogManifest, "Expected bundled catalog_manifest_v1.json")
        let counts = manifest.recordCounts
        XCTAssertGreaterThanOrEqual(counts["ecoline_v1_models"] ?? 0, 136)
        XCTAssertGreaterThanOrEqual(counts["copeland_v1_models"] ?? 0, 1)
        XCTAssertGreaterThanOrEqual(counts["dorin_v1_models"] ?? 0, 30, "Expected verified Dorin H-series models")
        XCTAssertGreaterThanOrEqual(counts["frascold_v1_models"] ?? 0, 2, "Expected verified Frascold Q/S models")
        XCTAssertGreaterThanOrEqual(counts["compressors_unique"] ?? 0, 259, "Expected BITZER + Copeland + Dorin + Frascold models")
        XCTAssertGreaterThanOrEqual(counts["rating_grid_points"] ?? 0, 364, "Expected BITZER + Copeland + Dorin H101CC rating points")
    }
}
#endif
