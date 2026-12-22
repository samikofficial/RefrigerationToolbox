import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class AllNineRefrigerantsRegressionTests: XCTestCase {

    private func makeRealCoolPropBackend() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    // MARK: - 1. M11 P/T & Field SH/SC Across All 9 Refrigerants

    func testM11PTAndFieldDiagnosticsAllNineRefrigerants() throws {
        let thermo = try makeRealCoolPropBackend()
        let calc = M11RefrigerantPTCalculator()
        let atmRef = AtmosphericReference.standardSeaLevel

        XCTAssertEqual(Refrigerant.allCases.count, 9)

        for ref in Refrigerant.allCases {
            // Forward P(T) at T_dew = 0 C
            let ptRes = calc.calculate(
                input: M11Input(
                    mode: .detailed,
                    refrigerant: ref,
                    operation: .pressureFromTemperature(
                        temperature: try Temperature.celsius(0.0),
                        reference: .dewPoint,
                        atmosphericReference: atmRef
                    )
                ),
                thermo: thermo
            )
            XCTAssertTrue(ptRes.isValid, "M11 P(T) failed for \(ref.rawValue): \(ptRes.blockers)")
            let pt = try XCTUnwrap(ptRes.output?.saturationPoint)
            XCTAssertEqual(pt.pressureGauge.value(in: .bar), pt.pressureAbs.value(in: .bar) - 1.01325, accuracy: 1e-4)

            if ref.glideClassification == .pure {
                XCTAssertEqual(pt.glide.value(in: .kelvinDelta), 0.0, accuracy: 1e-4, "Pure \(ref.rawValue) must have zero glide")
            } else if ref == .R448A || ref == .R449A {
                XCTAssertGreaterThan(pt.glide.value(in: .kelvinDelta), 4.0, "Zeotrope \(ref.rawValue) must have positive glide")
            }

            // Reverse T(P) from bar(g)
            let tpRes = calc.calculate(
                input: M11Input(
                    mode: .detailed,
                    refrigerant: ref,
                    operation: .temperatureFromPressure(
                        pressure: .gauge(pt.pressureGauge),
                        atmosphericReference: atmRef
                    )
                ),
                thermo: thermo
            )
            XCTAssertTrue(tpRes.isValid, "M11 T(P) failed for \(ref.rawValue)")
            let roundTripPt = try XCTUnwrap(tpRes.output?.saturationPoint)
            XCTAssertEqual(roundTripPt.dewTemp.value(in: .celsius), 0.0, accuracy: 0.1)

            // Field SH (vs dewPoint) & SC (vs bubblePoint)
            let suctionSat = try thermo.saturationPressures(refrigerant: ref, at: try .celsius(-10.0), reference: .dewPoint)
            let liquidSat = try thermo.saturationPressures(refrigerant: ref, at: try .celsius(40.0), reference: .bubblePoint)
            let diagRes = calc.calculate(
                input: M11Input(
                    mode: .fast,
                    refrigerant: ref,
                    operation: .fieldSuperheatAndSubcooling(
                        suctionPressure: .absolute(suctionSat.pressure),
                        suctionGasTemp: try .celsius(-2.0), // SH_dew = 8 K
                        liquidPressure: .absolute(liquidSat.pressure),
                        liquidTemp: try .celsius(36.0)      // SC_bubble = 4 K
                    )
                ),
                thermo: thermo
            )
            XCTAssertTrue(diagRes.isValid, "M11 field diagnostics failed for \(ref.rawValue): \(diagRes.blockers)")
            let diag = try XCTUnwrap(diagRes.output?.fieldDiagnostics)
            XCTAssertEqual(diag.superheatVsDew.value(in: .kelvinDelta), 8.0, accuracy: 0.1)
            XCTAssertEqual(diag.subcoolingVsBubble.value(in: .kelvinDelta), 4.0, accuracy: 0.1)
        }
    }

    // MARK: - 2. M01 Single-Stage Cycle Across All 9 Refrigerants

    func testM01SingleStageCycleAllNineRefrigerants() throws {
        let thermo = try makeRealCoolPropBackend()
        var outputs: [Refrigerant: M01CycleOutput] = [:]

        for ref in Refrigerant.allCases {
            let res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: ref,
                    evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                    usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                    subcooling: try TemperatureDelta.kelvinDelta(0.0),
                    targetCoolingCapacity: try ThermalPower.kW(10.0)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "M01 failed for \(ref.rawValue): \(res.blockers)")
            let out = try XCTUnwrap(res.output)
            XCTAssertGreaterThan(out.condSaturation.pressure, out.evapSaturation.pressure)
            XCTAssertGreaterThan(out.copTheoretical.rawValue, 1.0)

            // First Law energy balance: q0 + ls == qk
            let q0 = out.specificCoolingCapacity.value(in: .kilojoulePerKg)
            let ls = out.specificIsentropicWork.value(in: .kilojoulePerKg)
            let qk = out.specificHeatRejection.value(in: .kilojoulePerKg)
            XCTAssertEqual(q0 + ls, qk, accuracy: 1.0, "Energy balance mismatch for \(ref.rawValue)")
            outputs[ref] = out
        }

        // Zero hidden refrigerant substitution
        let r448 = try XCTUnwrap(outputs[.R448A])
        let r449 = try XCTUnwrap(outputs[.R449A])
        let r404 = try XCTUnwrap(outputs[.R404A])
        let r507 = try XCTUnwrap(outputs[.R507])
        XCTAssertNotEqual(r448.evapSaturation.pressure.value(in: .bar), r449.evapSaturation.pressure.value(in: .bar))
        XCTAssertNotEqual(r404.evapSaturation.pressure.value(in: .bar), r507.evapSaturation.pressure.value(in: .bar))
    }

    // MARK: - 3. M07 Two-Stage Low-Temp (-35 C / +40 C) With Real CoolProp

    func testM07TwoStageLowTempWithRealCoolProp() throws {
        let thermo = try makeRealCoolPropBackend()
        let ltRefrigerants: [Refrigerant] = [.R404A, .R448A, .R717]

        for ref in ltRefrigerants {
            let res = M07TwoStageAndEcoCalculator.calculate(
                input: M07TwoStageInput(
                    mode: .fast,
                    topology: .twoStageIntercoolerFull,
                    refrigerant: ref,
                    evaporatingTemp: try .celsius(-35.0),
                    evapTempReference: .dewPoint,
                    condensingTemp: try .celsius(40.0),
                    condTempReference: .dewPoint,
                    interstageSpec: .geometricMean,
                    usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                    condenserSubcooling: try TemperatureDelta.kelvinDelta(2.0),
                    targetCoolingCapacity: try ThermalPower.kW(50.0)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "M07 LT failed for \(ref.rawValue): \(res.blockers)")
            let out = try XCTUnwrap(res.output)
            XCTAssertGreaterThan(out.interstageSaturation.pressure, out.evapSaturation.pressure)
            XCTAssertGreaterThan(out.condSaturation.pressure, out.interstageSaturation.pressure)
            XCTAssertGreaterThan(out.lowStageShaftPower.value(in: .kilowatt), 0.0)
            XCTAssertGreaterThan(out.highStageShaftPower.value(in: .kilowatt), 0.0)
        }
    }

    // MARK: - 4. M08 EN 378 Safety Classes (A1 / A2L / A3 / B2L)

    func testM08EN378SafetyClassesAcrossA1A2LA3B2L() throws {
        let thermo = try makeRealCoolPropBackend()
        let citation = SourceCitation(sourceId: "en378-1-test", documentCode: "GOST EN 378-1 (test fixture)")

        struct CaseSpec {
            let refrigerant: Refrigerant
            let thresholds: M08VerifiedSafetyThresholds
            let expectedProhibited: Bool
        }

        let cases: [CaseSpec] = [
            // A1 (R134a): practical limit 0.25 kg/m3 -> 100 m3 => 25 kg
            CaseSpec(
                refrigerant: .R134a,
                thresholds: M08VerifiedSafetyThresholds(
                    practicalLimitOrATEL: try Density.kgPerM3(0.25),
                    source: citation
                ),
                expectedProhibited: false
            ),
            // A2L (R32): small room + large charge => exceeds limit
            CaseSpec(
                refrigerant: .R32,
                thresholds: M08VerifiedSafetyThresholds(
                    lfl: try Density.kgPerM3(0.307),
                    source: citation
                ),
                expectedProhibited: true
            ),
            // A3 (R290): flammable hydrocarbon in occupied space => prohibited at large charge
            CaseSpec(
                refrigerant: .R290,
                thresholds: M08VerifiedSafetyThresholds(
                    lfl: try Density.kgPerM3(0.038),
                    source: citation
                ),
                expectedProhibited: true
            ),
            // B2L (R717): toxic ammonia in occupied space exceeding ATEL => prohibited
            CaseSpec(
                refrigerant: .R717,
                thresholds: M08VerifiedSafetyThresholds(
                    practicalLimitOrATEL: try Density.kgPerM3(0.00022),
                    source: citation
                ),
                expectedProhibited: true
            )
        ]

        for c in cases {
            let res = M08ChargeAndRetrofitCalculator.calculate(
                input: M08Input(
                    mode: .fast,
                    chargeSpec: M08ChargeSpec(
                        refrigerant: c.refrigerant,
                        evaporatingTemp: try .celsius(-10.0),
                        condensingTemp: try .celsius(40.0),
                        usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                        subcooling: try TemperatureDelta.kelvinDelta(3.0),
                        evaporatorVolume: try Volume(value: 12.0, unit: .liter),
                        condenserVolume: try Volume(value: 15.0, unit: .liter),
                        receiverVolume: try Volume(value: 40.0, unit: .liter),
                        liquidLineVolume: try Volume(value: 5.0, unit: .liter),
                        suctionLineVolume: try Volume(value: 8.0, unit: .liter),
                        roomSafetyCheck: M08RoomSafetyCheckInput(
                            roomVolume: try Volume(value: c.refrigerant == .R134a ? 250.0 : 100.0, unit: .cubicMeter),
                            roomFloorArea: try Area(value: c.refrigerant == .R134a ? 100.0 : 40.0, unit: .squareMeter),
                            occupancyCategory: .categoryA,
                            installationLocation: .occupiedSpace,
                            verifiedThresholds: c.thresholds,
                            mitigationMeasuresProvided: true,
                            releaseHeight: try Length.meter(1.8)
                        )
                    )
                ),
                thermo: thermo
            )
            if c.expectedProhibited {
                XCTAssertEqual(res.status, .blocked, "Expected \(c.refrigerant.rawValue) (\(c.refrigerant.ashraeSafetyClass.rawValue)) to be blocked in occupied space")
                XCTAssertTrue(res.blockers.contains { $0.code == "M08_EN378_CHARGE_LIMIT_EXCEEDED" }, "Missing EN378 blocker for \(c.refrigerant.rawValue): \(res.blockers)")
            } else {
                XCTAssertTrue(res.isValid, "Expected \(c.refrigerant.rawValue) (A1) to be valid: \(res.blockers)")
                XCTAssertEqual(res.output?.charge?.safetyStatus, .ok)
            }
        }
    }
}
