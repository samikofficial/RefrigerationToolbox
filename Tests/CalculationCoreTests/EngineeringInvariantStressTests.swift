import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

final class EngineeringInvariantStressTests: XCTestCase {

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    // MARK: - 1. Vacuum Gauge-Pressure Guard & Exact Sea-Level Equivalence

    func testVacuumGaugePressureGuardAndExactSeaLevelRoundTrip() throws {
        // Below absolute zero: -1.02 bar(g) at 1.01325 bar(a) must throw vacuumBelowAbsoluteZero
        XCTAssertThrowsError(try GaugePressure.bar(-1.02, reference: .standardSeaLevel)) { error in
            guard case .vacuumBelowAbsoluteZero = error as? UnitError else {
                return XCTFail("Expected UnitError.vacuumBelowAbsoluteZero, got \(error)")
            }
        }
        // Exactly -1.01325 bar(g) => 0 Pa(a), also invalid
        XCTAssertThrowsError(try GaugePressure.bar(-1.01325, reference: .standardSeaLevel))

        // Valid slight vacuum
        let vacuum = try GaugePressure.bar(-0.5, reference: .standardSeaLevel)
        XCTAssertEqual(vacuum.absolute.value(in: .bar), 0.51325, accuracy: 1e-9)

        // Exact 0 bar(g) == 1.01325 bar(a)
        let zeroGauge = try GaugePressure.bar(0.0, reference: .standardSeaLevel)
        XCTAssertEqual(zeroGauge.absolute.value(in: .bar), 1.01325, accuracy: 1e-12)
        XCTAssertEqual(Pressure.gauge(zeroGauge).asAbsolute.value(in: .pascal), 101_325.0, accuracy: 1e-9)
    }

    // MARK: - 2. Near-Critical & Sub-Triple Rejection Across All 9 Refrigerants

    func testNearCriticalAndSubTripleRejectedAllNineRefrigerants() throws {
        let thermo = try loadRealCoolProp()
        XCTAssertEqual(Refrigerant.allCases.count, 9)

        for ref in Refrigerant.allCases {
            let limits = try thermo.limits(for: ref)

            // Strictly above critical temperature => must throw (zero extrapolation)
            let aboveCritT = try Temperature.kelvin(limits.criticalTemp.value(in: .kelvin) + 5.0)
            XCTAssertThrowsError(
                try thermo.saturationPressures(refrigerant: ref, at: aboveCritT, reference: .dewPoint),
                "Expected out-of-bounds rejection above T_crit for \(ref.rawValue)"
            )

            // Strictly below triple temperature => must throw (zero extrapolation)
            let belowTripleT = try Temperature.kelvin(max(1.0, limits.tripleTemp.value(in: .kelvin) - 10.0))
            XCTAssertThrowsError(
                try thermo.saturationPressures(refrigerant: ref, at: belowTripleT, reference: .dewPoint),
                "Expected out-of-bounds rejection below T_triple for \(ref.rawValue)"
            )

            // Strictly above critical pressure => must throw
            let aboveCritP = try AbsolutePressure.pascal(limits.criticalPressure.value(in: .pascal) * 1.1)
            XCTAssertThrowsError(
                try thermo.saturationTemperatures(refrigerant: ref, at: aboveCritP),
                "Expected out-of-bounds rejection above P_crit for \(ref.rawValue)"
            )

            // Strictly below triple pressure => must throw
            let belowTripleP = try AbsolutePressure.pascal(limits.triplePressure.value(in: .pascal) * 0.5)
            XCTAssertThrowsError(
                try thermo.saturationTemperatures(refrigerant: ref, at: belowTripleP),
                "Expected out-of-bounds rejection below P_triple for \(ref.rawValue)"
            )
        }
    }

    // MARK: - 3. Inverted Temperatures, Zero Flow & M04 Temp-Cross Blockers

