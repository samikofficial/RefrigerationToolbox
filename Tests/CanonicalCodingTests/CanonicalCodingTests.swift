import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import XCTest

final class CanonicalCodingTests: XCTestCase {
    func testNISTSHA256Vectors() {
        XCTAssertEqual(
            PureSHA256.hex(of: Data()),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        )
        XCTAssertEqual(
            PureSHA256.hex(of: Data("abc".utf8)),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
        XCTAssertEqual(
            PureSHA256.hex(of: Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )
    }

    func testCanonicalJSONSortingNegativeZeroAndSlash() throws {
        struct Sample: Encodable {
            let z: String
            let a: Double
            let nested: Nested
            struct Nested: Encodable {
                let second: Int
                let first: Bool
            }
        }
        let sample = Sample(
            z: "path/to/file",
            a: -0.0,
            nested: .init(second: 2, first: true)
        )
        let encoded = try String(decoding: CanonicalJSON.encode(sample), as: UTF8.self)
        XCTAssertEqual(
            encoded,
            #"{"a":0.0,"nested":{"first":true,"second":2},"z":"path/to/file"}"#
        )
    }

    func testNonFiniteNumberThrows() {
        struct Bad: Encodable { let value: Double }
        XCTAssertThrowsError(try CanonicalJSON.encode(Bad(value: .nan))) { error in
            guard case .nonFiniteNumber(let v) = error as? CanonicalEncodingError else {
                XCTFail("Expected nonFiniteNumber, got \(error)")
                return
            }
            XCTAssertTrue(v.isNaN)
        }
        XCTAssertThrowsError(try CanonicalJSON.encode(Bad(value: .infinity))) { error in
            XCTAssertEqual(error as? CanonicalEncodingError, .nonFiniteNumber(.infinity))
        }
    }

    func testResultDigestPolicyIgnoresTraceIdAndTimestamp() throws {
        let trace1 = CalculationTrace(
            traceId: UUID(),
            moduleId: .m02,
            mode: .fast,
            timestamp: Date(timeIntervalSince1970: 1_000)
        )
        let trace2 = CalculationTrace(
            traceId: UUID(),
            moduleId: .m02,
            mode: .fast,
            timestamp: Date(timeIntervalSince1970: 9_999)
        )
        let r1 = CalculationResult(output: "ok", status: .valid, warnings: [], blockers: [], trace: trace1)
        let r2 = CalculationResult(output: "ok", status: .valid, warnings: [], blockers: [], trace: trace2)

        let d1 = try CanonicalJSON.digest(r1, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        let d2 = try CanonicalJSON.digest(r2, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        XCTAssertEqual(d1, d2)
        XCTAssertEqual(d1.count, 64)

        let rawBytes = try CanonicalJSON.encode(r1)
        let dFromRaw = try CanonicalJSON.digest(jsonData: rawBytes, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        XCTAssertEqual(dFromRaw, d1)
    }
}
