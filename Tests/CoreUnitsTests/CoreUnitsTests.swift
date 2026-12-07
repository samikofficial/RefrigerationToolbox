import Foundation
import XCTest
@testable import CoreUnits

final class CoreUnitsTests: XCTestCase {

    // MARK: - Pressure (`bar(a)` <-> `bar(g)` + AtmosphericReference)

    func testAbsoluteAndGaugePressureConversions() throws {
        let pAbs = try AbsolutePressure.bar(10.1325)
        XCTAssertEqual(pAbs.value(in: .bar), 10.1325, accuracy: 1e-9)
        XCTAssertEqual(pAbs.value(in: .kilopascal), 1013.25, accuracy: 1e-6)
        XCTAssertEqual(pAbs.value(in: .megapascal), 1.01325, accuracy: 1e-9)
        XCTAssertEqual(pAbs.value(in: .pascal), 1_013_250.0, accuracy: 1e-3)

        let pGaugeStd = pAbs.gauge(relativeTo: .standardSeaLevel)
        XCTAssertEqual(pGaugeStd.value(in: .bar), 9.11925, accuracy: 1e-9)
        XCTAssertEqual(pGaugeStd.absolute.value(in: .bar), 10.1325, accuracy: 1e-9)

        // Custom high-altitude reference (e.g. 0.90 bar(a))
        let mountainRef = try AtmosphericReference.barAbs(0.90)
        let pGaugeMountain = pAbs.gauge(relativeTo: mountainRef)
        XCTAssertEqual(pGaugeMountain.value(in: .bar), 9.2325, accuracy: 1e-9)
        XCTAssertEqual(pGaugeMountain.absolute.value(in: .bar), 10.1325, accuracy: 1e-9)
    }

    func testPressureArithmeticAndVacuumGuard() throws {
        let pEvap = try AbsolutePressure.bar(2.0)
        let pCond = try AbsolutePressure.bar(12.0)
        let delta = pCond - pEvap
        XCTAssertEqual(delta.value(in: .bar), 10.0, accuracy: 1e-9)

        let drop = try PressureDelta.nonNegative(value: 0.25, unit: .bar)
        let reduced = try pEvap - drop
        XCTAssertEqual(reduced.value(in: .bar), 1.75, accuracy: 1e-9)

        // Valid slight vacuum in bar(g)
        let vacuum = try GaugePressure.bar(-0.5, reference: .standardSeaLevel)
        XCTAssertEqual(vacuum.absolute.value(in: .bar), 0.51325, accuracy: 1e-9)

        // Mismatched atmospheric reference subtraction must throw
        let g1 = try GaugePressure.bar(5.0, reference: .standardSeaLevel)
        let g2 = try GaugePressure.bar(5.0, reference: try .barAbs(0.95))
        XCTAssertThrowsError(try g1 - g2) { error in
            XCTAssertEqual(error as? UnitError, .mismatchedAtmosphericReference)
        }
    }

    func testPressureBoundaryErrors() throws {
        XCTAssertThrowsError(try AbsolutePressure.bar(0.0)) { error in
            XCTAssertEqual(error as? UnitError, .nonPositiveAbsolutePressure(pascal: 0.0))
        }
        XCTAssertThrowsError(try AbsolutePressure.pascal(-10.0))
        XCTAssertThrowsError(try AbsolutePressure.bar(.nan))
        XCTAssertThrowsError(try AbsolutePressure.bar(.infinity))
        // Post-conversion overflow to +infinity must throw nonFiniteValue
        XCTAssertThrowsError(try AbsolutePressure.MPa(1e305)) { error in
            XCTAssertEqual(error as? UnitError, .nonFiniteValue(quantity: "AbsolutePressure"))
        }

        // -1.01325 bar(g) => 0 Pa(a), invalid
        XCTAssertThrowsError(try GaugePressure.bar(-1.01325, reference: .standardSeaLevel))
        XCTAssertThrowsError(try GaugePressure.bar(-1.5, reference: .standardSeaLevel))
        XCTAssertThrowsError(try PressureDelta.nonNegative(value: -0.1, unit: .bar))

        // Subtracting pressure delta below 0 Pa(a) must throw
        let lowP = try AbsolutePressure.bar(0.5)
        let bigDrop = try PressureDelta.bar(0.6)
        XCTAssertThrowsError(try lowP - bigDrop)
    }

    // MARK: - Temperature (`°C` <-> `K` <-> `ΔK`)

