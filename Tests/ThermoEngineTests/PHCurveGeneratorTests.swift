import CoreUnits
import Foundation
import XCTest
@testable import ThermoEngine

final class PHCurveGeneratorTests: XCTestCase {

    private var saturationTableURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ThermoEngineTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    func testGeneratesValidDomeForAllNineRefrigerants() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        XCTAssertEqual(Refrigerant.allCases.count, 9)

        var r448aMaxLiqH: Double?
        var r449aMaxLiqH: Double?

        for ref in Refrigerant.allCases {
            let dome = try PHCurveGenerator.generateDome(refrigerant: ref, thermo: thermo, sampleCount: 30)
            XCTAssertEqual(dome.refrigerant, ref)
            XCTAssertEqual(dome.liquidLine.count, 30)
            XCTAssertEqual(dome.vaporLine.count, 30)
            XCTAssertTrue(dome.backendId.contains("CoolPropTabulated"))

            for i in 0..<dome.liquidLine.count {
                let liq = dome.liquidLine[i]
                let vap = dome.vaporLine[i]
                // Strict enthalpy ordering: h_vap > h_liq at every subcritical saturation pressure
                XCTAssertGreaterThan(vap.enthalpy.value(in: .joulePerKg), liq.enthalpy.value(in: .joulePerKg), "\(ref.rawValue) h_vap > h_liq at idx \(i)")
                if i > 0 {
                    // Strictly monotonic increasing pressure along the dome
                    XCTAssertGreaterThan(liq.pressure.value(in: .pascal), dome.liquidLine[i - 1].pressure.value(in: .pascal))
                    XCTAssertGreaterThan(vap.pressure.value(in: .pascal), dome.vaporLine[i - 1].pressure.value(in: .pascal))
                }
            }

            if ref == .R448A { r448aMaxLiqH = dome.liquidLine.last?.enthalpy.value(in: .joulePerKg) }
            if ref == .R449A { r449aMaxLiqH = dome.liquidLine.last?.enthalpy.value(in: .joulePerKg) }
        }

        // No hidden refrigerant substitution between R448A and R449A
        XCTAssertNotEqual(try XCTUnwrap(r448aMaxLiqH), try XCTUnwrap(r449aMaxLiqH))
    }

    func testRejectsSampleCountBelowTwo() throws {
        let thermo = try TabulatedCoolPropBackend(fileURL: saturationTableURL)
        XCTAssertThrowsError(try PHCurveGenerator.generateDome(refrigerant: .R134a, thermo: thermo, sampleCount: 1)) { error in
            guard case ThermoError.invalidSolverConfiguration = error else {
                return XCTFail("Expected invalidSolverConfiguration, got \(error)")
            }
        }
    }
}
