import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class CompressorSeriesApprovalsLoaderTests: XCTestCase {
    private func loadApprovals() throws -> CompressorSeriesApprovalsLoader {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/compressor_series_approvals_v1.json")
        return try CompressorSeriesApprovalsLoader(fileURL: url)
    }

    func testApprovedBandsAndOutOfEnvelopeCorners() throws {
        let loader = try loadApprovals()

        // Inside BITZER ECOLINE R410A verified bands
        let ok410 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_R410A",
            refrigerantCode: "R410A",
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(40.0)
        )
        guard case .approvedVerifiedBounds(let src410, _) = ok410 else {
            return XCTFail("Expected approvedVerifiedBounds for ECOLINE_R410A, got \(ok410)")
        }
        XCTAssertEqual(src410, "bitzer-kp-101-rus")

        // Out-of-envelope corner (-30, 50) on ECOLINE_R410A (at -30°C max tc is 40°C!)
        let corner410 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_R410A",
            refrigerantCode: "R410A",
            tEvap: try Temperature.celsius(-30.0),
            tCond: try Temperature.celsius(50.0)
        )
        guard case .outOfEnvelope = corner410 else {
            return XCTFail("Expected outOfEnvelope for ECOLINE_R410A (-30, 50), got \(corner410)")
        }

        // Inside Copeland 4MK-35 STREAM_4M R134a verified bands
        let okCop = loader.check(
            manufacturer: .copeland,
            series: "STREAM_4M",
            refrigerantCode: "R134a",
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(45.0)
        )
        guard case .approvedVerifiedBounds(let srcCop, _) = okCop else {
            return XCTFail("Expected approvedVerifiedBounds for Copeland STREAM_4M R134a, got \(okCop)")
        }
        XCTAssertEqual(srcCop, "copeland-stream-4mf-4mk-alfaco")

        // Out-of-envelope corner (-20, 80) on STREAM_4M (at -20°C max tc is 55°C!)
        let cornerCop = loader.check(
            manufacturer: .copeland,
            series: "STREAM_4M",
            refrigerantCode: "R134a",
            tEvap: try Temperature.celsius(-20.0),
            tCond: try Temperature.celsius(80.0)
        )
        guard case .outOfEnvelope = cornerCop else {
            return XCTFail("Expected outOfEnvelope for STREAM_4M (-20, 80), got \(cornerCop)")
        }
    }

    func testRefrigerantIsolationForR717AndR32() throws {
        let loader = try loadApprovals()
        XCTAssertFalse(loader.hasAnyApprovedSeries(for: "R32"))
        XCTAssertTrue(loader.hasAnyApprovedSeries(for: "R717"))

        let bad717 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_HFC_HFO",
            refrigerantCode: "R717",
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(35.0)
        )
        XCTAssertEqual(bad717, .unsupportedRefrigerant)

        let ok717 = loader.check(
            manufacturer: .bitzer,
            series: "NH3_OPEN_WA",
            refrigerantCode: "R717",
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(35.0)
        )
        guard case .approvedEnvelopeUnverified = ok717 else {
            return XCTFail("Expected approvedEnvelopeUnverified for NH3_OPEN_WA R717, got \(ok717)")
        }
    }
}
