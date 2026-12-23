import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class PipeSizingAdvisorTests: XCTestCase {

    private var saturationTableURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CalculationCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    private func makeR448ACycle(coolingKW: Double, thermo: TabulatedCoolPropBackend) throws -> M01CycleOutput {
        let res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(42.0), reference: .dewPoint),
                usefulSuperheat: try .kelvinDelta(7.0),
                subcooling: try .kelvinDelta(3.0),
                targetCoolingCapacity: try .kW(coolingKW)
            ),
            thermo: thermo
        )
        return try XCTUnwrap(res.output)
    }

    func testAutoSelectsStandardACRCopperSizesForR448ASuctionAndLiquid() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        let cycle = try makeR448ACycle(coolingKW: 12.0, thermo: thermo)
        let mDot = try XCTUnwrap(cycle.massFlow)

        let suctionRes = PipeSizingAdvisor.recommendStandardCopperPipe(
            request: PipeSizingRequest(
                mode: .fast,
                refrigerant: .R448A,
                role: .suction,
                massFlow: mDot,
                suctionState: cycle.compressorSuctionState,
                dischargeState: cycle.actualDischargeState,
                liquidState: cycle.condenserOutletState,
                straightLength: try Length(value: 10.0, unit: .meter),
                verticalLift: try Length(value: 1.5, unit: .meter),
                minLoadRatio: try Percentage(percent: 50.0),
                maxSatTempDrop: try TemperatureDelta.kelvinDelta(2.0)
            ),
            thermo: thermo
        )
        XCTAssertTrue(suctionRes.isValid, "Blockers: \(suctionRes.blockers.map(\.message).joined(separator: "; "))")
        let suctionOut = try XCTUnwrap(suctionRes.output)
        XCTAssertEqual(suctionOut.recommendedSize.sourceCitation.sourceId, "en-12735-1")
        XCTAssertTrue(suctionOut.recommendedEvaluation.isCompliant)
        XCTAssertEqual(suctionOut.allEvaluations.count, StandardCopperPipeSize.standardACRSizes.count)

        let liquidRes = PipeSizingAdvisor.recommendStandardCopperPipe(
            request: PipeSizingRequest(
                mode: .fast,
                refrigerant: .R448A,
                role: .liquid,
                massFlow: mDot,
                suctionState: cycle.compressorSuctionState,
                dischargeState: cycle.actualDischargeState,
                liquidState: cycle.condenserOutletState,
                straightLength: try Length(value: 10.0, unit: .meter),
                verticalLift: try Length(value: 2.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertTrue(liquidRes.isValid)
        let liquidOut = try XCTUnwrap(liquidRes.output)
        // Liquid line ID must be strictly smaller than suction line ID for the same mass flow
        XCTAssertLessThan(
            liquidOut.recommendedSize.innerDiameter.value(in: .millimeter),
            suctionOut.recommendedSize.innerDiameter.value(in: .millimeter)
        )
    }

    func testRejectsR717CopperAndExcessiveFlow() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)

        // R717 ammonia cycle -> copper ACR piping MUST be blocked
        let r717Cycle = try XCTUnwrap(
            M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: .R717,
                    evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(40.0), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(5.0),
                    subcooling: try .kelvinDelta(2.0),
                    targetCoolingCapacity: try .kW(10.0)
                ),
                thermo: thermo
            ).output
        )
        let r717Res = PipeSizingAdvisor.recommendStandardCopperPipe(
            request: PipeSizingRequest(
                refrigerant: .R717,
                role: .suction,
                massFlow: try XCTUnwrap(r717Cycle.massFlow),
                suctionState: r717Cycle.compressorSuctionState,
                dischargeState: r717Cycle.actualDischargeState,
                liquidState: r717Cycle.condenserOutletState,
                straightLength: try Length(value: 10.0, unit: .meter),
                verticalLift: try Length(value: 0.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertEqual(r717Res.status, .blocked)
        XCTAssertNil(r717Res.output)
        XCTAssertTrue(r717Res.blockers.contains { $0.code == "M05_R717_COPPER_PROHIBITED" })

        // Excessive flow (50 kg/s) -> no compliant standard ACR size up to 3 1/8"
        let r448Cycle = try makeR448ACycle(coolingKW: 12.0, thermo: thermo)
        let hugeRes = PipeSizingAdvisor.recommendStandardCopperPipe(
            request: PipeSizingRequest(
                refrigerant: .R448A,
                role: .suction,
                massFlow: try MassFlow.kgPerSecond(50.0),
                suctionState: r448Cycle.compressorSuctionState,
                dischargeState: r448Cycle.actualDischargeState,
                liquidState: r448Cycle.condenserOutletState,
                straightLength: try Length(value: 20.0, unit: .meter),
                verticalLift: try Length(value: 0.0, unit: .meter)
            ),
            thermo: thermo
        )
        XCTAssertEqual(hugeRes.status, .blocked)
        XCTAssertNil(hugeRes.output)
        XCTAssertTrue(hugeRes.blockers.contains { $0.code == "PIPE_NO_COMPLIANT_ACR_SIZE" })
    }
}
