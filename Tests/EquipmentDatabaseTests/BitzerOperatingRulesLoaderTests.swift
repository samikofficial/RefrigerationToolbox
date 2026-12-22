import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class BitzerOperatingRulesLoaderTests: XCTestCase {

    private var rulesURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // EquipmentDatabaseTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified/bitzer_operating_rules.json")
    }

    func testLoadsRealRulesWithAllFourSources() throws {
        let loader = try BitzerOperatingRulesLoader(fileURL: rulesURL)
        XCTAssertEqual(loader.sourcesByID.count, 4)
        XCTAssertEqual(loader.frequencyInverterRules.count, 6)
        XCTAssertEqual(loader.capacityControlRules.count, 5)
        XCTAssertEqual(loader.oilSelectionRules.count, 16)
    }

    func testVFDValidationRespectsRealBoundsAndMechanicalUnloadingConflict() throws {
        let loader = try BitzerOperatingRulesLoader(fileURL: rulesURL)

        // HS.53..HS.85: 20..75 Hz -> 50 Hz OK, 15 Hz blocked, 80 Hz blocked
        let okHS = try loader.validateVFDAndCapacityControl(series: "HS.53", frequency: try .hz(50.0))
        XCTAssertTrue(okHS.isPermitted)
        XCTAssertEqual(okHS.matchedRule.sourceId, "bitzer-sp-100")
        XCTAssertNotNil(okHS.sourceSha256)

        let lowHS = try loader.validateVFDAndCapacityControl(series: "HS.53", frequency: try .hz(15.0))
        XCTAssertFalse(lowHS.isPermitted)
        XCTAssertFalse(lowHS.blockers.isEmpty)

        let highHS = try loader.validateVFDAndCapacityControl(series: "HS.53", frequency: try .hz(80.0))
        XCTAssertFalse(highHS.isPermitted)

        // CSW + simultaneous mechanical CR unloading -> blocked
        let conflict = try loader.validateVFDAndCapacityControl(
            series: "CSW65",
            frequency: try .hz(45.0),
            hasMechanicalUnloading: true
        )
        XCTAssertFalse(conflict.isPermitted)
        XCTAssertTrue(conflict.hasMechanicalUnloadingConflict)

        // Unknown series -> throws envelopeMismatch (zero invented rules)
        XCTAssertThrowsError(
            try loader.validateVFDAndCapacityControl(series: "UNKNOWN_XYZ", frequency: try .hz(50.0))
        ) { error in
            guard case EquipmentDatabaseError.envelopeMismatch = error else {
                return XCTFail("Expected envelopeMismatch, got \(error)")
            }
        }
    }

    func testOilRecommendationsMatchPDFRulesAndRejectUnknownSeries() throws {
        let loader = try BitzerOperatingRulesLoader(fileURL: rulesURL)

        // ECOLINE R134a: <= 70 °C -> BSE32; > 70 °C -> BSE55
        let ecoStd = try loader.recommendOil(series: "ECOLINE", refrigerant: .r134a, condensingTemp: try .celsius(55.0))
        XCTAssertEqual(ecoStd.recommendedOil, "BSE32")
        XCTAssertEqual(ecoStd.sourceId, "bitzer-kp-180")

        let ecoHot = try loader.recommendOil(series: "ECOLINE", refrigerant: .r134a, condensingTemp: try .celsius(75.0))
        XCTAssertEqual(ecoHot.recommendedOil, "BSE55")

        // HS with R404A -> BSE170; HS with R290 -> SHC228
        let hsR404 = try loader.recommendOil(series: "HSK5343-30", refrigerant: .r404A)
        XCTAssertEqual(hsR404.recommendedOil, "BSE170")
        XCTAssertEqual(hsR404.sourceId, "bitzer-sp-100")

        let hsR290 = try loader.recommendOil(series: "HSK5343-30", refrigerant: .r290)
        XCTAssertEqual(hsR290.recommendedOil, "SHC228")

        // ECOLINE PRO R290 -> BSG68K (alt SHC226E)
        let proR290 = try loader.recommendOil(series: "ECOLINE PRO", refrigerant: .r290)
        XCTAssertEqual(proR290.recommendedOil, "BSG68K")
        XCTAssertEqual(proR290.alternativeOil, "SHC226E")

        // Unknown series -> throws envelopeMismatch (zero invented fallback)
        XCTAssertThrowsError(try loader.recommendOil(series: "UNKNOWN_BRAND", refrigerant: .r404A))
    }
}
