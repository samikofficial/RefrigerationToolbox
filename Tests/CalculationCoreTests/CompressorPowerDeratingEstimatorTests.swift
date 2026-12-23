import CalculationCore
import CoreUnits
import XCTest

final class CompressorPowerDeratingEstimatorTests: XCTestCase {

    func testVFDScalingAndAltitudeDerating() throws {
        let estimator = CompressorPowerDeratingEstimator()

        // Sea level, 15 °C (ISA standard), 50 -> 40 Hz (ratio 0.8)
        let seaLevel = estimator.estimate(
            input: CompressorPowerDeratingInput(
                mode: .detailed,
                nominalPower: try ElectricalPower.kW(10.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 40.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 70.0, unit: .hertz),
                siteAltitude: try Length(value: 0.0, unit: .meter),
                ambientTemp: try Temperature.celsius(15.0)
            )
        )
        XCTAssertTrue(seaLevel.isValid)
        let slOut = try XCTUnwrap(seaLevel.output)
        XCTAssertEqual(slOut.frequencyRatio.rawRatio, 0.8, accuracy: 1e-9)
        XCTAssertEqual(slOut.frequencyScaledPower.value(in: .kilowatt), 8.0, accuracy: 1e-9)
        XCTAssertEqual(slOut.altitudeCoolingDeratingFactor.rawRatio, 1.0, accuracy: 1e-4)
        XCTAssertTrue(slOut.isWithinDeratedMotorLimit)

        // High altitude (2000 m), warm ambient (40 °C), boosted speed (60 Hz)
        let highAlt = estimator.estimate(
            input: CompressorPowerDeratingInput(
                nominalPower: try ElectricalPower.kW(10.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 60.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 70.0, unit: .hertz),
                siteAltitude: try Length(value: 2000.0, unit: .meter),
                ambientTemp: try Temperature.celsius(40.0)
            )
        )
        XCTAssertTrue(highAlt.isValid)
        let haOut = try XCTUnwrap(highAlt.output)
        XCTAssertLessThan(haOut.altitudeCoolingDeratingFactor.rawRatio, 0.80)
        XCTAssertEqual(haOut.frequencyScaledPower.value(in: .kilowatt), 12.0, accuracy: 1e-9)
        XCTAssertFalse(haOut.isWithinDeratedMotorLimit)
        XCTAssertTrue(highAlt.warnings.contains { $0.code == "DERATE_EXCEEDS_MOTOR_LIMIT" })
        XCTAssertTrue(highAlt.trace.sources.contains { $0.sourceId == "iso-2533-iec-60034-1-derating" })
    }

    func testBlocksOutOfRangeFrequencyAndInvalidInputs() throws {
        let estimator = CompressorPowerDeratingEstimator()

        let freqTooHigh = estimator.estimate(
            input: CompressorPowerDeratingInput(
                nominalPower: try ElectricalPower.kW(10.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 80.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 70.0, unit: .hertz),
                siteAltitude: try Length(value: 0.0, unit: .meter),
                ambientTemp: try Temperature.celsius(25.0)
            )
        )
        XCTAssertEqual(freqTooHigh.status, .blocked)
        XCTAssertNil(freqTooHigh.output)
        XCTAssertTrue(freqTooHigh.blockers.contains { $0.code == "DERATE_VFD_OUT_OF_RANGE" })

        let highAltOut = estimator.estimate(
            input: CompressorPowerDeratingInput(
                nominalPower: try ElectricalPower.kW(10.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 50.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 70.0, unit: .hertz),
                siteAltitude: try Length(value: 12_000.0, unit: .meter),
                ambientTemp: try Temperature.celsius(25.0)
            )
        )
        XCTAssertEqual(highAltOut.status, .blocked)
        XCTAssertTrue(highAltOut.blockers.contains { $0.code == "DERATE_ALTITUDE_OUT_OF_RANGE" })

        let zeroPower = estimator.estimate(
            input: CompressorPowerDeratingInput(
                nominalPower: try ElectricalPower.kW(0.0),
                nominalFrequency: try Frequency(value: 50.0, unit: .hertz),
                actualFrequency: try Frequency(value: 50.0, unit: .hertz),
                minAllowedFrequency: try Frequency(value: 25.0, unit: .hertz),
                maxAllowedFrequency: try Frequency(value: 70.0, unit: .hertz),
                siteAltitude: try Length(value: 0.0, unit: .meter),
                ambientTemp: try Temperature.celsius(25.0)
            )
        )
        XCTAssertEqual(zeroPower.status, .blocked)
        XCTAssertTrue(zeroPower.blockers.contains { $0.code == "DERATE_NON_POSITIVE_POWER" })
    }
}
