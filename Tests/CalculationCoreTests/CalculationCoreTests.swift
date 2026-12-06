import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine
import XCTest

// MARK: - Deterministic Analytical Stub for CalculationCoreTests

private final class StubCycleCoolPropBridge: CoolPropBridgeProtocol, @unchecked Sendable {
    let backendIdentifier: String = "stub-calc-core-test-double"

    private struct FluidParams {
        let a: Double
        let b: Double
        let glideK: Double
        let hLiq0C: Double // kJ/kg
        let hfg0C: Double  // kJ/kg
        let cpVap: Double  // kJ/(kg·K)
        let cpLiq: Double  // kJ/(kg·K)
        let rhoVapScale: Double
        let limits: RefrigerantLimits
    }

    private func params(for fluidName: String) throws -> FluidParams {
        switch fluidName {
        case "R134a":
            return FluidParams(
                a: 9.75, b: 2450.0, glideK: 0.0,
                hLiq0C: 200.0, hfg0C: 198.0, cpVap: 0.90, cpLiq: 1.35, rhoVapScale: 3.5,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-103.0),
                    triplePressure: try .bar(0.004),
                    criticalTemp: try .celsius(101.0),
                    criticalPressure: try .bar(40.5),
                    maxTemp: try .celsius(180.0),
                    maxPressure: try .bar(700.0)
                )
            )
        case "R448A":
            return FluidParams(
                a: 10.10, b: 2290.0, glideK: 4.5,
                hLiq0C: 200.0, hfg0C: 210.0, cpVap: 0.95, cpLiq: 1.40, rhoVapScale: 4.2,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-100.0),
                    triplePressure: try .bar(0.005),
                    criticalTemp: try .celsius(82.0),
                    criticalPressure: try .bar(46.0),
                    maxTemp: try .celsius(175.0),
                    maxPressure: try .bar(500.0)
                )
            )
        default:
            return FluidParams(
                a: 10.0, b: 2350.0, glideK: 0.0,
                hLiq0C: 200.0, hfg0C: 200.0, cpVap: 0.90, cpLiq: 1.40, rhoVapScale: 4.0,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-100.0),
                    triplePressure: try .bar(0.005),
                    criticalTemp: try .celsius(90.0),
                    criticalPressure: try .bar(45.0),
                    maxTemp: try .celsius(175.0),
                    maxPressure: try .bar(500.0)
                )
            )
        }
    }

    func limits(for coolPropFluidName: String) throws -> RefrigerantLimits {
        try params(for: coolPropFluidName).limits
    }

    func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature) {
        let p = try params(for: coolPropFluidName)
        let pBar = pressure.value(in: .bar)
        let tBubbleK = p.b / (p.a - log(pBar))
        let tDewK = tBubbleK + p.glideK
        return (try .kelvin(tBubbleK), try .kelvin(tDewK))
    }

    func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure {
        let p = try params(for: coolPropFluidName)
        let tK = temperature.value(in: .kelvin)
        let tBubbleK = tK - quality.fraction * p.glideK
        let pBar = exp(p.a - p.b / tBubbleK)
        return try .bar(pBar)
    }

    func stateFromPT(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> BridgeStatePayload {
        let p = try params(for: coolPropFluidName)
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let tC = temperature.value(in: .celsius)
        let tDewC = sat.dew.value(in: .celsius)
        let tBubC = sat.bubble.value(in: .celsius)
        let pBar = pressure.value(in: .bar)

        if temperature >= sat.dew {
            let h = p.hLiq0C + p.hfg0C + 0.35 * tDewC + p.cpVap * (tC - tDewC)
            let s = 1.7 + 0.003 * (tC - tDewC) - 0.15 * log(max(0.1, pBar))
            let rho = max(1.0, p.rhoVapScale * pBar * (273.15 / temperature.value(in: .kelvin)))
            return BridgeStatePayload(
                pressure: pressure,
                temperature: temperature,
                enthalpy: try .kJPerKg(h),
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(rho),
                quality: nil,
                phase: .superheatedVapor
            )
        } else {
            let h = p.hLiq0C + p.cpLiq * tC
            let s = 1.0 + 0.004 * tC
            return BridgeStatePayload(
                pressure: pressure,
                temperature: temperature,
                enthalpy: try .kJPerKg(h),
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(1150.0),
                quality: nil,
                phase: .subcooledLiquid
            )
        }
    }

    func stateFromPH(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> BridgeStatePayload {
        let p = try params(for: coolPropFluidName)
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let hVal = enthalpy.value(in: .kilojoulePerKg)
        let hLiq = p.hLiq0C + p.cpLiq * sat.bubble.value(in: .celsius)
        let hVap = p.hLiq0C + p.hfg0C + 0.35 * sat.dew.value(in: .celsius)
        let pBar = pressure.value(in: .bar)

        if hVal >= hVap {
            let dt = (hVal - hVap) / p.cpVap
            let t = try Temperature.kelvin(sat.dew.value(in: .kelvin) + dt)
            let s = 1.7 + 0.003 * dt - 0.15 * log(max(0.1, pBar))
            return BridgeStatePayload(
                pressure: pressure,
                temperature: t,
                enthalpy: enthalpy,
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(max(1.0, p.rhoVapScale * pBar)),
                quality: nil,
                phase: .superheatedVapor
            )
        } else if hVal <= hLiq {
            let dt = (hVal - hLiq) / p.cpLiq
            let t = try Temperature.kelvin(sat.bubble.value(in: .kelvin) + dt)
            return BridgeStatePayload(
                pressure: pressure,
                temperature: t,
                enthalpy: enthalpy,
                entropy: try .kJPerKgK(1.0),
                density: try .kgPerM3(1150.0),
                quality: nil,
                phase: .subcooledLiquid
            )
        } else {
            let q = (hVal - hLiq) / max(1e-6, hVap - hLiq)
            let t = try Temperature.kelvin(sat.bubble.value(in: .kelvin) + q * p.glideK)
            return BridgeStatePayload(
                pressure: pressure,
                temperature: t,
                enthalpy: enthalpy,
                entropy: try .kJPerKgK(1.0 + 0.7 * q),
                density: try .kgPerM3(40.0),
                quality: try VaporQuality(fraction: q),
                phase: .twoPhase
            )
        }
    }

    func stateFromPS(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> BridgeStatePayload {
        let p = try params(for: coolPropFluidName)
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let pBar = pressure.value(in: .bar)
        let sBase = 1.7 - 0.15 * log(max(0.1, pBar))
        let dt = max(5.0, (entropy.value(in: .kilojoulePerKgK) - sBase) / 0.003)
        let t = try Temperature.kelvin(sat.dew.value(in: .kelvin) + dt)
        let h = p.hLiq0C + p.hfg0C + 0.35 * sat.dew.value(in: .celsius) + p.cpVap * dt
        return BridgeStatePayload(
            pressure: pressure,
            temperature: t,
            enthalpy: try .kJPerKg(h),
            entropy: entropy,
            density: try .kgPerM3(max(1.0, p.rhoVapScale * pBar)),
            quality: nil,
            phase: .superheatedVapor
        )
    }

    func stateFromTQ(
        coolPropFluidName: String,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let pres = try saturationPressure(coolPropFluidName: coolPropFluidName, at: temperature, quality: quality)
        return try stateFromPQ(coolPropFluidName: coolPropFluidName, pressure: pres, quality: quality)
    }

    func stateFromPQ(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let p = try params(for: coolPropFluidName)
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let q = quality.fraction
        let t = try Temperature.kelvin(sat.bubble.value(in: .kelvin) + q * p.glideK)
        let hLiq = p.hLiq0C + p.cpLiq * sat.bubble.value(in: .celsius)
        let hVap = p.hLiq0C + p.hfg0C + 0.35 * sat.dew.value(in: .celsius)
        let h = hLiq + q * (hVap - hLiq)
        let pBar = pressure.value(in: .bar)
        let s = 1.0 + 0.004 * sat.bubble.value(in: .celsius) + q * (0.7 - 0.15 * log(max(0.1, pBar)))
        let rho = q < 0.5 ? 1150.0 : max(1.0, p.rhoVapScale * pBar)
        return BridgeStatePayload(
            pressure: pressure,
            temperature: t,
            enthalpy: try .kJPerKg(h),
            entropy: try .kJPerKgK(s),
            density: try .kgPerM3(rho),
            quality: quality,
            phase: .twoPhase
        )
    }
}

final class CalculationCoreTests: XCTestCase {
    // MARK: - M01 Cycle Tests

    func testM01FastModeZeotropicGlideAndMechanicalVsElectricalPower() throws {
        let thermo = CoolPropThermoEngine(bridge: StubCycleCoolPropBridge())
        let input = M01CycleInput(
            mode: .fast,
            refrigerant: .R448A,
            evaporationSpec: .temperature(try .celsius(-10), reference: nil),
            condensationSpec: .temperature(try .celsius(45), reference: nil),
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            targetCoolingCapacity: try .kW(10.0)
        )

        let result = M01CycleCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(result.isValid)
        XCTAssertNotEqual(result.status, .blocked)
        guard let output = result.output else {
            return XCTFail("Expected M01 output in Fast Mode")
        }

        XCTAssertEqual(output.referenceUsedForEvap, .dewPoint)
        XCTAssertEqual(output.referenceUsedForCond, .dewPoint)
        XCTAssertGreaterThan(output.evapSaturation.glide.value(in: .kelvinDelta), 0.0)
        XCTAssertNotNil(output.isentropicCompressionPower)
        // Fast Mode without electromechanicalEfficiency must leave electricalPowerInput nil
        XCTAssertNil(output.electricalPowerInput)
        XCTAssertNil(output.copEffective)
        XCTAssertGreaterThan(output.copTheoretical.rawValue, 1.0)
        XCTAssertFalse(result.trace.assumptions.isEmpty)
        XCTAssertFalse(result.trace.steps.isEmpty)
    }

    func testM01DetailedModeBlocksMissingRequiredParameters() throws {
        let thermo = CoolPropThermoEngine(bridge: StubCycleCoolPropBridge())
        let input = M01CycleInput(
            mode: .detailed,
            refrigerant: .R134a,
            evaporationSpec: .temperature(try .celsius(-10), reference: nil),
            condensationSpec: .temperature(try .celsius(45), reference: .dewPoint),
            usefulSuperheat: try .kelvinDelta(10),
            subcooling: try .kelvinDelta(0)
        )

        let result = M01CycleCalculator.calculate(input: input, thermo: thermo)
        XCTAssertFalse(result.isValid)
        XCTAssertEqual(result.status, .blocked)
        XCTAssertNil(result.output)
        XCTAssertFalse(result.blockers.isEmpty)
    }

    func testM01DetailedModeProducesElectricalPowerWhenEfficiencyProvided() throws {
        let thermo = CoolPropThermoEngine(bridge: StubCycleCoolPropBridge())
        let input = M01CycleInput(
            mode: .detailed,
            refrigerant: .R134a,
            evaporationSpec: .temperature(try .celsius(-10), reference: .dewPoint),
            condensationSpec: .temperature(try .celsius(45), reference: .dewPoint),
            usefulSuperheat: try .kelvinDelta(8),
            suctionLineSuperheat: try .kelvinDelta(2),
            subcooling: try .kelvinDelta(3),
            targetCoolingCapacity: try .kW(10.0),
            isentropicEfficiency: try Percentage(percent: 72),
            electromechanicalEfficiency: try Percentage(percent: 90),
            suctionPressureDrop: try .bar(0.05),
            dischargePressureDrop: try .bar(0.1)
        )

        let result = M01CycleCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(result.isValid)
        XCTAssertNotNil(result.output?.shaftPower)
        XCTAssertNotNil(result.output?.electricalPowerInput)
        XCTAssertNotNil(result.output?.copEffective)
    }

    // MARK: - M02 Cold Room Load Tests (data/golden/m02_cold_room_cases.json)

    func testM02GoldenCase001MeatColdRoomAndCase002Freezer() throws {
        // case_001: 6.0 x 5.0 x 3.6 m, t_room=+5C, t_ambient=+32C, 100mm PUR, 4000 kg/day meat
        let meatSpec = ProductThermalSpec(
            name: "Meat (chilled)",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae_handbook_2022"
        )
        let case001 = M02ColdRoomInput(
            mode: .fast,
            length: try Length(value: 6.0, unit: .meter),
            width: try Length(value: 5.0, unit: .meter),
            height: try Length(value: 3.6, unit: .meter),
            chamberAirTemp: try .celsius(5.0),
            chamberRelativeHumidity: try Percentage(percent: 80),
            ambientTemp: try .celsius(32.0),
            ambientRelativeHumidity: try Percentage(percent: 55),
            floorAmbientTemp: try .celsius(10.0),
            insulatedFloor: true,
            insulationThickness: try Length(value: 100, unit: .millimeter),
            productDailyTurnover: try Mass(value: 4000, unit: .kilogram),
            storedProductMass: try Mass(value: 20_000, unit: .kilogram),
            productIncomingTemp: try .celsius(10.0),
            productTargetTemp: try .celsius(5.0),
            productSpec: meatSpec,
            lightingPower: try .watt(240),
            evaporatorFanPower: try .watt(210),
            peopleCount: 2,
            compressorRuntimeHoursPerDay: try TimeDuration(value: 17.3, unit: .hour)
        )

        let res1 = M02ColdRoomLoadCalculator.calculate(input: case001)
        XCTAssertTrue(res1.isValid)
        guard let out1 = res1.output else {
            return XCTFail("Expected M02 case_001 output")
        }
        XCTAssertGreaterThan(out1.q1Transmission.value(in: .kilowatt), 0.4)
        XCTAssertGreaterThan(out1.q2ProductCooling.value(in: .kilowatt), 0.5)
        XCTAssertEqual(out1.q2Respiration.value(in: .kilowatt), 0.0, accuracy: 1e-9)
        XCTAssertGreaterThan(out1.requiredEquipmentCapacity.value(in: .kilowatt), 1.5)
        XCTAssertLessThan(out1.requiredEquipmentCapacity.value(in: .kilowatt), 5.0)

        // case_002: 10.0 x 8.0 x 4.0 m, t_room=-20C, t_ambient=+28C, 150mm, 2000 kg/day fish_frozen, electric defrost
        let fishSpec = ProductThermalSpec(
            name: "Fish (frozen)",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.60, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: try SpecificHeatCapacity(value: 1.88, unit: .kilojoulePerKgK),
            freezingPoint: try .celsius(-2.0),
            latentHeatOfFreezing: try .kJPerKg(267.0),
            sourceId: "ashrae_handbook_2022"
        )
        let case002 = M02ColdRoomInput(
            mode: .fast,
            length: try Length(value: 10.0, unit: .meter),
            width: try Length(value: 8.0, unit: .meter),
            height: try Length(value: 4.0, unit: .meter),
            chamberAirTemp: try .celsius(-20.0),
            chamberRelativeHumidity: try Percentage(percent: 85),
            ambientTemp: try .celsius(28.0),
            ambientRelativeHumidity: try Percentage(percent: 60),
            floorAmbientTemp: try .celsius(10.0),
            insulatedFloor: true,
            insulationThickness: try Length(value: 150, unit: .millimeter),
            productDailyTurnover: try Mass(value: 2000, unit: .kilogram),
            storedProductMass: try Mass(value: 0, unit: .kilogram),
            productIncomingTemp: try .celsius(3.0),
            productTargetTemp: try .celsius(-20.0),
            productSpec: fishSpec,
            lightingPower: try .watt(300),
            evaporatorFanPower: try .watt(400),
            peopleCount: 1,
            defrostPower: try .watt(3600),
            defrostCyclesPerDay: 4,
            defrostDurationPerCycle: try TimeDuration(value: 30, unit: .minute),
            compressorRuntimeHoursPerDay: try TimeDuration(value: 18.0, unit: .hour)
        )

        let res2 = M02ColdRoomLoadCalculator.calculate(input: case002)
        XCTAssertTrue(res2.isValid)
        guard let out2 = res2.output else {
            return XCTFail("Expected M02 case_002 output")
        }
        XCTAssertGreaterThan(out2.q2ProductCooling.value(in: .kilowatt), 6.0)
        XCTAssertGreaterThan(out2.q5Defrost.value(in: .kilowatt), 0.0)
        XCTAssertGreaterThan(out2.requiredEquipmentCapacity.value(in: .kilowatt), 10.0)
    }

    func testM02WinterBoundaryDoesNotSubtractHeatLossFromQ2() throws {
        let meatSpec = ProductThermalSpec(
            name: "Meat",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae"
        )
        let winterInput = M02ColdRoomInput(
            mode: .fast,
            length: try Length(value: 5.0, unit: .meter),
            width: try Length(value: 4.0, unit: .meter),
            height: try Length(value: 3.0, unit: .meter),
            chamberAirTemp: try .celsius(5.0),
            chamberRelativeHumidity: try Percentage(percent: 80),
            ambientTemp: try .celsius(-15.0),
            ambientRelativeHumidity: try Percentage(percent: 75),
            floorAmbientTemp: try .celsius(-5.0),
            insulatedFloor: true,
            insulationThickness: try Length(value: 100, unit: .millimeter),
            productDailyTurnover: try Mass(value: 1000, unit: .kilogram),
            storedProductMass: try Mass(value: 5000, unit: .kilogram),
            productIncomingTemp: try .celsius(12.0),
            productTargetTemp: try .celsius(5.0),
            productSpec: meatSpec,
            lightingPower: try .watt(150),
            evaporatorFanPower: try .watt(200),
            allowWinterHeatLossCredit: false
        )

        let res = M02ColdRoomLoadCalculator.calculate(input: winterInput)
        XCTAssertTrue(res.isValid)
        guard let out = res.output else {
            return XCTFail("Expected M02 winter output")
        }
        XCTAssertLessThan(out.q1RawTransmission.value(in: .kilowatt), 0.0)
        XCTAssertEqual(out.q1Transmission.value(in: .kilowatt), 0.0, accuracy: 1e-12)
    }

    func testM02DetailedModeBlocksMissingConductivity() throws {
        let meatSpec = ProductThermalSpec(
            name: "Meat",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae"
        )
        let input = M02ColdRoomInput(
            mode: .detailed,
            length: try Length(value: 5.0, unit: .meter),
            width: try Length(value: 4.0, unit: .meter),
            height: try Length(value: 3.0, unit: .meter),
            chamberAirTemp: try .celsius(5.0),
            chamberRelativeHumidity: try Percentage(percent: 80),
            ambientTemp: try .celsius(30.0),
            ambientRelativeHumidity: try Percentage(percent: 55),
            insulationThickness: try Length(value: 100, unit: .millimeter),
            productDailyTurnover: try Mass(value: 1000, unit: .kilogram),
            storedProductMass: try Mass(value: 5000, unit: .kilogram),
            productIncomingTemp: try .celsius(10.0),
            productTargetTemp: try .celsius(5.0),
            productSpec: meatSpec,
            lightingPower: try .watt(150),
            evaporatorFanPower: try .watt(200)
        )

        let res = M02ColdRoomLoadCalculator.calculate(input: input)
        XCTAssertFalse(res.isValid)
        XCTAssertEqual(res.status, .blocked)
        XCTAssertNil(res.output)
    }

    // MARK: - M03 Compressor Selection Tests

    private func makeSyntheticCandidate() throws -> M03CompressorCandidateData {
        let sha = String(repeating: "a", count: 64)
        let src = try DataSourceRecord(
            sourceId: "bitzer_test_src",
            title: "Synthetic EN 12900 Test Data",
            publisher: "BITZER",
            documentCode: "KP-180-0",
            version: "7.0",
            publishedDate: "2024-10-18",
            retrievedDate: "2026-12-06",
            sha256: sha,
            verificationStatus: .verified
        )
        let comp = try CompressorRecord(
            compressorId: "comp-test-4ces",
            manufacturer: .bitzer,
            series: "ECOLINE",
            model: "4CES-6Y-40S",
            compressorType: .reciprocatingSemihermetic,
            motorVersion: .m2,
            sourceId: src.sourceId
        )
        let zone = try EnvelopeZoneRecord(
            zoneId: "z-main",
            envelopeId: "env-test",
            zoneKind: .unrestricted,
            vertices: [
                EnvelopeVertex(vertexOrder: 1, tEvap: try .celsius(-25), tCond: try .celsius(20)),
                EnvelopeVertex(vertexOrder: 2, tEvap: try .celsius(12), tCond: try .celsius(20)),
                EnvelopeVertex(vertexOrder: 3, tEvap: try .celsius(12), tCond: try .celsius(62)),
                EnvelopeVertex(vertexOrder: 4, tEvap: try .celsius(-25), tCond: try .celsius(62))
            ]
        )
        let env = try OperatingEnvelopeRecord(
            envelopeId: "env-test",
            compressorId: comp.compressorId,
            refrigerant: .r134a,
            nominalFrequency: try Frequency(value: 50, unit: .hertz),
            refTempType: .dewPoint,
            minSuctionSuperheat: try .kelvinDelta(5),
            sourceId: src.sourceId,
            zones: [zone]
        )
        let capPoly = try PolynomialRecord(
            polynomialId: "poly-cap",
            compressorId: comp.compressorId,
            refrigerant: .r134a,
            nominalFrequency: try Frequency(value: 50, unit: .hertz),
            ratingStandard: .en12900,
            ratingConditionCode: "EN12900_TSG20C_SC0K",
            refTempType: .dewPoint,
            polyTempUnit: .celsius,
            polyOutputUnit: .kilowatt,
            suctionCondition: .suctionGasTemperature(try .celsius(20)),
            ratingSubcooling: try .kelvinDelta(0),
            metricType: .coolingCapacity,
            coefficients: try PolynomialCoefficients(c1: 15.0, c2: 0.3, c3: -0.05, c4: 0, c5: 0, c6: 0, c7: 0, c8: 0, c9: 0, c10: 0),
            tEvapMin: try .celsius(-25),
            tEvapMax: try .celsius(12),
            tCondMin: try .celsius(20),
            tCondMax: try .celsius(62),
            sourceId: src.sourceId
        )
        let pwrPoly = try PolynomialRecord(
            polynomialId: "poly-pwr",
            compressorId: comp.compressorId,
            refrigerant: .r134a,
            nominalFrequency: try Frequency(value: 50, unit: .hertz),
            ratingStandard: .en12900,
            ratingConditionCode: "EN12900_TSG20C_SC0K",
            refTempType: .dewPoint,
            polyTempUnit: .celsius,
            polyOutputUnit: .kilowatt,
            suctionCondition: .suctionGasTemperature(try .celsius(20)),
            ratingSubcooling: try .kelvinDelta(0),
            metricType: .powerInput,
            coefficients: try PolynomialCoefficients(c1: 2.0, c2: -0.02, c3: 0.04, c4: 0, c5: 0, c6: 0, c7: 0, c8: 0, c9: 0, c10: 0),
            tEvapMin: try .celsius(-25),
            tEvapMax: try .celsius(12),
            tCondMin: try .celsius(20),
            tCondMax: try .celsius(62),
            sourceId: src.sourceId
        )
        return M03CompressorCandidateData(
            compressor: comp,
            envelope: env,
            capacityPolynomial: capPoly,
            powerPolynomial: pwrPoly,
            dataSource: src
        )
    }

    func testM03SelectsValidCandidateAndRejectsOutOfEnvelope() throws {
        let thermo = CoolPropThermoEngine(bridge: StubCycleCoolPropBridge())
        let candidate = try makeSyntheticCandidate()

        // 1. Inside envelope & polynomial bounds: (-10 °C, 45 °C)
        let validInput = M03SelectionInput(
            mode: .fast,
            refrigerant: .R134a,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            suctionCondition: .suctionGasTemperature(try .celsius(20)),
            subcooling: try .kelvinDelta(0),
            requiredCapacity: try .kW(9.5),
            supplyFrequency: try Frequency(value: 50, unit: .hertz),
            candidates: [candidate]
        )

        let res1 = M03CompressorSelector.select(input: validInput, thermo: thermo)
        XCTAssertTrue(res1.isValid)
        guard let out1 = res1.output else {
            return XCTFail("Expected M03 output")
        }
        XCTAssertEqual(out1.acceptedCandidates.count, 1)
        XCTAssertTrue(out1.rejectedCandidates.isEmpty)
        XCTAssertEqual(out1.acceptedCandidates[0].coolingCapacityPerUnit.value(in: .kilowatt), 9.75, accuracy: 1e-6)
        XCTAssertFalse(res1.trace.sources.isEmpty)

        // 2. Outside envelope (-30 °C < -25 °C): must be rejected without polynomial extrapolation
        let outInput = M03SelectionInput(
            mode: .fast,
            refrigerant: .R134a,
            evaporatingTemp: try .celsius(-30),
            condensingTemp: try .celsius(45),
            suctionCondition: .suctionGasTemperature(try .celsius(20)),
            subcooling: try .kelvinDelta(0),
            supplyFrequency: try Frequency(value: 50, unit: .hertz),
            candidates: [candidate]
        )
        let res2 = M03CompressorSelector.select(input: outInput, thermo: thermo)
        XCTAssertTrue(res2.isValid)
        XCTAssertEqual(res2.output?.acceptedCandidates.count, 0)
        XCTAssertEqual(res2.output?.rejectedCandidates.count, 1)
    }

    func testM03DetailedModeBlocksMissingTemperatureReferences() throws {
        let thermo = CoolPropThermoEngine(bridge: StubCycleCoolPropBridge())
        let candidate = try makeSyntheticCandidate()
        let input = M03SelectionInput(
            mode: .detailed,
            refrigerant: .R134a,
            evaporatingTemp: try .celsius(-10),
            evapTempReference: nil,
            condensingTemp: try .celsius(45),
            condTempReference: nil,
            suctionCondition: .suctionGasTemperature(try .celsius(20)),
            subcooling: try .kelvinDelta(0),
            supplyFrequency: try Frequency(value: 50, unit: .hertz),
            candidates: [candidate]
        )

        let res = M03CompressorSelector.select(input: input, thermo: thermo)
        XCTAssertFalse(res.isValid)
        XCTAssertEqual(res.status, .blocked)
        XCTAssertNil(res.output)
    }
}
