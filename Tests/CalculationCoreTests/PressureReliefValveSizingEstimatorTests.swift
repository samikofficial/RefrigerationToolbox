import CalculationCore
import CoreUnits
import ThermoEngine
import XCTest

final class PressureReliefValveSizingEstimatorTests: XCTestCase {

    func testDischargeCapacityCalculation() throws {
        // D = 0.40 m, L = 1.50 m, explicit f = 0.05 kg/(s·m²)
        // Q_m = 0.05 * 0.40 * 1.50 = 0.030 kg/s (108 kg/h)
        let res = PressureReliefValveSizingEstimator().estimate(
            input: PressureReliefValveSizingInput(
                mode: .detailed,
                refrigerant: .R448A,
                vesselDiameter: try Length(value: 0.40, unit: .meter),
                vesselLength: try Length(value: 1.50, unit: .meter),
                dischargeFactor: try PRVDischargeFactor(kgPerSM2: 0.05)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.projectedAreaDL.value(in: .squareMeter), 0.60, accuracy: 1e-9)
        XCTAssertEqual(out.externalCylindricalArea.value(in: .squareMeter), Double.pi * 0.60, accuracy: 1e-9)
        XCTAssertEqual(out.minimumRequiredMassFlow.value(in: .kgPerSecond), 0.030, accuracy: 1e-9)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "en-13136-ashrae-15-prv" })
    }

    func testBlocksNonPositiveDimensionsAndFactor() throws {
        let estimator = PressureReliefValveSizingEstimator()

        let zeroD = estimator.estimate(
            input: PressureReliefValveSizingInput(
                refrigerant: .R404A,
                vesselDiameter: try Length(value: 0.0, unit: .meter),
                vesselLength: try Length(value: 1.5, unit: .meter),
                dischargeFactor: try PRVDischargeFactor(kgPerSM2: 0.05)
            )
        )
        XCTAssertEqual(zeroD.status, .blocked)
        XCTAssertNil(zeroD.output)
        XCTAssertTrue(zeroD.blockers.contains { $0.code == "PRV_NON_POSITIVE_DIAMETER" })

        let zeroL = estimator.estimate(
            input: PressureReliefValveSizingInput(
                refrigerant: .R717,
                vesselDiameter: try Length(value: 0.5, unit: .meter),
                vesselLength: try Length(value: 0.0, unit: .meter),
                dischargeFactor: try PRVDischargeFactor(kgPerSM2: 0.04)
            )
        )
        XCTAssertEqual(zeroL.status, .blocked)
        XCTAssertTrue(zeroL.blockers.contains { $0.code == "PRV_NON_POSITIVE_LENGTH" })

        XCTAssertThrowsError(try PRVDischargeFactor(kgPerSM2: 0.0))
        XCTAssertThrowsError(try PRVDischargeFactor(kgPerSM2: -0.01))
    }
}
