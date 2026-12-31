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
}
#endif
