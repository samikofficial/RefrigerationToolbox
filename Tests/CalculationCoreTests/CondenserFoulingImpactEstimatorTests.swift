import CalculationCore
import CoreUnits
import XCTest

final class CondenserFoulingImpactEstimatorTests: XCTestCase {

    func testFoulingPenaltyAndCleanBaseline() throws {
        let estimator = CondenserFoulingImpactEstimator()

        // U_clean = 1000 W/(m²·K), R_foul = 0.00025 m²·K/W -> U_dirty = 800 W/(m²·K)
        // LMTD_clean = 10 ΔK -> LMTD_dirty = 12.5 ΔK -> dT_cond = 2.5 ΔK
        // sensitivity = 2.5 %/ΔK -> penalty = 6.25%, P_clean = 10 kW -> +0.625 kW
        let res = estimator.estimate(
            input: CondenserFoulingImpactInput(
                mode: .detailed,
                cleanOverallU: try HeatTransferCoeff.wPerM2K(1000.0),
                foulingResistance: try ThermalResistance(value: 0.00025, unit: .squareMeterKelvinPerWatt),
                cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
                powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 2.5),
                cleanCompressorPower: try ElectricalPower.kW(10.0)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.fouledOverallU.value(in: .wPerM2K), 800.0, accuracy: 1e-9)
        XCTAssertEqual(out.capacityFactor.rawRatio, 0.8, accuracy: 1e-9)
        XCTAssertEqual(out.fouledLMTD.value(in: .kelvinDelta), 12.5, accuracy: 1e-9)
        XCTAssertEqual(out.condensingTempRise.value(in: .kelvinDelta), 2.5, accuracy: 1e-9)
        XCTAssertEqual(out.powerPenaltyPercent.percent, 6.25, accuracy: 1e-9)
        XCTAssertEqual(out.additionalCompressorPower.value(in: .kilowatt), 0.625, accuracy: 1e-9)
        XCTAssertEqual(out.fouledCompressorPower.value(in: .kilowatt), 10.625, accuracy: 1e-9)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "tema-ahri-450-fouling-impact" })

        // Clean baseline (R_foul = 0) -> zero rise, zero penalty
        let clean = estimator.estimate(
            input: CondenserFoulingImpactInput(
                cleanOverallU: try HeatTransferCoeff.wPerM2K(1000.0),
                foulingResistance: try ThermalResistance(value: 0.0, unit: .squareMeterKelvinPerWatt),
                cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
                powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 2.5),
                cleanCompressorPower: try ElectricalPower.kW(10.0)
            )
        )
        XCTAssertTrue(clean.isValid)
        XCTAssertEqual(clean.output?.condensingTempRise.value(in: .kelvinDelta) ?? -1.0, 0.0, accuracy: 1e-9)
        XCTAssertEqual(clean.output?.powerPenaltyPercent.percent ?? -1.0, 0.0, accuracy: 1e-9)
    }

    func testBlocksNonPositiveInputsAndWarnsOnHighRise() throws {
        let estimator = CondenserFoulingImpactEstimator()

        let zeroU = estimator.estimate(
            input: CondenserFoulingImpactInput(
                cleanOverallU: try HeatTransferCoeff.wPerM2K(0.0),
                foulingResistance: try ThermalResistance(value: 0.0001, unit: .squareMeterKelvinPerWatt),
                cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
                powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 2.5),
                cleanCompressorPower: try ElectricalPower.kW(10.0)
            )
        )
        XCTAssertEqual(zeroU.status, .blocked)
        XCTAssertNil(zeroU.output)
        XCTAssertTrue(zeroU.blockers.contains { $0.code == "FOUL_NON_POSITIVE_U" })

        let zeroPower = estimator.estimate(
            input: CondenserFoulingImpactInput(
                cleanOverallU: try HeatTransferCoeff.wPerM2K(1000.0),
                foulingResistance: try ThermalResistance(value: 0.0001, unit: .squareMeterKelvinPerWatt),
                cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
                powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 2.5),
                cleanCompressorPower: try ElectricalPower.kW(0.0)
            )
        )
        XCTAssertEqual(zeroPower.status, .blocked)
        XCTAssertTrue(zeroPower.blockers.contains { $0.code == "FOUL_NON_POSITIVE_POWER" })

        let highFoul = estimator.estimate(
            input: CondenserFoulingImpactInput(
                cleanOverallU: try HeatTransferCoeff.wPerM2K(1000.0),
                foulingResistance: try ThermalResistance(value: 0.001, unit: .squareMeterKelvinPerWatt),
                cleanLMTD: try TemperatureDelta.kelvinDelta(10.0),
                powerPenaltySensitivity: try PowerPenaltySensitivity(percentPerKelvinDelta: 2.5),
                cleanCompressorPower: try ElectricalPower.kW(10.0)
            )
        )
        XCTAssertTrue(highFoul.isValid)
        XCTAssertTrue(highFoul.warnings.contains { $0.code == "FOUL_HIGH_CONDENSING_RISE" })

        XCTAssertThrowsError(try PowerPenaltySensitivity(percentPerKelvinDelta: 0.0))
    }
}
