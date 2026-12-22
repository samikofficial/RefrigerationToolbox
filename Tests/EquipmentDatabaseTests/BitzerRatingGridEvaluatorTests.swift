import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class BitzerRatingGridEvaluatorTests: XCTestCase {

    private func loadRealEvaluator() throws -> BitzerRatingGridEvaluator {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let gridURL = repoRoot.appendingPathComponent("data/verified/bitzer_r410a_rating_grid.json")
        let data = try Data(contentsOf: gridURL)
        let points = try VerifiedCatalogJSONLoader().loadR410ARatingGrid(from: data)
        return try BitzerRatingGridEvaluator(points: points)
    }

    func testGoldenExactPrintedPointsAndCOP() throws {
        let evaluator = try loadRealEvaluator()
        XCTAssertEqual(evaluator.availableModels.count, 8)

        let p1 = try evaluator.evaluate(
            model: "4FDC-5Y",
            refrigerant: .r410A,
            frequency: try Frequency.hz(50.0),
            evaporatingTemp: try Temperature.celsius(12.5),
            condensingTemp: try Temperature.celsius(30.0)
        )
        XCTAssertEqual(p1.interpolationKind, .exactPoint)
        XCTAssertEqual(p1.coolingCapacity.value(in: .watt), 23_400.0, accuracy: 1e-3)
        XCTAssertEqual(p1.powerInput.value(in: .kilowatt), 3.02, accuracy: 1e-6)
        XCTAssertEqual(p1.cop.rawValue, 23_400.0 / 3_020.0, accuracy: 1e-6)
        XCTAssertEqual(p1.sourceId, "bitzer-kp-101-rus")
        XCTAssertEqual(p1.sourceSha256.count, 64)
        XCTAssertEqual(p1.cornerCitations.count, 1)

        let p2 = try evaluator.evaluate(
            model: "4PDC-15Y",
            refrigerant: .r410A,
            frequency: try Frequency.hz(50.0),
            evaporatingTemp: try Temperature.celsius(-30.0),
            condensingTemp: try Temperature.celsius(40.0)
        )
        XCTAssertEqual(p2.interpolationKind, .exactPoint)
        XCTAssertEqual(p2.coolingCapacity.value(in: .watt), 10_720.0, accuracy: 1e-3)
        XCTAssertEqual(p2.powerInput.value(in: .kilowatt), 6.80, accuracy: 1e-6)
    }

    func testGoldenBilinearMidpointAndEdgeInterpolation() throws {
        let evaluator = try loadRealEvaluator()
        let hz50 = try Frequency.hz(50.0)

        let c00 = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-10.0), condensingTemp: try .celsius(30.0))
        let c10 = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-5.0), condensingTemp: try .celsius(30.0))
        let c01 = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-10.0), condensingTemp: try .celsius(40.0))
        let c11 = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-5.0), condensingTemp: try .celsius(40.0))

        // Bilinear midpoint (-7.5 C, 35.0 C)
        let mid = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-7.5), condensingTemp: try .celsius(35.0))
        let expectedQo = 0.25 * (
            c00.coolingCapacity.value(in: .watt)
            + c10.coolingCapacity.value(in: .watt)
            + c01.coolingCapacity.value(in: .watt)
            + c11.coolingCapacity.value(in: .watt)
        )
        let expectedPe = 0.25 * (
            c00.powerInput.value(in: .watt)
            + c10.powerInput.value(in: .watt)
            + c01.powerInput.value(in: .watt)
            + c11.powerInput.value(in: .watt)
        )
        XCTAssertEqual(mid.interpolationKind, .bilinear)
        XCTAssertEqual(mid.cornerCitations.count, 4)
        XCTAssertEqual(mid.coolingCapacity.value(in: .watt), expectedQo, accuracy: 1e-6)
        XCTAssertEqual(mid.powerInput.value(in: .watt), expectedPe, accuracy: 1e-6)
        XCTAssertEqual(mid.cop.rawValue, expectedQo / expectedPe, accuracy: 1e-6)

        // Monotonicity with evaporatingTemp
        XCTAssertGreaterThan(mid.coolingCapacity.value(in: .watt), c01.coolingCapacity.value(in: .watt))
        XCTAssertLessThan(mid.coolingCapacity.value(in: .watt), c10.coolingCapacity.value(in: .watt))

        // Linear edge on constant To
        let condEdge = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-10.0), condensingTemp: try .celsius(35.0))
        XCTAssertEqual(condEdge.interpolationKind, .linearOnCondEdge)
        XCTAssertEqual(condEdge.cornerCitations.count, 2)

        // Linear edge on constant Tc
        let evapEdge = try evaluator.evaluate(model: "4FDC-5Y", refrigerant: .r410A, frequency: hz50, evaporatingTemp: try .celsius(-7.5), condensingTemp: try .celsius(40.0))
        XCTAssertEqual(evapEdge.interpolationKind, .linearOnEvapEdge)
        XCTAssertEqual(evapEdge.cornerCitations.count, 2)
    }

    func testBoundaryRejectsMissingNotchOutOfBoundsModelRefrigerantAndFrequency() throws {
        let evaluator = try loadRealEvaluator()
        let hz50 = try Frequency.hz(50.0)

        // Missing envelope notch corner (tc=50, to=-30) inside overall rectangle
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "4FDC-5Y",
                refrigerant: .r410A,
                frequency: hz50,
                evaporatingTemp: try .celsius(-27.5),
                condensingTemp: try .celsius(45.0)
            )
        ) { error in
            guard case .envelopeMismatch = error as? EquipmentDatabaseError else {
                return XCTFail("Expected envelopeMismatch for missing corner, got \(error)")
            }
        }

        // Out-of-grid evaporating temperature
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "4FDC-5Y",
                refrigerant: .r410A,
                frequency: hz50,
                evaporatingTemp: try .celsius(-35.0),
                condensingTemp: try .celsius(40.0)
            )
        ) { error in
            guard case .outOfPolynomialBounds = error as? EquipmentDatabaseError else {
                return XCTFail("Expected outOfPolynomialBounds, got \(error)")
            }
        }

        // Out-of-grid condensing temperature
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "4FDC-5Y",
                refrigerant: .r410A,
                frequency: hz50,
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(55.0)
            )
        ) { error in
            guard case .outOfPolynomialBounds = error as? EquipmentDatabaseError else {
                return XCTFail("Expected outOfPolynomialBounds, got \(error)")
            }
        }

        // Unknown model
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "NON-EXISTENT-99Y",
                refrigerant: .r410A,
                frequency: hz50,
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(40.0)
            )
        ) { error in
            guard case .envelopeMismatch = error as? EquipmentDatabaseError else {
                return XCTFail("Expected envelopeMismatch for unknown model, got \(error)")
            }
        }

        // Non-R410A refrigerant (never silently substitute!)
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "4FDC-5Y",
                refrigerant: .r32,
                frequency: hz50,
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(40.0)
            )
        ) { error in
            guard case .envelopeMismatch = error as? EquipmentDatabaseError else {
                return XCTFail("Expected envelopeMismatch for non-R410A refrigerant, got \(error)")
            }
        }

        // Unsupported frequency
        XCTAssertThrowsError(
            try evaluator.evaluate(
                model: "4FDC-5Y",
                refrigerant: .r410A,
                frequency: try Frequency.hz(60.0),
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(40.0)
            )
        ) { error in
            guard case .unsupportedFrequency = error as? EquipmentDatabaseError else {
                return XCTFail("Expected unsupportedFrequency for 60 Hz, got \(error)")
            }
        }
    }
}
