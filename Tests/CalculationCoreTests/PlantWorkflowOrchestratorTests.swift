import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine
import XCTest

final class PlantWorkflowOrchestratorTests: XCTestCase {

    private func verifiedDir() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    func testR448AColdStoreWorkflowEndToEndRealData() throws {
        let dir = verifiedDir()
        let thermo = try TabulatedCoolPropBackend(fileURL: dir.appendingPathComponent("thermo_saturation_tables_v1.json"))
        let orchestrator = PlantWorkflowOrchestrator()

        let request = PlantWorkflowRequest(
            mode: .fast,
            projectId: "wf-r448a-01",
            projectName: "R448A Cold Store Workflow",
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

        let res = orchestrator.execute(request: request, thermo: thermo)
        XCTAssertTrue(res.isValid, "Workflow failed at \(String(describing: res.blockedStage)): \(res.blockers)")
        XCTAssertNil(res.blockedStage)
        XCTAssertNotNil(res.m01Cycle?.output?.condenserHeatRejection)
        XCTAssertNotNil(res.m04Condenser?.output)
        XCTAssertNotNil(res.m08Charge?.output?.charge?.totalCharge)
        XCTAssertNotNil(res.m06Vessels?.output?.requiredReceiverVolume)
        XCTAssertNotNil(res.m10Composition?.output)
    }

    func testR410ABitzerChillerElectricalWorkflowAndUpstreamBlocker() throws {
        let dir = verifiedDir()
        let thermo = try TabulatedCoolPropBackend(fileURL: dir.appendingPathComponent("thermo_saturation_tables_v1.json"))
        let gridPoints = try VerifiedCatalogJSONLoader().loadR410ARatingGrid(
            from: try Data(contentsOf: dir.appendingPathComponent("bitzer_r410a_rating_grid.json"))
        )
        let evaluator = try BitzerRatingGridEvaluator(points: gridPoints)
        let bundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: dir)
        let kes = try XCTUnwrap(bundle.ecolineV1Compressors.first { $0.model == "2KES-05Y" })
        let pue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: dir.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        let fluids = try SecondaryFluidCatalogLoader(
            jsonData: try Data(contentsOf: dir.appendingPathComponent("secondary_fluids_coolprop_v1.json"))
        )
        let waterPoint = try fluids.evaluate(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            temperature: try .celsius(10.0)
        )
        let waterInput = M15SecondaryFluidInput(
            inletTemp: try .celsius(12.0),
            outletTemp: try .celsius(7.0),
            verifiedProperties: M15VerifiedSecondaryFluidPoint(
                fluidKind: .water,
                concentration: try Percentage(percent: 0.0),
                density: waterPoint.density,
                specificHeatCapacity: waterPoint.specificHeatCapacity,
                dynamicViscosity: waterPoint.dynamicViscosity,
                thermalConductivity: waterPoint.thermalConductivity,
                freezeTemp: waterPoint.freezeTemp,
                minValidTemp: try .celsius(1.0),
                maxValidTemp: try .celsius(30.0),
                sourceCitation: SourceCitation(sourceId: waterPoint.provenance.sourceId, documentCode: "CoolProp 8.1.0 INCOMP Water")
            )
        )

        let orchestrator = PlantWorkflowOrchestrator()

        // Valid R410A chiller + BITZER grid + M13 electrical workflow
        let okRes = orchestrator.execute(
            request: PlantWorkflowRequest(
                mode: .fast,
                projectId: "wf-r410a-01",
                projectName: "R410A Chiller Workflow",
                refrigerant: .R410A,
                evaporatingTemp: try .celsius(6.0),
                condensingTemp: try .celsius(40.0),
                tempReference: .dewPoint,
                usefulSuperheat: try TemperatureDelta.kelvinDelta(5.0),
                subcooling: try TemperatureDelta.kelvinDelta(2.0),
                fallbackCoolingCapacity: try ThermalPower.kW(12.0),
                bitzerGridEvaluator: evaluator,
                bitzerGridSupplyFrequency: try Frequency.hz(50.0),
                electricalCompressor: kes,
                pue7Dataset: pue7,
                electricalNominalVoltage: try Voltage.volts(400.0),
                electricalGridVoltage: try Voltage.volts(400.0),
                electricalFrequency: try Frequency.hz(50.0),
                electricalPowerFactor: try PowerFactor(rawValue: 0.85),
                electricalCableLength: try Length.meter(20.0),
                chillerSecondaryFluid: waterInput,
                chillerHydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 30.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertTrue(okRes.isValid, "R410A workflow failed at \(String(describing: okRes.blockedStage)): \(okRes.blockers)")
        XCTAssertNotNil(okRes.m03BitzerGrid?.output)
        XCTAssertNotNil(okRes.m13Electrical?.output)
        XCTAssertNotNil(okRes.m15Chiller?.output)
        XCTAssertNotNil(okRes.m10Composition?.output)

        // Upstream blocker propagation: M01 condensingTemp < evaporatingTemp => halts at .m01, all downstream nil!
        let blockedRes = orchestrator.execute(
            request: PlantWorkflowRequest(
                mode: .fast,
                projectId: "wf-blocked",
                projectName: "Blocked Workflow",
                refrigerant: .R410A,
                evaporatingTemp: try .celsius(45.0),
                condensingTemp: try .celsius(10.0),
                tempReference: .dewPoint,
                usefulSuperheat: try TemperatureDelta.kelvinDelta(5.0),
                subcooling: try TemperatureDelta.kelvinDelta(2.0),
                fallbackCoolingCapacity: try ThermalPower.kW(12.0),
                bitzerGridEvaluator: evaluator,
                bitzerGridSupplyFrequency: try Frequency.hz(50.0)
            ),
            thermo: thermo
        )
        XCTAssertEqual(blockedRes.status, .blocked)
        XCTAssertEqual(blockedRes.blockedStage, .m01)
        XCTAssertNil(blockedRes.m03BitzerGrid)
        XCTAssertNil(blockedRes.m10Composition)
    }
}