    func testInvertedTemperaturesZeroFlowAndTempCrossBlockers() throws {
        let thermo = try loadRealCoolProp()

        // M01: Tc == T0 and Tc < T0 => blocked
        for tcC in [-10.0, -15.0] {
            let res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: .R134a,
                    evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(tcC), reference: .dewPoint),
                    usefulSuperheat: try TemperatureDelta.kelvinDelta(5.0),
                    subcooling: try TemperatureDelta.kelvinDelta(0.0)
                ),
                thermo: thermo
            )
            XCTAssertEqual(res.status, .blocked, "M01 must block Tc=\(tcC) <= T0=-10")
            XCTAssertNil(res.output)
        }

        // M04: Condenser temperature cross (air outlet >= Tc) => blocked
        let m04Cross = M04HeatExchangerCalculator.calculate(
            input: M04HeatExchangerInput(
                mode: .fast,
                role: .condenser,
                refrigerant: .R134a,
                saturationTemp: try .celsius(40.0),
                tempReference: .dewPoint,
                heatDuty: .direct(try ThermalPower.kW(20.0)),
                secondaryFluid: M04SecondaryFluidSpec(
                    inletTemp: try .celsius(30.0),
                    outletTemp: try .celsius(42.0) // > Tc=40 C
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(m04Cross.status, .blocked)
        XCTAssertNil(m04Cross.output)

        // M06: Zero charge mass => blocked
        let m06Zero = M06VesselsAndOilCalculator.calculate(
            input: M06VesselsInput(
                mode: .fast,
                refrigerant: .R134a,
                systemRefrigerantCharge: try Mass.kg(0.0),
                maxDesignTemp: try .celsius(55.0)
            ),
            thermo: thermo
        )
        XCTAssertEqual(m06Zero.status, .blocked)
        XCTAssertNil(m06Zero.output)

        // M15: Inverted Tc <= T0 => blocked
        let waterProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            density: try Density.kgPerM3(999.0),
            specificHeatCapacity: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: 0.0013, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity(value: 0.58, unit: .wPerMK),
            freezeTemp: try .celsius(0.0),
            minValidTemp: try .celsius(1.0),
            maxValidTemp: try .celsius(30.0),
            sourceCitation: SourceCitation(sourceId: "nist-water", documentCode: "NIST")
        )
        let m15Inverted = M15ChillerAndIndustrialCalculator().calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R134a,
                evaporatingTemp: try .celsius(40.0),
                condensingTemp: try .celsius(10.0),
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try .celsius(12.0),
                    outletTemp: try .celsius(7.0),
                    verifiedProperties: waterProps
                ),
                coolingDuty: try ThermalPower.kW(10.0),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 20.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(m15Inverted.status, .blocked)
        XCTAssertTrue(m15Inverted.blockers.contains { $0.code == "M15_INVALID_TEMP_ORDER" })
    }

    // MARK: - 4. CanonicalJSON + SHA-256 Determinism & Non-Finite Rejection

    func testCanonicalJSONAndSHA256DeterminismAndNonFiniteRejection() throws {
        let thermo = try loadRealCoolProp()
        let r1 = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                subcooling: try TemperatureDelta.kelvinDelta(0.0)
            ),
            thermo: thermo
        )
        let r2 = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                subcooling: try TemperatureDelta.kelvinDelta(0.0)
            ),
            thermo: thermo
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let d1 = try CanonicalJSON.digest(jsonData: try encoder.encode(r1), excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        let d2 = try CanonicalJSON.digest(jsonData: try encoder.encode(r2), excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        XCTAssertEqual(d1, d2)
        XCTAssertEqual(d1.count, 64)

        // Extreme finite values encode deterministically
        struct ExtremeBox: Codable { let small: Double; let large: Double; let negZero: Double }
        let bBytes1 = try CanonicalJSON.encode(ExtremeBox(small: 1e-9, large: 1e9, negZero: -0.0))
        let bBytes2 = try CanonicalJSON.encode(ExtremeBox(small: 1e-9, large: 1e9, negZero: 0.0))
        XCTAssertEqual(PureSHA256.hex(of: bBytes1), PureSHA256.hex(of: bBytes2))

        // NaN / +Inf / -Inf must throw
        XCTAssertThrowsError(try CanonicalJSON.encode(ExtremeBox(small: .nan, large: 1.0, negZero: 0.0)))
        XCTAssertThrowsError(try CanonicalJSON.encode(ExtremeBox(small: 1.0, large: .infinity, negZero: 0.0)))
        XCTAssertThrowsError(try CanonicalJSON.encode(ExtremeBox(small: 1.0, large: -.infinity, negZero: 0.0)))
    }
}
