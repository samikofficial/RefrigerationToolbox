import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

// MARK: - Deterministic Analytical Stub for Phase 2 Tests

private final class StubPhase2CoolPropBridge: CoolPropBridgeProtocol, @unchecked Sendable {
    let backendIdentifier: String = "stub-phase2-test-double"

    private struct FluidParams {
        let a: Double
        let b: Double
        let glideK: Double
        let hLiq0C: Double
        let hfg0C: Double
        let cpVap: Double
        let cpLiq: Double
        let rhoLiqRef: Double
        let rhoVapScale: Double
        let muLiqPaS: Double
        let muVapPaS: Double
        let limits: RefrigerantLimits
    }

    private func params(for fluidName: String) throws -> FluidParams {
        switch fluidName {
        case "R134a":
            return FluidParams(
                a: 9.75, b: 2450.0, glideK: 0.0,
                hLiq0C: 200.0, hfg0C: 198.0, cpVap: 0.90, cpLiq: 1.35,
                rhoLiqRef: 1295.0, rhoVapScale: 3.5, muLiqPaS: 2.0e-4, muVapPaS: 1.15e-5,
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
                hLiq0C: 200.0, hfg0C: 210.0, cpVap: 0.95, cpLiq: 1.40,
                rhoLiqRef: 1180.0, rhoVapScale: 4.2, muLiqPaS: 1.6e-4, muVapPaS: 1.20e-5,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-100.0),
                    triplePressure: try .bar(0.005),
                    criticalTemp: try .celsius(82.0),
                    criticalPressure: try .bar(46.0),
                    maxTemp: try .celsius(175.0),
                    maxPressure: try .bar(500.0)
                )
            )
        case "R717":
            return FluidParams(
                a: 10.60, b: 2560.0, glideK: 0.0,
                hLiq0C: 200.0, hfg0C: 1260.0, cpVap: 2.20, cpLiq: 4.60,
                rhoLiqRef: 638.0, rhoVapScale: 0.85, muLiqPaS: 1.3e-4, muVapPaS: 1.0e-5,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-77.6),
                    triplePressure: try .bar(0.06),
                    criticalTemp: try .celsius(132.2),
                    criticalPressure: try .bar(113.3),
                    maxTemp: try .celsius(200.0),
                    maxPressure: try .bar(500.0)
                )
            )
        default:
            return FluidParams(
                a: 10.0, b: 2350.0, glideK: 0.0,
                hLiq0C: 200.0, hfg0C: 200.0, cpVap: 0.90, cpLiq: 1.40,
                rhoLiqRef: 1150.0, rhoVapScale: 4.0, muLiqPaS: 1.8e-4, muVapPaS: 1.15e-5,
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
        let pBar = pressure.value(in: .bar)

        if temperature >= sat.dew {
            let h = p.hLiq0C + p.hfg0C + 0.35 * tDewC + p.cpVap * (tC - tDewC)
            let s = 1.7 + 0.003 * (tC - tDewC) - 0.07 * log(max(0.1, pBar))
            let rho = max(0.5, p.rhoVapScale * pBar * (273.15 / temperature.value(in: .kelvin)))
            return BridgeStatePayload(
                pressure: pressure,
                temperature: temperature,
                enthalpy: try .kJPerKg(h),
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(rho),
                dynamicViscosity: try DynamicViscosity(value: p.muVapPaS, unit: .pascalSecond),
                quality: nil,
                phase: .superheatedVapor
            )
        } else {
            let h = p.hLiq0C + p.cpLiq * tC
            let s = 1.0 + 0.004 * tC
            let rhoLiq = max(400.0, p.rhoLiqRef - 2.2 * tC)
            return BridgeStatePayload(
                pressure: pressure,
                temperature: temperature,
                enthalpy: try .kJPerKg(h),
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(rhoLiq),
                dynamicViscosity: try DynamicViscosity(value: p.muLiqPaS, unit: .pascalSecond),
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
            let s = 1.7 + 0.003 * dt - 0.07 * log(max(0.1, pBar))
            return BridgeStatePayload(
                pressure: pressure,
                temperature: t,
                enthalpy: enthalpy,
                entropy: try .kJPerKgK(s),
                density: try .kgPerM3(max(0.5, p.rhoVapScale * pBar)),
                dynamicViscosity: try DynamicViscosity(value: p.muVapPaS, unit: .pascalSecond),
                quality: nil,
                phase: .superheatedVapor
            )
        } else if hVal <= hLiq {
            let dt = (hVal - hLiq) / p.cpLiq
            let t = try Temperature.kelvin(sat.bubble.value(in: .kelvin) + dt)
            let rhoLiq = max(400.0, p.rhoLiqRef - 2.2 * t.value(in: .celsius))
            return BridgeStatePayload(
                pressure: pressure,
                temperature: t,
                enthalpy: enthalpy,
                entropy: try .kJPerKgK(1.0),
                density: try .kgPerM3(rhoLiq),
                dynamicViscosity: try DynamicViscosity(value: p.muLiqPaS, unit: .pascalSecond),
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
                dynamicViscosity: try DynamicViscosity(value: p.muVapPaS, unit: .pascalSecond),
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
        let sBase = 1.7 - 0.07 * log(max(0.1, pBar))
        let dt = max(5.0, (entropy.value(in: .kilojoulePerKgK) - sBase) / 0.003)
        let t = try Temperature.kelvin(sat.dew.value(in: .kelvin) + dt)
        let h = p.hLiq0C + p.hfg0C + 0.35 * sat.dew.value(in: .celsius) + p.cpVap * dt
        return BridgeStatePayload(
            pressure: pressure,
            temperature: t,
            enthalpy: try .kJPerKg(h),
            entropy: entropy,
            density: try .kgPerM3(max(0.5, p.rhoVapScale * pBar)),
            dynamicViscosity: try DynamicViscosity(value: p.muVapPaS, unit: .pascalSecond),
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
        let s = 1.0 + 0.004 * sat.bubble.value(in: .celsius) + q * (0.7 - 0.07 * log(max(0.1, pBar)))
        let rhoLiq = max(400.0, p.rhoLiqRef - 2.2 * sat.bubble.value(in: .celsius))
        let rho = q < 0.5 ? rhoLiq : max(0.5, p.rhoVapScale * pBar)
        let mu = q < 0.5 ? p.muLiqPaS : p.muVapPaS
        return BridgeStatePayload(
            pressure: pressure,
            temperature: t,
            enthalpy: try .kJPerKg(h),
            entropy: try .kJPerKgK(s),
            density: try .kgPerM3(rho),
            dynamicViscosity: try DynamicViscosity(value: mu, unit: .pascalSecond),
            quality: quality,
            phase: .twoPhase
        )
    }
}

final class CalculationCorePhase2Tests: XCTestCase {
    // MARK: - M04 Heat Exchanger Tests

    func testM04CondenserEnthalpyBalanceAndFastModeFoulingAssumptions() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())
        let input = M04HeatExchangerInput(
            mode: .fast,
            role: .condenser,
            refrigerant: .R134a,
            saturationTemp: try .celsius(45),
            heatDuty: .enthalpyBalance(
                massFlow: try .kgPerSecond(0.10),
                inletEnthalpy: try .kJPerKg(445),
                outletEnthalpy: try .kJPerKg(260)
            ),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(25),
                outletTemp: try .celsius(35)
            ),
            cleanOverallU: try .wPerM2K(800)
        )

        let res = M04HeatExchangerCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid)
        guard let out = res.output else {
            return XCTFail("Expected M04 condenser output")
        }

        // Q = 0.10 * (445 - 260) = 18.5 kW
        XCTAssertEqual(out.heatDuty.value(in: .kilowatt), 18.5, accuracy: 1e-6)
        // Fast Mode WV condenser fouling = 0.00004 m²·K/W
        XCTAssertEqual(out.foulingFactorUsed.value(in: .squareMeterKelvinPerWatt), 0.00004, accuracy: 1e-9)
        XCTAssertGreaterThan(out.lmtd.value(in: .kelvinDelta), 10.0)
        XCTAssertNotNil(out.requiredArea)
        XCTAssertGreaterThan(out.requiredArea?.value(in: .squareMeter) ?? 0.0, 0.0)
        XCTAssertFalse(res.trace.assumptions.isEmpty)
    }

    func testM04EvaporatorFoulingAndTemperatureCrossRejection() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())

        // Valid evaporator in Fast Mode -> SQD fouling 0.000018 m²·K/W
        let validEvap = M04HeatExchangerInput(
            mode: .fast,
            role: .evaporator,
            refrigerant: .R134a,
            saturationTemp: try .celsius(-10),
            heatDuty: .direct(try .kW(12.0)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(2),
                outletTemp: try .celsius(-4)
            )
        )
        let okRes = M04HeatExchangerCalculator.calculate(input: validEvap, thermo: thermo)
        XCTAssertTrue(okRes.isValid)
        XCTAssertEqual(okRes.output?.foulingFactorUsed.value(in: .squareMeterKelvinPerWatt) ?? -1, 0.000018, accuracy: 1e-9)

        // Temperature cross: condenser at 40 °C but secondary outlet at 42 °C -> blocked
        let crossInput = M04HeatExchangerInput(
            mode: .fast,
            role: .condenser,
            refrigerant: .R134a,
            saturationTemp: try .celsius(40),
            heatDuty: .direct(try .kW(15.0)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(30),
                outletTemp: try .celsius(42)
            )
        )
        let crossRes = M04HeatExchangerCalculator.calculate(input: crossInput, thermo: thermo)
        XCTAssertFalse(crossRes.isValid)
        XCTAssertEqual(crossRes.status, .blocked)
        XCTAssertNil(crossRes.output)
        XCTAssertTrue(crossRes.blockers.contains { $0.code == "M04_TEMPERATURE_CROSS" })
    }

    func testM04DetailedModeBlocksMissingRequiredParameters() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())
        let input = M04HeatExchangerInput(
            mode: .detailed,
            role: .condenser,
            refrigerant: .R134a,
            saturationTemp: try .celsius(45),
            heatDuty: .direct(try .kW(10)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(25),
                outletTemp: try .celsius(35)
            )
        )

        let res = M04HeatExchangerCalculator.calculate(input: input, thermo: thermo)
        XCTAssertFalse(res.isValid)
        XCTAssertEqual(res.status, .blocked)
        XCTAssertNil(res.output)
    }

    // MARK: - M05 Expansion & Piping Tests

    func testM05LinePressureDropOilReturnAndValveKv() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())
        let pEvap = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(-10), reference: .dewPoint).pressure
        let pCond = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(45), reference: .dewPoint).pressure

        let suctionState = try thermo.stateFromPT(refrigerant: .R134a, pressure: pEvap, temperature: try .celsius(0))
        let dischargeState = try thermo.stateFromPT(refrigerant: .R134a, pressure: pCond, temperature: try .celsius(75))
        let liquidState = try thermo.stateFromPT(refrigerant: .R134a, pressure: pCond, temperature: try .celsius(42))

        let suctionRiser = M05LineSpec(
            id: "suction-riser",
            role: .suction,
            material: .copper,
            innerDiameter: try Length(value: 26, unit: .millimeter),
            straightLength: try Length(value: 8, unit: .meter),
            verticalLift: try Length(value: 4, unit: .meter),
            minLoadRatio: try Percentage(percent: 50)
        )
        let valve = M05ValveInput(
            valveType: .txv,
            condensingPressure: pCond,
            evaporatingPressure: pEvap,
            liquidTempBeforeValve: try .celsius(42),
            liquidLinePressureDrop: try .bar(0.25),
            liquidVerticalLift: try Length(value: 2, unit: .meter)
        )
        let input = M05ExpansionAndPipingInput(
            mode: .fast,
            refrigerant: .R134a,
            massFlow: try .kgPerSecond(0.08),
            suctionState: suctionState,
            dischargeState: dischargeState,
            liquidState: liquidState,
            lines: [suctionRiser],
            valve: valve
        )

        let res = M05ExpansionAndPipingCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid)
        guard let out = res.output else {
            return XCTFail("Expected M05 output")
        }
        XCTAssertEqual(out.lines.count, 1)
        XCTAssertGreaterThan(out.lines[0].pressureDrop.value(in: .bar), 0.0)
        XCTAssertGreaterThan(out.lines[0].velocityFullLoad.value(in: .metersPerSecond), 0.0)
        XCTAssertEqual(
            out.lines[0].velocityMinLoad.value(in: .metersPerSecond),
            out.lines[0].velocityFullLoad.value(in: .metersPerSecond) * 0.5,
            accuracy: 1e-6
        )
        XCTAssertNotNil(out.valve)
        XCTAssertGreaterThan(out.valve?.requiredKv.value(in: .kv) ?? 0.0, 0.0)
    }

    func testM05RejectsZeroMassFlowR717CopperAndFlashGas() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())
        let pEvap = try thermo.saturationPressures(refrigerant: .R717, at: try .celsius(-10), reference: .dewPoint).pressure
        let pCond = try thermo.saturationPressures(refrigerant: .R717, at: try .celsius(40), reference: .dewPoint).pressure
        let suctionState = try thermo.stateFromPT(refrigerant: .R717, pressure: pEvap, temperature: try .celsius(0))
        let dischargeState = try thermo.stateFromPT(refrigerant: .R717, pressure: pCond, temperature: try .celsius(85))
        let liquidState = try thermo.stateFromPT(refrigerant: .R717, pressure: pCond, temperature: try .celsius(37))

        // 1. Zero mass flow -> M05_NON_POSITIVE_FLOW
        let steelLine = M05LineSpec(
            id: "nh3-steel",
            role: .suction,
            material: .steel,
            innerDiameter: try Length(value: 20, unit: .millimeter),
            straightLength: try Length(value: 5, unit: .meter),
            verticalLift: try Length(value: 0, unit: .meter)
        )
        let zeroFlowRes = M05ExpansionAndPipingCalculator.calculate(
            input: M05ExpansionAndPipingInput(
                mode: .fast,
                refrigerant: .R717,
                massFlow: try .kgPerSecond(0.0),
                suctionState: suctionState,
                dischargeState: dischargeState,
                liquidState: liquidState,
                lines: [steelLine]
            ),
            thermo: thermo
        )
        XCTAssertFalse(zeroFlowRes.isValid)
        XCTAssertEqual(zeroFlowRes.status, .blocked)
        XCTAssertNil(zeroFlowRes.output)
        XCTAssertTrue(zeroFlowRes.blockers.contains { $0.code == "M05_NON_POSITIVE_FLOW" })

        // 2. R717 + copper with positive mass flow -> M05_COPPER_AMMONIA_INCOMPATIBLE
        let copperLine = M05LineSpec(
            id: "nh3-copper",
            role: .suction,
            material: .copper,
            innerDiameter: try Length(value: 20, unit: .millimeter),
            straightLength: try Length(value: 5, unit: .meter),
            verticalLift: try Length(value: 0, unit: .meter)
        )
        let copperRes = M05ExpansionAndPipingCalculator.calculate(
            input: M05ExpansionAndPipingInput(
                mode: .fast,
                refrigerant: .R717,
                massFlow: try .kgPerSecond(0.05),
                suctionState: suctionState,
                dischargeState: dischargeState,
                liquidState: liquidState,
                lines: [copperLine]
            ),
            thermo: thermo
        )
        XCTAssertFalse(copperRes.isValid)
        XCTAssertEqual(copperRes.status, .blocked)
        XCTAssertNil(copperRes.output)
        XCTAssertTrue(copperRes.blockers.contains { $0.code == "M05_COPPER_AMMONIA_INCOMPATIBLE" })

        // 3. Flash gas before valve (0 K subcooling + pressure drop + vertical lift) -> M05_FLASH_GAS_BEFORE_VALVE
        let pEvap134 = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(-10), reference: .dewPoint).pressure
        let pCond134 = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(45), reference: .dewPoint).pressure
        let suc134 = try thermo.stateFromPT(refrigerant: .R134a, pressure: pEvap134, temperature: try .celsius(0))
        let dis134 = try thermo.stateFromPT(refrigerant: .R134a, pressure: pCond134, temperature: try .celsius(75))
        let liq134 = try thermo.stateFromPT(refrigerant: .R134a, pressure: pCond134, temperature: try .celsius(44))
        let flashValve = M05ValveInput(
            valveType: .txv,
            condensingPressure: pCond134,
            evaporatingPressure: pEvap134,
            liquidTempBeforeValve: try .celsius(45),
            liquidLinePressureDrop: try .bar(1.5),
            liquidVerticalLift: try Length(value: 10, unit: .meter)
        )
        let flashRes = M05ExpansionAndPipingCalculator.calculate(
            input: M05ExpansionAndPipingInput(
                mode: .fast,
                refrigerant: .R134a,
                massFlow: try .kgPerSecond(0.08),
                suctionState: suc134,
                dischargeState: dis134,
                liquidState: liq134,
                lines: [],
                valve: flashValve
            ),
            thermo: thermo
        )
        XCTAssertFalse(flashRes.isValid)
        XCTAssertEqual(flashRes.status, .blocked)
        XCTAssertNil(flashRes.output)
        XCTAssertTrue(flashRes.blockers.contains { $0.code == "M05_FLASH_GAS_BEFORE_VALVE" })
    }

    // MARK: - M06 Vessels & Oil Tests

    func testM06ReceiverVolumePsVAndOverfillBlocker() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())

        let fastInput = M06VesselsInput(
            mode: .fast,
            refrigerant: .R134a,
            systemRefrigerantCharge: try Mass(value: 40, unit: .kilogram),
            maxDesignTemp: try .celsius(50),
            suctionVolumeFlow: try .m3PerHour(25)
        )
        let res = M06VesselsAndOilCalculator.calculate(input: fastInput, thermo: thermo)
        XCTAssertTrue(res.isValid)
        guard let out = res.output else {
            return XCTFail("Expected M06 output")
        }
        XCTAssertGreaterThan(out.requiredReceiverVolume.value(in: .liter), out.liquidVolumeAtMaxTemp.value(in: .liter))
        XCTAssertGreaterThan(out.psVProduct.value(in: .megapascalCubicMeter), 0.0)
        XCTAssertEqual(out.trTs032FluidGroup, 2)

        // Too-small selected receiver -> M06_RECEIVER_OVERFILL blocker
        let overfillInput = M06VesselsInput(
            mode: .fast,
            refrigerant: .R290,
            systemRefrigerantCharge: try Mass(value: 40, unit: .kilogram),
            maxDesignTemp: try .celsius(50),
            selectedReceiverVolume: try Volume(value: 5, unit: .liter)
        )
        let overfillRes = M06VesselsAndOilCalculator.calculate(input: overfillInput, thermo: thermo)
        XCTAssertFalse(overfillRes.isValid)
        XCTAssertEqual(overfillRes.status, .blocked)
        XCTAssertNil(overfillRes.output)
        XCTAssertTrue(overfillRes.blockers.contains { $0.code == "M06_RECEIVER_OVERFILL" })

        // Zeotropic R448A Fast Mode PS must be >= bubblePoint saturation pressure at maxDesignTemp (not dewPoint)
        let r448aMaxTemp = try Temperature.celsius(50)
        let r448aFast = M06VesselsInput(
            mode: .fast,
            refrigerant: .R448A,
            systemRefrigerantCharge: try Mass(value: 30, unit: .kilogram),
            maxDesignTemp: r448aMaxTemp
        )
        let r448aRes = M06VesselsAndOilCalculator.calculate(input: r448aFast, thermo: thermo)
        XCTAssertTrue(r448aRes.isValid)
        let pBubble50 = try thermo.saturationPressures(refrigerant: .R448A, at: r448aMaxTemp, reference: .bubblePoint).pressure
        XCTAssertGreaterThanOrEqual(
            r448aRes.output?.designGaugePressure.absolute.value(in: .pascal) ?? 0.0,
            pBubble50.value(in: .pascal) - 1.0
        )

        // Detailed Mode missing designGaugePressureOverride -> blocked
        let detailedMissingPS = M06VesselsInput(
            mode: .detailed,
            refrigerant: .R134a,
            systemRefrigerantCharge: try Mass(value: 30, unit: .kilogram),
            maxDesignTemp: try .celsius(50),
            maxFillFraction: try Percentage(percent: 80),
            evacuatedSystemFraction: try Percentage(percent: 100)
        )
        let detailedRes = M06VesselsAndOilCalculator.calculate(input: detailedMissingPS, thermo: thermo)
        XCTAssertFalse(detailedRes.isValid)
        XCTAssertEqual(detailedRes.status, .blocked)
        XCTAssertNil(detailedRes.output)
    }

    // MARK: - M07 Two-Stage & Economizer Tests

    func testM07EconomizerBoostAndTwoStageGeometricMean() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())

        let ecoInput = M07TwoStageInput(
            mode: .fast,
            topology: .economizerSubcooler,
            refrigerant: .R448A,
            evaporatingTemp: try .celsius(-35),
            condensingTemp: try .celsius(45),
            usefulSuperheat: try .kelvinDelta(7),
            condenserSubcooling: try .kelvinDelta(2),
            targetCoolingCapacity: try .kW(25)
        )
        let ecoRes = M07TwoStageAndEcoCalculator.calculate(input: ecoInput, thermo: thermo)
        XCTAssertTrue(ecoRes.isValid, "Blockers: \(ecoRes.blockers)")
        guard let ecoOut = ecoRes.output else {
            return XCTFail("Expected M07 ECO output")
        }
        XCTAssertGreaterThan(ecoOut.copImprovementRatio.rawRatio, 0.0)
        XCTAssertGreaterThan(ecoOut.systemCopShaft, ecoOut.singleStageBaselineCop)
        XCTAssertNil(ecoOut.totalElectricalPower)
        XCTAssertLessThan(ecoOut.subcooledLiquidTempBeforeEvap, try Temperature.celsius(40))

        let twoStageInput = M07TwoStageInput(
            mode: .fast,
            topology: .twoStageIntercoolerFull,
            refrigerant: .R717,
            evaporatingTemp: try .celsius(-35),
            condensingTemp: try .celsius(40),
            usefulSuperheat: try .kelvinDelta(5),
            condenserSubcooling: try .kelvinDelta(2),
            targetCoolingCapacity: try .kW(50)
        )
        let tsRes = M07TwoStageAndEcoCalculator.calculate(input: twoStageInput, thermo: thermo)
        XCTAssertTrue(tsRes.isValid)
        guard let tsOut = tsRes.output else {
            return XCTFail("Expected M07 two-stage output")
        }
        XCTAssertEqual(
            tsOut.totalShaftPower.value(in: .kilowatt),
            tsOut.lowStageShaftPower.value(in: .kilowatt) + tsOut.highStageShaftPower.value(in: .kilowatt),
            accuracy: 1e-9
        )
    }

    func testM07DetailedModeBlocksMissingRequiredParameters() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase2CoolPropBridge())
        let input = M07TwoStageInput(
            mode: .detailed,
            topology: .twoStageIntercoolerFull,
            refrigerant: .R717,
            evaporatingTemp: try .celsius(-35),
            condensingTemp: try .celsius(40),
            usefulSuperheat: try .kelvinDelta(5),
            condenserSubcooling: try .kelvinDelta(2),
            targetCoolingCapacity: try .kW(50)
        )

        let res = M07TwoStageAndEcoCalculator.calculate(input: input, thermo: thermo)
        XCTAssertFalse(res.isValid)
        XCTAssertEqual(res.status, .blocked)
        XCTAssertNil(res.output)

        // Invalid interstage pressure (P_int <= P_evap) -> M07_INVALID_INTERSTAGE_PRESSURE
        let badPintInput = M07TwoStageInput(
            mode: .fast,
            topology: .twoStageIntercoolerFull,
            refrigerant: .R717,
            evaporatingTemp: try .celsius(-20),
            condensingTemp: try .celsius(40),
            interstageSpec: .explicitPressure(.absolute(try .bar(0.5))),
            usefulSuperheat: try .kelvinDelta(5),
            condenserSubcooling: try .kelvinDelta(2),
            targetCoolingCapacity: try .kW(30)
        )
        let badPintRes = M07TwoStageAndEcoCalculator.calculate(input: badPintInput, thermo: thermo)
        XCTAssertFalse(badPintRes.isValid)
        XCTAssertEqual(badPintRes.status, .blocked)
        XCTAssertNil(badPintRes.output)
        XCTAssertTrue(badPintRes.blockers.contains { $0.code == "M07_INVALID_INTERSTAGE_PRESSURE" })
    }
}