    func testTemperatureAndDeltaConversions() throws {
        let tEvap = try Temperature.celsius(-10.0)
        XCTAssertEqual(tEvap.value(in: .kelvin), 263.15, accuracy: 1e-9)
        XCTAssertEqual(tEvap.value(in: .fahrenheit), 14.0, accuracy: 1e-9)

        let superheat = try TemperatureDelta.nonNegative(value: 10.0, unit: .kelvinDelta)
        XCTAssertEqual(superheat.value(in: .celsiusDelta), 10.0, accuracy: 1e-9)
        XCTAssertEqual(superheat.value(in: .fahrenheitDelta), 18.0, accuracy: 1e-9)

        let tSuction = try tEvap + superheat
        XCTAssertEqual(tSuction.value(in: .celsius), 0.0, accuracy: 1e-9)

        let tCond = try Temperature.celsius(45.0)
        let lift = tCond - tEvap
        XCTAssertEqual(lift.value(in: .kelvinDelta), 55.0, accuracy: 1e-9)

        let subcooled = try tCond - (try TemperatureDelta.kelvinDelta(3.0))
        XCTAssertEqual(subcooled.value(in: .celsius), 42.0, accuracy: 1e-9)
    }

    func testTemperatureBoundaryErrors() throws {
        XCTAssertThrowsError(try Temperature.kelvin(0.0)) { error in
            XCTAssertEqual(error as? UnitError, .belowAbsoluteZero(kelvin: 0.0))
        }
        XCTAssertThrowsError(try Temperature.celsius(-273.15))
        XCTAssertThrowsError(try Temperature.celsius(-300.0))
        XCTAssertThrowsError(try Temperature.kelvin(.nan))
        XCTAssertThrowsError(try TemperatureDelta.nonNegative(value: -1.0, unit: .kelvinDelta))

        let nearZero = try Temperature.kelvin(5.0)
        let drop = try TemperatureDelta.kelvinDelta(5.0)
        XCTAssertThrowsError(try nearZero - drop)
    }

    // MARK: - Thermodynamic, Flow, Power & Energy Quantities

    func testThermodynamicAndPowerArithmetic() throws {
        let mDot = try MassFlow.kgPerHour(228.0) // 0.063333... kg/s
        XCTAssertEqual(mDot.value(in: .kgPerSecond), 228.0 / 3600.0, accuracy: 1e-9)

        let h1 = try Enthalpy.kJPerKg(410.0)
        let h4 = try Enthalpy.kJPerKg(256.3)
        let q0Specific = h1 - h4
        XCTAssertEqual(q0Specific.value(in: .kilojoulePerKg), 153.7, accuracy: 1e-9)

        let q0 = mDot * q0Specific
        XCTAssertEqual(q0.value(in: .kilowatt), (228.0 / 3600.0) * 153.7, accuracy: 1e-6)

        let pEl = try ElectricalPower.kW(4.01)
        let cop = try q0 / pEl
        XCTAssertEqual(cop.rawValue, q0.value(in: .kilowatt) / 4.01, accuracy: 1e-6)

        let zeroEl = try ElectricalPower.kW(0.0)
        XCTAssertThrowsError(try q0 / zeroEl) { error in
            XCTAssertEqual(error as? UnitError, .divisionByZero(quantity: "COP (ElectricalPower == 0)"))
        }

        let pMech = try MechanicalPower.kW(3.5)
        let copTh = try q0 / pMech
        XCTAssertGreaterThan(copTh.rawValue, cop.rawValue)

        // Energy & tariff
        let runtime = try TimeDuration.hours(100.0)
        let eEl = pEl * runtime
        XCTAssertEqual(eEl.value(in: .kilowattHour), 401.0, accuracy: 1e-9)
        let rate = try EnergyCostRate(perKWh: 6.5, currency: .rub)
        let cost = try rate.cost(for: eEl)
        XCTAssertEqual(cost.amount, 2606.5, accuracy: 1e-6)
        XCTAssertEqual(cost.currency, .rub)

        // GOST 8.417-2002 / International Table kcal/h: 1000 kcal/h == 1.163 kW exact
        let kcalDuty = try ThermalPower(value: 1000.0, unit: .kcalPerHour)
        XCTAssertEqual(kcalDuty.value(in: .kilowatt), 1.163, accuracy: 1e-12)
        let uKcal = try HeatTransferCoeff(value: 100.0, unit: .kcalPerM2hK)
        XCTAssertEqual(uKcal.value(in: .wPerM2K), 116.3, accuracy: 1e-12)

        // ThermalResistance & fouling factor (WV / SQD)
        let uClean = try HeatTransferCoeff.wPerM2K(1_000.0)
        let rFouling = try ThermalResistance.m2KPerWatt(0.00004)
        let uFouled = try uClean.applyingFouling(rFouling)
        XCTAssertEqual(uFouled.value(in: .wPerM2K), 1.0 / (0.001 + 0.00004), accuracy: 1e-9)
        XCTAssertThrowsError(try ThermalResistance.m2KPerWatt(-0.0001))
    }

