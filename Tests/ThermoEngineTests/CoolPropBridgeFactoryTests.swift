import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class CoolPropBridgeFactoryTests: XCTestCase {

    private func verifiedSaturationTableURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    func testClosedNineRefrigerantHEOSFluidNameMapping() {
        let expected: [(Refrigerant, String, Bool)] = [
            (.R404A, "R404A.mix", true),
            (.R134a, "R134a", false),
            (.R507,  "R507A.mix", true),
            (.R448A, "R448A.mix", true),
            (.R449A, "R449A.mix", true),
            (.R32,   "R32", false),
            (.R410A, "R410A.mix", true),
            (.R290,  "R290", false),
            (.R717,  "R717", false)
        ]
        XCTAssertEqual(expected.count, Refrigerant.allCases.count)
        for (ref, fluidName, isMix) in expected {
            XCTAssertEqual(ref.coolPropHEOSFluidName, fluidName)
            XCTAssertEqual(ref.isCoolPropMixture, isMix)
            XCTAssertEqual(Refrigerant.fromCoolPropFluidName(fluidName), ref)
        }
        // Zero hidden substitution for unsupported fluids
        XCTAssertNil(Refrigerant.fromCoolPropFluidName("R744"))
        XCTAssertNil(Refrigerant.fromCoolPropFluidName("R515B"))
        XCTAssertNotEqual(Refrigerant.R448A.coolPropHEOSFluidName, Refrigerant.R449A.coolPropHEOSFluidName)
        XCTAssertNotEqual(Refrigerant.R404A.coolPropHEOSFluidName, Refrigerant.R507.coolPropHEOSFluidName)
    }

    func testFactorySelectsTabulatedPlanBAndExposesProvenanceIdentifier() throws {
        let url = verifiedSaturationTableURL()
        let selection = CoolPropBridgeFactory.makeProvider(
            tabulatedJSONURL: url,
            preferNativeIfAvailable: false
        )
        guard case .tabulatedPlanB(let version) = selection.kind else {
            return XCTFail("Expected .tabulatedPlanB, got \(selection.kind)")
        }
        XCTAssertTrue(version.contains("CoolPropTabulated"))
        XCTAssertEqual(selection.backendIdentifier, version)

        // Verify live saturation query works with real CoolProp table
        let pair = try selection.provider.saturationPressures(
            refrigerant: .R134a,
            at: try Temperature.celsius(0.0),
            reference: .dewPoint
        )
        XCTAssertEqual(pair.pressure.value(in: .bar), 2.928, accuracy: 0.01)
    }

    func testFactoryReturnsUnavailableOnMissingURLOrMissingFile() throws {
        let noURL = CoolPropBridgeFactory.makeProvider(
            tabulatedJSONURL: nil,
            preferNativeIfAvailable: false
        )
        guard case .unavailable = noURL.kind else {
            return XCTFail("Expected .unavailable when no URL provided, got \(noURL.kind)")
        }
        XCTAssertEqual(noURL.backendIdentifier, "unavailable")
        XCTAssertThrowsError(try noURL.provider.limits(for: .R134a))

        let badURL = URL(fileURLWithPath: "/nonexistent/thermo_saturation_tables_v1.json")
        let missingFile = CoolPropBridgeFactory.makeProvider(
            tabulatedJSONURL: badURL,
            preferNativeIfAvailable: false
        )
        guard case .unavailable(let reason) = missingFile.kind else {
            return XCTFail("Expected .unavailable when file missing, got \(missingFile.kind)")
        }
        XCTAssertTrue(reason.contains("thermo_saturation_tables_v1.json"))
        XCTAssertThrowsError(try missingFile.provider.limits(for: .R448A))
    }
}
