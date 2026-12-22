import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class M03BitzerRealGridTests: XCTestCase {

    private var verifiedDirURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CalculationCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadRealEvaluator() throws -> BitzerRatingGridEvaluator {
        let bundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDirURL)
        return try BitzerRatingGridEvaluator(points: bundle.r410aRatingGrid)
    }

    func testRanksRealBitzerR410ACandidatesAndParallelUnits() throws {
        let evaluator = try loadRealEvaluator()

        // Single unit selection at interior point (To = -10 °C, Tc = 35 °C) requiring >= 10 kW
        let reqSingle = M03BitzerGridRequest(
            mode: .fast,
            refrigerant: .r410A,
            evaporatingTemp: try .celsius(-10.0),
            condensingTemp: try .celsius(35.0),
            supplyFrequency: try .hz(50.0),
            requiredCapacity: try .kW(10.0),
            parallelCount: 1
        )
        let res = M03BitzerGridAdapter.select(request: reqSingle, evaluator: evaluator)
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertFalse(out.accepted.isEmpty)

        // Verify COP descending order & provenance
        for i in 1..<out.accepted.count {
            XCTAssertGreaterThanOrEqual(out.accepted[i - 1].cop.rawValue, out.accepted[i].cop.rawValue - 1e-6)
        }
        let best = out.accepted[0]
        XCTAssertGreaterThanOrEqual(best.totalCoolingCapacity.value(in: .kilowatt), 10.0)
        XCTAssertEqual(best.ratingProvenance.sourceId, "bitzer-kp-101-rus")
        XCTAssertFalse(best.ratingProvenance.cornerCitations.isEmpty)
        XCTAssertEqual(best.ratingProvenance.sourceSha256.count, 64)

        // Parallel x2 doubles capacity and preserves COP
        let reqParallel = M03BitzerGridRequest(
            mode: .fast,
            refrigerant: .r410A,
            evaporatingTemp: try .celsius(-10.0),
            condensingTemp: try .celsius(35.0),
            supplyFrequency: try .hz(50.0),
            requiredCapacity: nil,
            parallelCount: 2,
            candidateModels: [best.model]
        )
        let resPar = M03BitzerGridAdapter.select(request: reqParallel, evaluator: evaluator)
        XCTAssertTrue(resPar.isValid)
        let parBest = try XCTUnwrap(resPar.output?.accepted.first)
        XCTAssertEqual(parBest.totalCoolingCapacity.value(in: .watt), best.singleCoolingCapacity.value(in: .watt) * 2.0, accuracy: 1e-3)
        XCTAssertEqual(parBest.cop.rawValue, best.cop.rawValue, accuracy: 1e-6)
    }

    func testRejectsOutOfGridBoundsNonR410AAndMissingNotch() throws {
        let evaluator = try loadRealEvaluator()

        // Non-R410A -> blocked (zero silent substitution)
        let wrongRefRes = M03BitzerGridAdapter.select(
            request: M03BitzerGridRequest(
                refrigerant: .r404A,
                evaporatingTemp: try .celsius(-10.0),
                condensingTemp: try .celsius(40.0),
                supplyFrequency: try .hz(50.0)
            ),
            evaluator: evaluator
        )
        XCTAssertEqual(wrongRefRes.status, .blocked)
        XCTAssertNil(wrongRefRes.output)
        XCTAssertTrue(wrongRefRes.blockers.contains { $0.code == "M03_GRID_UNSUPPORTED_REFRIGERANT" })

        // Out-of-grid To = -40 °C -> blocked (zero extrapolation)
        let outBoundsRes = M03BitzerGridAdapter.select(
            request: M03BitzerGridRequest(
                refrigerant: .r410A,
                evaporatingTemp: try .celsius(-40.0),
                condensingTemp: try .celsius(40.0),
                supplyFrequency: try .hz(50.0)
            ),
            evaluator: evaluator
        )
        XCTAssertEqual(outBoundsRes.status, .blocked)
        XCTAssertNil(outBoundsRes.output)
        XCTAssertTrue(outBoundsRes.blockers.contains { $0.code == "M03_NO_VALID_BITZER_CANDIDATE" })

        // Missing envelope notch corner on 4FDC-5Y (-27.5 °C, 45.0 °C) -> rejected
        let notchRes = M03BitzerGridAdapter.select(
            request: M03BitzerGridRequest(
                refrigerant: .r410A,
                evaporatingTemp: try .celsius(-27.5),
                condensingTemp: try .celsius(45.0),
                supplyFrequency: try .hz(50.0),
                candidateModels: ["4FDC-5Y"]
            ),
            evaluator: evaluator
        )
        XCTAssertEqual(notchRes.status, .blocked)
        XCTAssertNil(notchRes.output)
    }
}
