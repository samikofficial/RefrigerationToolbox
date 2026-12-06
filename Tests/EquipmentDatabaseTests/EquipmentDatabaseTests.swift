import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class EquipmentDatabaseTests: XCTestCase {
    // MARK: - Schema & Provenance

    func testSchemaDDLContainsAllCoreTablesAndConstraints() {
        let ddl = EquipmentDatabaseSchema.ddl
        XCTAssertTrue(ddl.contains("PRAGMA foreign_keys = ON;"))
        for table in [
            "CREATE TABLE data_sources",
            "CREATE TABLE compressors",
            "CREATE TABLE en12900_polynomials",
            "CREATE TABLE operating_envelopes",
            "CREATE TABLE envelope_zones",
            "CREATE TABLE envelope_vertices"
        ] {
            XCTAssertTrue(ddl.contains(table), "Missing \(table) in DDL")
        }
        XCTAssertTrue(ddl.contains("length(sha256) = 64"))
        XCTAssertTrue(ddl.contains("poly_t_evap_min_c < poly_t_evap_max_c"))
    }

    func testDataSourceRecordRejectsInvalidSHA256() {
        XCTAssertThrowsError(
            try DataSourceRecord(
                sourceId: "src1",
                title: "Test",
                publisher: "BITZER",
                documentCode: "KP-180",
                version: "1.0",
                publishedDate: "2024-01-01",
                retrievedDate: "2026-12-06",
                sha256: "deadbeef",
                verificationStatus: .verified
            )
        )
    }

    // MARK: - PolynomialEvaluator

    func testPolynomialEvaluatorEN12900AndZeroExtrapolation() throws {
        // Synthetic test polynomial: Y = 10000 + 200*To - 50*Tc + 2*To^2
        let coeffs = try PolynomialCoefficients(
            c1: 10_000, c2: 200, c3: -50, c4: 2, c5: 0,
            c6: 0, c7: 0, c8: 0, c9: 0, c10: 0
        )
        let poly = try PolynomialRecord(
            polynomialId: "poly-test-en",
            compressorId: "comp-1",
            refrigerant: .r134a,
            nominalFrequency: try Frequency(value: 50, unit: .hertz),
            ratingStandard: .en12900,
            ratingConditionCode: "EN12900_TSG20C_SC0K",
            refTempType: .dewPoint,
            polyTempUnit: .celsius,
            polyOutputUnit: .watt,
            suctionCondition: .suctionGasTemperature(try Temperature.celsius(20)),
            ratingSubcooling: try TemperatureDelta.kelvinDelta(0),
            metricType: .coolingCapacity,
            coefficients: coeffs,
            tEvapMin: try Temperature.celsius(-20),
            tEvapMax: try Temperature.celsius(15),
            tCondMin: try Temperature.celsius(20),
            tCondMax: try Temperature.celsius(65),
            sourceId: "src1"
        )

        // At To = -10 °C, Tc = 45 °C: 10000 - 2000 - 2250 + 200 = 5950 W
        let out = try PolynomialEvaluator.evaluate(
            poly,
            tEvap: try Temperature.celsius(-10),
            tCond: try Temperature.celsius(45),
            frequency: try Frequency(value: 50, unit: .hertz)
        )
        guard case let .coolingCapacity(q0) = out else {
            return XCTFail("Expected coolingCapacity")
        }
        XCTAssertEqual(q0.value(in: .watt), 5950.0, accuracy: 1e-9)

        // Exact boundary inclusion
        _ = try PolynomialEvaluator.evaluate(
            poly,
            tEvap: try Temperature.celsius(-20),
            tCond: try Temperature.celsius(65)
        )

        // Zero extrapolation: 0.1 K outside bounds must throw
        XCTAssertThrowsError(
            try PolynomialEvaluator.evaluate(
                poly,
                tEvap: try Temperature.celsius(-20.1),
                tCond: try Temperature.celsius(45)
            )
        )
        XCTAssertThrowsError(
            try PolynomialEvaluator.evaluate(
                poly,
                tEvap: try Temperature.celsius(-10),
                tCond: try Temperature.celsius(65.1)
            )
        )
        // Wrong frequency must throw
        XCTAssertThrowsError(
            try PolynomialEvaluator.evaluate(
                poly,
                tEvap: try Temperature.celsius(-10),
                tCond: try Temperature.celsius(45),
                frequency: try Frequency(value: 60, unit: .hertz)
            )
        )
    }

    func testPolynomialEvaluatorAHRI540FahrenheitAndBtuConversion() throws {
        // Constant 10,000 BTU_IT/h + 0 * F terms
        let coeffs = try PolynomialCoefficients(
            c1: 10_000, c2: 0, c3: 0, c4: 0, c5: 0,
            c6: 0, c7: 0, c8: 0, c9: 0, c10: 0
        )
        let poly = try PolynomialRecord(
            polynomialId: "poly-test-ahri",
            compressorId: "comp-1",
            refrigerant: .r448A,
            nominalFrequency: try Frequency(value: 60, unit: .hertz),
            ratingStandard: .ahri540,
            ratingConditionCode: "AHRI540_RGT65F",
            refTempType: .midpoint,
            polyTempUnit: .fahrenheit,
            polyOutputUnit: .btuPerHour,
            suctionCondition: .suctionGasTemperature(try Temperature.fahrenheit(65)),
            ratingSubcooling: try TemperatureDelta.kelvinDelta(0),
            metricType: .coolingCapacity,
            coefficients: coeffs,
            tEvapMin: try Temperature.celsius(-40),
            tEvapMax: try Temperature.celsius(10),
            tCondMin: try Temperature.celsius(20),
            tCondMax: try Temperature.celsius(60),
            sourceId: "src1"
        )

        let out = try PolynomialEvaluator.evaluate(
            poly,
            tEvap: try Temperature.celsius(-10),
            tCond: try Temperature.celsius(45)
        )
        guard case let .coolingCapacity(q0) = out else {
            return XCTFail("Expected coolingCapacity")
        }
        // 10,000 BTU_IT/h = 10000 * 1055.05585262 / 3600 W = 2930.710701722222 W
        XCTAssertEqual(q0.value(in: .watt), 2_930.710701722222, accuracy: 1e-6)
    }

    func testPolynomialIncompatibleMetricAndUnitThrows() throws {
        let coeffs = try PolynomialCoefficients(
            c1: 1, c2: 0, c3: 0, c4: 0, c5: 0,
            c6: 0, c7: 0, c8: 0, c9: 0, c10: 0
        )
        XCTAssertThrowsError(
            try PolynomialRecord(
                polynomialId: "bad-unit",
                compressorId: "comp-1",
                refrigerant: .r134a,
                nominalFrequency: try Frequency(value: 50, unit: .hertz),
                ratingStandard: .en12900,
                ratingConditionCode: "EN12900",
                refTempType: .dewPoint,
                polyTempUnit: .celsius,
                polyOutputUnit: .ampere,
                suctionCondition: .superheat(try TemperatureDelta.kelvinDelta(10)),
                ratingSubcooling: try TemperatureDelta.kelvinDelta(0),
                metricType: .coolingCapacity,
                coefficients: coeffs,
                tEvapMin: try Temperature.celsius(-20),
                tEvapMax: try Temperature.celsius(10),
                tCondMin: try Temperature.celsius(20),
                tCondMax: try Temperature.celsius(60),
                sourceId: "src1"
            )
        )
    }

    // MARK: - OperatingEnvelopeEvaluator

    private func makeLShapedEnvelope() throws -> (CompressorRecord, OperatingEnvelopeRecord) {
        let capCtrl = try CapacityControlSpec(
            fiMinFrequency: try Frequency(value: 25, unit: .hertz),
            fiMaxFrequency: try Frequency(value: 70, unit: .hertz)
        )
        let comp = try CompressorRecord(
            compressorId: "comp-4ces",
            manufacturer: .bitzer,
            series: "ECOLINE",
            model: "4CES-6Y-40S",
            compressorType: .reciprocatingSemihermetic,
            motorVersion: .m2,
            maxLP: try GaugePressure(value: 19, unit: .bar),
            maxHP: try GaugePressure(value: 28, unit: .bar),
            capacityControl: capCtrl,
            sourceId: "src1"
        )

        // Concave L-shaped main unrestricted zone: (-30,20) -> (10,20) -> (10,45) -> (-10,45) -> (-10,60) -> (-30,60)
        // Notch missing: To in (-10..10], Tc in (45..60]
        let zoneUnrestricted = try EnvelopeZoneRecord(
            zoneId: "z-main",
            envelopeId: "env-1",
            zoneKind: .unrestricted,
            vertices: [
                EnvelopeVertex(vertexOrder: 1, tEvap: try Temperature.celsius(-30), tCond: try Temperature.celsius(20)),
                EnvelopeVertex(vertexOrder: 2, tEvap: try Temperature.celsius(10), tCond: try Temperature.celsius(20)),
                EnvelopeVertex(vertexOrder: 3, tEvap: try Temperature.celsius(10), tCond: try Temperature.celsius(45)),
                EnvelopeVertex(vertexOrder: 4, tEvap: try Temperature.celsius(-10), tCond: try Temperature.celsius(45)),
                EnvelopeVertex(vertexOrder: 5, tEvap: try Temperature.celsius(-10), tCond: try Temperature.celsius(60)),
                EnvelopeVertex(vertexOrder: 6, tEvap: try Temperature.celsius(-30), tCond: try Temperature.celsius(60))
            ]
        )

        // Restricted sub-zone: (-30,60) -> (-10,60) -> (-10,68) -> (-30,68)
        // Requires additional_fan AND strict > 10 K superheat
        let zoneRestricted = try EnvelopeZoneRecord(
            zoneId: "z-fan-sh",
            envelopeId: "env-1",
            zoneKind: .additionalCoolingAndMinSuperheat,
            requiredCoolingMethod: "additional_fan",
            minRequiredSuperheat: try TemperatureDelta.kelvinDelta(10),
            minSuperheatStrictGt: true,
            vertices: [
                EnvelopeVertex(vertexOrder: 1, tEvap: try Temperature.celsius(-30), tCond: try Temperature.celsius(60.001)),
                EnvelopeVertex(vertexOrder: 2, tEvap: try Temperature.celsius(-10), tCond: try Temperature.celsius(60.001)),
                EnvelopeVertex(vertexOrder: 3, tEvap: try Temperature.celsius(-10), tCond: try Temperature.celsius(68)),
                EnvelopeVertex(vertexOrder: 4, tEvap: try Temperature.celsius(-30), tCond: try Temperature.celsius(68))
            ]
        )

        let env = try OperatingEnvelopeRecord(
            envelopeId: "env-1",
            compressorId: "comp-4ces",
            refrigerant: .r134a,
            nominalFrequency: try Frequency(value: 50, unit: .hertz),
            refTempType: .dewPoint,
            minSuctionSuperheat: try TemperatureDelta.kelvinDelta(5),
            maxSuctionGasTemp: try Temperature.celsius(25),
            maxDischargeTemp: try Temperature.celsius(120),
            minPressureDiff: try PressureDelta(value: 1.5, unit: .bar),
            maxPressureDiff: try PressureDelta(value: 25.0, unit: .bar),
            minPressureRatio: try DimensionlessRatio(rawRatio: 1.2),
            maxPressureRatio: try DimensionlessRatio(rawRatio: 12.0),
            sourceId: "src1",
            zones: [zoneUnrestricted, zoneRestricted]
        )
        return (comp, env)
    }

    func testEnvelopeConcavePolygonBoundaryAndNotchExclusion() throws {
        let (comp, env) = try makeLShapedEnvelope()

        // 1. Inside unrestricted zone: (-15, 40)
        let inside = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(-15),
                tCond: try Temperature.celsius(40),
                pEvap: try AbsolutePressure(value: 1.64, unit: .bar),
                pCond: try AbsolutePressure(value: 10.17, unit: .bar),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10)
            )
        )
        XCTAssertEqual(inside.status, .withinEnvelope)
        XCTAssertTrue(inside.isAllowed)

        // 2. Inside concave notch (0, 55) -> must be outOfEnvelope
        let notch = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(0),
                tCond: try Temperature.celsius(55),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10)
            )
        )
        XCTAssertEqual(notch.status, .outOfEnvelope)
        XCTAssertFalse(notch.isAllowed)

        // 3. On edge within 1e-4 K tolerance: (10.00005, 30)
        let onEdge = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(10.00005),
                tCond: try Temperature.celsius(30),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10)
            )
        )
        XCTAssertEqual(onEdge.status, .withinEnvelope)
    }

    func testEnvelopeStrictGreaterThanSuperheatAndAdditionalCooling() throws {
        let (comp, env) = try makeLShapedEnvelope()

        // Exactly 10.0 K superheat in strictGt zone + missing additional_fan -> blockedByRequirements
        let blocked = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(-20),
                tCond: try Temperature.celsius(65),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10)
            )
        )
        XCTAssertEqual(blocked.status, .blockedByRequirements)
        XCTAssertEqual(blocked.violations.count, 2)
        XCTAssertFalse(blocked.isAllowed)

        // 10.5 K superheat + additional_fan provided -> withinEnvelopeWithRequirements
        let allowed = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(-20),
                tCond: try Temperature.celsius(65),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10.5),
                providedCoolingMethods: ["additional_fan"]
            )
        )
        XCTAssertEqual(allowed.status, .withinEnvelopeWithRequirements)
        XCTAssertTrue(allowed.isAllowed)
        XCTAssertEqual(allowed.requiredCoolingMethods, ["additional_fan"])
    }

    func testEnvelopePressureDiffRatioAndVFDRangeChecks() throws {
        let (comp, env) = try makeLShapedEnvelope()

        // Low dP (< 1.5 bar) & VFD out of range (80 Hz > 70 Hz)
        let out = try OperatingEnvelopeEvaluator.evaluate(
            envelope: env,
            compressor: comp,
            input: EnvelopeEvaluationInput(
                tEvap: try Temperature.celsius(0),
                tCond: try Temperature.celsius(30),
                pEvap: try AbsolutePressure(value: 3.0, unit: .bar),
                pCond: try AbsolutePressure(value: 3.5, unit: .bar),
                suctionSuperheat: try TemperatureDelta.kelvinDelta(10),
                frequency: try Frequency(value: 80, unit: .hertz),
                isVfdOperation: true
            )
        )
        XCTAssertEqual(out.status, .outOfEnvelope)
        XCTAssertGreaterThanOrEqual(out.violations.count, 3) // VFD, dP, and ratio 1.167 < 1.2
    }

    func testEnvelopeCompressorIdMismatchThrowsAndZoneRequiresCoolingMethod() throws {
        let (_, env) = try makeLShapedEnvelope()
        let otherComp = try CompressorRecord(
            compressorId: "comp-other",
            manufacturer: .bitzer,
            series: "ECOLINE",
            model: "4VES-7Y-40P",
            compressorType: .reciprocatingSemihermetic,
            motorVersion: .m2,
            sourceId: "src1"
        )
        XCTAssertThrowsError(
            try OperatingEnvelopeEvaluator.evaluate(
                envelope: env,
                compressor: otherComp,
                input: EnvelopeEvaluationInput(
                    tEvap: try Temperature.celsius(-10),
                    tCond: try Temperature.celsius(40),
                    suctionSuperheat: try TemperatureDelta.kelvinDelta(10)
                )
            )
        )

        XCTAssertThrowsError(
            try EnvelopeZoneRecord(
                zoneId: "z-bad",
                envelopeId: "env-1",
                zoneKind: .additionalCoolingRequired,
                requiredCoolingMethod: nil,
                vertices: [
                    EnvelopeVertex(vertexOrder: 1, tEvap: try Temperature.celsius(-20), tCond: try Temperature.celsius(20)),
                    EnvelopeVertex(vertexOrder: 2, tEvap: try Temperature.celsius(0), tCond: try Temperature.celsius(20)),
                    EnvelopeVertex(vertexOrder: 3, tEvap: try Temperature.celsius(0), tCond: try Temperature.celsius(40))
                ]
            )
        )
    }
}
