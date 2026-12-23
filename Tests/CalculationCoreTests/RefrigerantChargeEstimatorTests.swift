import CalculationCore
import CoreUnits
import ThermoEngine
import XCTest

final class RefrigerantChargeEstimatorTests: XCTestCase {

    func testSumsAllFiveCircuitComponentsDeterministically() throws {
        let components: [ChargeComponentInput] = [
            ChargeComponentInput(
                kind: .evaporator,
                label: "Evaporator",
                internalVolume: try Volume(value: 5.0, unit: .liter),
                refrigerantDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: 0.35)
            ), // 1.75 kg
            ChargeComponentInput(
                kind: .condenser,
                label: "Condenser",
                internalVolume: try Volume(value: 6.0, unit: .liter),
                refrigerantDensity: try Density(value: 950.0, unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: 0.40)
            ), // 2.28 kg
            ChargeComponentInput(
                kind: .liquidLine,
                label: "Liquid line",
                internalVolume: try Volume(value: 1.0, unit: .liter),
                refrigerantDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: 1.00)
            ), // 1.00 kg
            ChargeComponentInput(
                kind: .suctionLine,
                label: "Suction line",
                internalVolume: try Volume(value: 4.0, unit: .liter),
                refrigerantDensity: try Density(value: 20.0, unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: 1.00)
            ), // 0.08 kg
            ChargeComponentInput(
                kind: .receiver,
                label: "Receiver",
                internalVolume: try Volume(value: 8.0, unit: .liter),
                refrigerantDensity: try Density(value: 950.0, unit: .kgPerCubicMeter),
                fillFraction: try DimensionlessRatio(rawRatio: 0.50)
            ) // 3.80 kg
        ]

        let res = RefrigerantChargeEstimator().estimate(
            input: RefrigerantChargeEstimateInput(
                mode: .detailed,
                refrigerant: .R448A,
                components: components
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.totalCharge.value(in: .kilogram), 8.91, accuracy: 1e-9)
        XCTAssertEqual(out.componentBreakdowns.count, 5)
        let shareSum = out.componentBreakdowns.reduce(0.0) { $0 + $1.shareOfTotal.percent }
        XCTAssertEqual(shareSum, 100.0, accuracy: 1e-9)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "en-378-1-charge-mass-balance" })
    }

    func testBlocksInvalidFillFractionAndNonPositiveInputs() throws {
        let estimator = RefrigerantChargeEstimator()

        let fillTooHigh = estimator.estimate(
            input: RefrigerantChargeEstimateInput(
                refrigerant: .R448A,
                components: [
                    ChargeComponentInput(
                        kind: .receiver,
                        label: "Receiver",
                        internalVolume: try Volume(value: 8.0, unit: .liter),
                        refrigerantDensity: try Density(value: 950.0, unit: .kgPerCubicMeter),
                        fillFraction: try DimensionlessRatio(rawRatio: 1.2)
                    )
                ]
            )
        )
        XCTAssertEqual(fillTooHigh.status, .blocked)
        XCTAssertNil(fillTooHigh.output)
        XCTAssertTrue(fillTooHigh.blockers.contains { $0.code == "CHARGE_INVALID_FILL_FRACTION" })

        let zeroFill = estimator.estimate(
            input: RefrigerantChargeEstimateInput(
                refrigerant: .R134a,
                components: [
                    ChargeComponentInput(
                        kind: .evaporator,
                        label: "Evap",
                        internalVolume: try Volume(value: 5.0, unit: .liter),
                        refrigerantDensity: try Density(value: 1000.0, unit: .kgPerCubicMeter),
                        fillFraction: try DimensionlessRatio(rawRatio: 0.0)
                    )
                ]
            )
        )
        XCTAssertEqual(zeroFill.status, .blocked)
        XCTAssertTrue(zeroFill.blockers.contains { $0.code == "CHARGE_INVALID_FILL_FRACTION" })

        let empty = estimator.estimate(
            input: RefrigerantChargeEstimateInput(refrigerant: .R448A, components: [])
        )
        XCTAssertEqual(empty.status, .blocked)
        XCTAssertTrue(empty.blockers.contains { $0.code == "CHARGE_EMPTY_COMPONENTS" })
    }
}
