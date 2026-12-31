import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class M04HeatExchangerCatalogTests: XCTestCase {
    private func makeRealThermo() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    func testEN328SC2EvaporatorScalingAndFinSpacing() throws {
        let assessment = try M04HeatExchangerCatalog.evaluateStandardRating(
            role: .evaporator,
            refrigerant: .R448A,
            heatDuty: try ThermalPower.kW(12.0),
            airInletTemp: try Temperature.celsius(0.0),
            deltaT1: try TemperatureDelta.kelvinDelta(8.0),
            airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0)
        )

        XCTAssertEqual(assessment.condition, .en328SC2)
        XCTAssertEqual(assessment.equivalentNominalCapacity.value(in: .kilowatt), 12.0, accuracy: 1e-6)
        XCTAssertEqual(assessment.recommendedFinSpacingMm, "6–7 mm")
        XCTAssertTrue(assessment.warnings.isEmpty)
        XCTAssertTrue(assessment.matchingSeries.contains { $0.id == "guntner-gacc-rx" })
        XCTAssertTrue(assessment.matchingSeries.contains { $0.id == "guntner-ghn2" })
        XCTAssertTrue(assessment.matchingSeries.contains { $0.id == "thermofin-air-coolers" })
    }

    func testEN328SC3LowDT1AndAltitudeDerating() throws {
        let assessment = try M04HeatExchangerCatalog.evaluateStandardRating(
            role: .evaporator,
            refrigerant: .R404A,
            heatDuty: try ThermalPower.kW(10.0),
            airInletTemp: try Temperature.celsius(-18.0),
            deltaT1: try TemperatureDelta.kelvinDelta(5.0),
            airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 0.90)
        )

        XCTAssertEqual(assessment.condition, .en328SC3)
        let expectedKW = 10.0 * (7.0 / 5.0) / 0.90
        XCTAssertEqual(assessment.equivalentNominalCapacity.value(in: .kilowatt), expectedKW, accuracy: 1e-6)
        XCTAssertEqual(assessment.recommendedFinSpacingMm, "7–10 mm")
    }

    func testEN327CondenserScalingAndR717StrictFilter() throws {
        let assessment = try M04HeatExchangerCatalog.evaluateStandardRating(
            role: .condenser,
            refrigerant: .R717,
            heatDuty: try ThermalPower.kW(100.0),
            airInletTemp: try Temperature.celsius(32.0),
            deltaT1: try TemperatureDelta.kelvinDelta(10.0),
            airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0)
        )

        XCTAssertEqual(assessment.condition, .en327Condenser)
        XCTAssertEqual(assessment.equivalentNominalCapacity.value(in: .kilowatt), 150.0, accuracy: 1e-6)
        XCTAssertNil(assessment.recommendedFinSpacingMm)
        // Strict refrigerant filter: HFC-only Güntner GVD MUST NOT match R717 (NH3).
        XCTAssertFalse(assessment.matchingSeries.contains { $0.manufacturer == .guntner })
        XCTAssertEqual(assessment.matchingSeries.map(\.id), ["thermofin-condensers"])
    }

    func testM04CalculatorPopulatesStandardRatingAssessment() throws {
        let thermo = try makeRealThermo()
        let input = M04HeatExchangerInput(
            mode: .fast,
            role: .evaporator,
            refrigerant: .R134a,
            saturationTemp: try .celsius(-8.0),
            heatDuty: .direct(try .kW(15.0)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(0.0),
                outletTemp: try .celsius(-4.0)
            )
        )

        let res = M04HeatExchangerCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid)
        let rating = try XCTUnwrap(res.output?.standardRatingAssessment)
        XCTAssertEqual(rating.condition, .en328SC2)
        XCTAssertEqual(rating.recommendedFinSpacingMm, "6–7 mm")
        XCTAssertGreaterThan(rating.equivalentNominalCapacity.value(in: .kilowatt), 0.0)
        XCTAssertFalse(rating.matchingSeries.isEmpty)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "guntner-gacc-rx-manual" })
    }

    func testM04CalculatorCondenserUsesInletAirDT1ForEN327() throws {
        let thermo = try makeRealThermo()
        let input = M04HeatExchangerInput(
            mode: .fast,
            role: .condenser,
            refrigerant: .R134a,
            saturationTemp: try .celsius(40.0),
            heatDuty: .direct(try .kW(30.0)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(25.0),
                outletTemp: try .celsius(35.0)
            )
        )

        let res = M04HeatExchangerCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid)
        let rating = try XCTUnwrap(res.output?.standardRatingAssessment)
        XCTAssertEqual(rating.condition, .en327Condenser)
        // True EN 327 DT1 = 40 - 25 = 15 K (NOT 40 - 35 = 5 K), so Q_nom_eq == Q_site == 30 kW.
        XCTAssertEqual(rating.equivalentNominalCapacity.value(in: .kilowatt), 30.0, accuracy: 0.05)
        XCTAssertTrue(rating.warnings.isEmpty, "Unexpected warnings: \(rating.warnings)")
    }

    func testSeriesDefrostLocalizationRUAndEN() {
        let evaporators = M04HeatExchangerCatalog.allSeries.filter { $0.role == .evaporator }
        XCTAssertEqual(evaporators.count, 3)
        for evap in evaporators {
            let ru = evap.defrostOptions(isRU: true)
            let en = evap.defrostOptions(isRU: false)
            XCTAssertFalse(ru.isEmpty)
            XCTAssertEqual(ru.count, en.count)
            XCTAssertTrue(ru.allSatisfy { $0.contains("оттайк") || $0.contains("Оттайка") }, "Expected Russian defrost labels for \(evap.id): \(ru)")
        }

        let condensers = M04HeatExchangerCatalog.allSeries.filter { $0.role == .condenser }
        XCTAssertTrue(condensers.allSatisfy { $0.defrostOptions(isRU: true).isEmpty && $0.defrostOptions(isRU: false).isEmpty })
    }
}