    func testAdditionalModuleQuantitiesAndValidation() throws {
        // Valve Kv <-> Cv
        let kv = try FlowCoefficient.kv(1.0)
        XCTAssertEqual(kv.value(in: .cv), 1.156099, accuracy: 1e-4)

        // TR TS 032/2013 PS * V
        let ps = try GaugePressure.bar(25.0, reference: .standardSeaLevel)
        let vol = try Volume.liter(100.0)
        let psv = ps * vol
        XCTAssertEqual(psv.value(in: .barGaugeLiter), 2500.0, accuracy: 1e-9)
        XCTAssertEqual(psv.value(in: .megapascalCubicMeter), 0.25, accuracy: 1e-9)

        // Sound pressure logarithmic combination
        let l1 = try SoundPressureLevel.dBA(60.0)
        let l2 = try SoundPressureLevel.dBA(60.0)
        let combined = SoundPressureLevel.combine([l1, l2])
        XCTAssertNotNil(combined)
        XCTAssertEqual(combined?.value(in: .dBA) ?? 0.0, 63.0102999566, accuracy: 1e-6)

        // Bounded quantities
        XCTAssertThrowsError(try VaporQuality(fraction: -0.01))
        XCTAssertThrowsError(try VaporQuality(fraction: 1.01))
        XCTAssertThrowsError(try Percentage(percent: -1.0))
        XCTAssertThrowsError(try Percentage(percent: 100.1))
        XCTAssertThrowsError(try MassFlow.kgPerSecond(-0.1))
        XCTAssertThrowsError(try Density.kgPerM3(0.0))
        XCTAssertThrowsError(try Length.meter(-1.0))
        XCTAssertThrowsError(try Frequency.hz(0.0))
        XCTAssertThrowsError(try Voltage.volts(0.0))
        XCTAssertThrowsError(try ElectricCurrent.amperes(-0.5))
    }

    // MARK: - Codable Round-Trip & Decoding Validation

    func testCodableRoundTripAndInvalidPayloadRejection() throws {
        let original = try AbsolutePressure.bar(14.5)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AbsolutePressure.self, from: data)
        XCTAssertEqual(decoded.value(in: .bar), 14.5, accuracy: 1e-9)

        let invalidTempJSON = Data(#"{"value": -5.0, "unit": "K"}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(Temperature.self, from: invalidTempJSON))

        let invalidGaugeJSON = Data(
            #"{"value": -200000.0, "unit": "Pa(g)", "reference": {"pressure": {"value": 101325.0, "unit": "Pa(a)"}}}"#.utf8
        )
        XCTAssertThrowsError(try JSONDecoder().decode(GaugePressure.self, from: invalidGaugeJSON))

        let negativeTariffJSON = Data(#"{"perKWh": -5.0, "currency": "RUB"}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(EnergyCostRate.self, from: negativeTariffJSON))

        let overflowPowerJSON = Data(#"{"value": 1e308, "unit": "kW"}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(ElectricalPower.self, from: overflowPowerJSON))
    }

    // MARK: - Extended Quantities (Phase 4: M11-M15)

    func testExtendedQuantitiesConversionsAndValidation() throws {
        // Angle
        let listAngle = try Angle.degrees(15.0)
        XCTAssertEqual(listAngle.value(in: .radian), .pi / 12.0, accuracy: 1e-9)
        XCTAssertThrowsError(try Angle.degrees(-0.1))
        XCTAssertThrowsError(try Angle.radians(.nan))

        // KinematicViscosity
        let oilVisc = try KinematicViscosity.cSt(32.0)
        XCTAssertEqual(oilVisc.value(in: .squareMeterPerSecond), 32e-6, accuracy: 1e-12)
        XCTAssertEqual(oilVisc.value(in: .squareMillimeterPerSecond), 32.0, accuracy: 1e-9)
        XCTAssertThrowsError(try KinematicViscosity.cSt(0.0))
        XCTAssertThrowsError(try KinematicViscosity.cSt(-5.0))

        // PowerFactor
        let pf = try PowerFactor(rawValue: 0.85)
        XCTAssertEqual(pf.rawValue, 0.85, accuracy: 1e-9)
        XCTAssertThrowsError(try PowerFactor(rawValue: 0.0))
        XCTAssertThrowsError(try PowerFactor(rawValue: -0.5))
        XCTAssertThrowsError(try PowerFactor(rawValue: 1.01))
        let invalidPFJSON = Data("1.05".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(PowerFactor.self, from: invalidPFJSON))

        // ElectricalResistivity
        let cuRes = try ElectricalResistivity.ohmSquareMillimeterPerMeter(0.0175)
        XCTAssertEqual(cuRes.value(in: .ohmMeter), 1.75e-8, accuracy: 1e-15)
        XCTAssertThrowsError(try ElectricalResistivity.ohmMeter(0.0))

        // ThermalDiffusivity
        let k = try ThermalConductivity(value: 1.5, unit: .wPerMK)
        let rho = try Density.kgPerM3(1000.0)
        let cp = try SpecificHeatCapacity(value: 2.0, unit: .kilojoulePerKgK)
        let alpha = try ThermalDiffusivity.from(thermalConductivity: k, density: rho, specificHeatCapacity: cp)
        XCTAssertEqual(alpha.value(in: .squareMeterPerSecond), 7.5e-7, accuracy: 1e-13)
        XCTAssertThrowsError(try ThermalDiffusivity.squareMeterPerSecond(0.0))
    }
}
