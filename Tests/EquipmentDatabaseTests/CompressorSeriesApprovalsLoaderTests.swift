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

    func testApprovedBoundsAndOutOfEnvelopeForR410AAndCopelandR134a() throws {
        let loader = try loadApprovals()

        // Inside BITZER ECOLINE R410A verified rating grid bounds
        let ok410 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_R410A",
            refrigerant: .R410A,
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(40.0)
        )
        guard case .approvedVerifiedBounds(let src410, _) = ok410 else {
            return XCTFail("Expected approvedVerifiedBounds for ECOLINE_R410A, got \(ok410)")
        }
        XCTAssertEqual(src410, "bitzer-kp-101-rus")

        // Outside BITZER ECOLINE R410A bounds (-45 / +60)
        let out410 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_R410A",
            refrigerant: .R410A,
            tEvap: try Temperature.celsius(-45.0),
            tCond: try Temperature.celsius(60.0)
        )
        guard case .outOfEnvelope = out410 else {
            return XCTFail("Expected outOfEnvelope for (-45, +60), got \(out410)")
        }

        // Copeland 4MK-35 STREAM_4M R134a verified bounds
        let okCop = loader.check(
            manufacturer: .copeland,
            series: "STREAM_4M",
            refrigerant: .R134a,
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(45.0)
        )
        guard case .approvedVerifiedBounds(let srcCop, _) = okCop else {
            return XCTFail("Expected approvedVerifiedBounds for Copeland STREAM_4M R134a, got \(okCop)")
        }
        XCTAssertEqual(srcCop, "copeland-stream-4mf-4mk-alfaco")
    }

    func testRefrigerantIsolationForR717AndR32() throws {
        let loader = try loadApprovals()
        XCTAssertFalse(loader.hasAnyApprovedSeries(for: .R32))
        XCTAssertTrue(loader.hasAnyApprovedSeries(for: .R717))

        let bad717 = loader.check(
            manufacturer: .bitzer,
            series: "ECOLINE_HFC_HFO",
            refrigerant: .R717,
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(35.0)
        )
        XCTAssertEqual(bad717, .unsupportedRefrigerant)

        let ok717 = loader.check(
            manufacturer: .bitzer,
            series: "NH3_OPEN_WA",
            refrigerant: .R717,
            tEvap: try Temperature.celsius(-10.0),
            tCond: try Temperature.celsius(35.0)
        )
        guard case .approvedEnvelopeUnverified = ok717 else {
            return XCTFail("Expected approvedEnvelopeUnverified for NH3_OPEN_WA R717, got \(ok717)")
        }
    }
}
