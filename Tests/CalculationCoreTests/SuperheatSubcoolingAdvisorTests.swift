import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class SuperheatSubcoolingAdvisorTests: XCTestCase {

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    private func satPressure(
        _ refrigerant: Refrigerant,
        tempC: Double,
        reference: TemperatureReference,
        thermo: ThermoProvider
    ) throws -> AbsolutePressure {
        let res = M11RefrigerantPTCalculator().calculate(
            input: M11Input(
                mode: .detailed,
                refrigerant: refrigerant,
                operation: .pressureFromTemperature(
                    temperature: try .celsius(tempC),
                    reference: reference,
                    atmosphericReference: .standardSeaLevel
                )
            ),
            thermo: thermo
        )
        return try XCTUnwrap(res.output?.saturationPoint?.pressureAbs)
    }

    func testR448ANormalAndUnderchargedDiagnostics() throws {
        let thermo = try loadRealCoolProp()
        let pSuc = try satPressure(.R448A, tempC: -10.0, reference: .dewPoint, thermo: thermo)
        let pLiq = try satPressure(.R448A, tempC: 45.0, reference: .bubblePoint, thermo: thermo)

        let advisor = SuperheatSubcoolingAdvisor()

        // Normal: SH = 10 K, SC = 4 K
        let normal = advisor.diagnose(
            input: SuperheatSubcoolingInput(
                refrigerant: .R448A,
                suctionPressure: pSuc,
                suctionLineTemp: try .celsius(0.0),
                liquidPressure: pLiq,
                liquidLineTemp: try .celsius(41.0)
            ),
            thermo: thermo
        )
        XCTAssertTrue(normal.isValid)
        XCTAssertEqual(normal.output?.primaryState, .normal)
        XCTAssertEqual(try XCTUnwrap(normal.output?.superheat.value(in: .kelvinDelta)), 10.0, accuracy: 0.1)
        XCTAssertEqual(try XCTUnwrap(normal.output?.subcooling.value(in: .kelvinDelta)), 4.0, accuracy: 0.1)
        XCTAssertTrue(normal.trace.sources.contains { $0.sourceId == "bitzer-a-501-sh-sc-thresholds" })

        // Undercharged: SH = 20 K (>15 K), SC = 1 K (<2 K)
        let under = advisor.diagnose(
            input: SuperheatSubcoolingInput(
                refrigerant: .R448A,
                suctionPressure: pSuc,
                suctionLineTemp: try .celsius(10.0),
                liquidPressure: pLiq,
                liquidLineTemp: try .celsius(44.0)
            ),
            thermo: thermo
        )
        XCTAssertEqual(under.status, .warning)
        XCTAssertEqual(under.output?.primaryState, .undercharged)
    }

    func testR134aSluggingRiskAndOvercharged() throws {
        let thermo = try loadRealCoolProp()
        let pSuc = try satPressure(.R134a, tempC: 0.0, reference: .dewPoint, thermo: thermo)
        let pLiq = try satPressure(.R134a, tempC: 40.0, reference: .bubblePoint, thermo: thermo)

        let advisor = SuperheatSubcoolingAdvisor()

        // Liquid slugging risk + overcharged: SH = 2 K (<5 K), SC = 12 K (>10 K)
        let res = advisor.diagnose(
            input: SuperheatSubcoolingInput(
                refrigerant: .R134a,
                suctionPressure: pSuc,
                suctionLineTemp: try .celsius(2.0),
                liquidPressure: pLiq,
                liquidLineTemp: try .celsius(28.0)
            ),
            thermo: thermo
        )
        XCTAssertEqual(res.status, .warning)
        XCTAssertTrue(res.output?.findings.contains(.liquidSluggingRisk) == true)
        XCTAssertTrue(res.output?.findings.contains(.overcharged) == true)
        XCTAssertTrue(res.warnings.contains { $0.code == "SHSC_SLUGGING_RISK" })
    }
}
