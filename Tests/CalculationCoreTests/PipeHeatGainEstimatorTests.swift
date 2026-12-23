import CalculationCore
import CoreUnits
import XCTest

final class PipeHeatGainEstimatorTests: XCTestCase {

    func testColdSuctionPipeHeatGainAndSurfaceTemp() throws {
        let estimator = PipeHeatGainEstimator()

        // r_i = 14 mm (28 mm OD pipe), 19 mm insulation -> r_o = 33 mm, L = 10 m
        // T_fluid = -10 °C, T_amb = 25 °C, k = 0.036 W/(m·K), h_out = 9.0 W/(m²·K)
        let res = estimator.estimate(
            input: PipeHeatGainInput(
                mode: .detailed,
                pipeOuterRadius: try Length(value: 14.0, unit: .millimeter),
                insulationOuterRadius: try Length(value: 33.0, unit: .millimeter),
                pipeLength: try Length(value: 10.0, unit: .meter),
                fluidTemp: try Temperature.celsius(-10.0),
                ambientTemp: try Temperature.celsius(25.0),
                insulationConductivity: try ThermalConductivity(value: 0.036, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(9.0)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)

        let rI = 0.014
        let rO = 0.033
        let k = 0.036
        let hOut = 9.0
        let expectedQPerM = (2.0 * Double.pi * 35.0) / ((log(rO / rI) / k) + (1.0 / (rO * hOut)))
        let expectedTSurf = 25.0 - expectedQPerM / (2.0 * Double.pi * rO * hOut)

        XCTAssertEqual(out.insulationThickness.value(in: .millimeter), 19.0, accuracy: 1e-9)
        XCTAssertEqual(out.heatGainPerMeter.value(in: .watt), expectedQPerM, accuracy: 1e-6)
        XCTAssertEqual(out.totalHeatGain.value(in: .watt), expectedQPerM * 10.0, accuracy: 1e-5)
        XCTAssertEqual(out.outerSurfaceTemp.value(in: .celsius), expectedTSurf, accuracy: 1e-6)
        XCTAssertGreaterThan(out.outerSurfaceTemp.value(in: .celsius), -10.0)
        XCTAssertLessThan(out.outerSurfaceTemp.value(in: .celsius), 25.0)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "iso-12241-cylindrical-pipe" })
    }

    func testBlocksInvalidRadiiLengthKAndH() throws {
        let estimator = PipeHeatGainEstimator()

        let badOuter = estimator.estimate(
            input: PipeHeatGainInput(
                pipeOuterRadius: try Length(value: 20.0, unit: .millimeter),
                insulationOuterRadius: try Length(value: 20.0, unit: .millimeter),
                pipeLength: try Length(value: 10.0, unit: .meter),
                fluidTemp: try Temperature.celsius(-10.0),
                ambientTemp: try Temperature.celsius(25.0),
                insulationConductivity: try ThermalConductivity(value: 0.036, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(9.0)
            )
        )
        XCTAssertEqual(badOuter.status, .blocked)
        XCTAssertNil(badOuter.output)
        XCTAssertTrue(badOuter.blockers.contains { $0.code == "PIPE_HG_INVALID_OUTER_RADIUS" })

        let zeroK = estimator.estimate(
            input: PipeHeatGainInput(
                pipeOuterRadius: try Length(value: 14.0, unit: .millimeter),
                insulationOuterRadius: try Length(value: 30.0, unit: .millimeter),
                pipeLength: try Length(value: 10.0, unit: .meter),
                fluidTemp: try Temperature.celsius(-10.0),
                ambientTemp: try Temperature.celsius(25.0),
                insulationConductivity: try ThermalConductivity(value: 0.0, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(9.0)
            )
        )
        XCTAssertEqual(zeroK.status, .blocked)
        XCTAssertTrue(zeroK.blockers.contains { $0.code == "PIPE_HG_NON_POSITIVE_K" })

        let zeroLen = estimator.estimate(
            input: PipeHeatGainInput(
                pipeOuterRadius: try Length(value: 14.0, unit: .millimeter),
                insulationOuterRadius: try Length(value: 30.0, unit: .millimeter),
                pipeLength: try Length(value: 0.0, unit: .meter),
                fluidTemp: try Temperature.celsius(-10.0),
                ambientTemp: try Temperature.celsius(25.0),
                insulationConductivity: try ThermalConductivity(value: 0.036, unit: .wPerMK),
                externalHeatTransferCoeff: try HeatTransferCoeff.wPerM2K(9.0)
            )
        )
        XCTAssertEqual(zeroLen.status, .blocked)
        XCTAssertTrue(zeroLen.blockers.contains { $0.code == "PIPE_HG_NON_POSITIVE_LENGTH" })
    }
}
