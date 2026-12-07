import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

// MARK: - Deterministic Analytical Stub for Phase 3 Tests

private final class StubPhase3CoolPropBridge: CoolPropBridgeProtocol, @unchecked Sendable {
    let backendIdentifier: String = "stub-phase3-test-double"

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
        case "R404A":
            return FluidParams(
                a: 10.05, b: 2220.0, glideK: 0.4,
                hLiq0C: 200.0, hfg0C: 165.0, cpVap: 0.90, cpLiq: 1.45,
                rhoLiqRef: 1150.0, rhoVapScale: 4.5, muLiqPaS: 1.5e-4, muVapPaS: 1.2e-5,
                limits: RefrigerantLimits(
                    tripleTemp: try .celsius(-100.0),
                    triplePressure: try .bar(0.005),
                    criticalTemp: try .celsius(72.0),
                    criticalPressure: try .bar(37.3),
                    maxTemp: try .celsius(160.0),
                    maxPressure: try .bar(500.0)
                )
            )
        case "R448A":
            return FluidParams(
                a: 10.10, b: 2290.0, glideK: 4.5,
                hLiq0C: 200.0, hfg0C: 210.0, cpVap: 0.95, cpLiq: 1.40,
                rhoLiqRef: 1180.0, rhoVapScale: 4.2, muLiqPaS: 1.6e-4, muVapPaS: 1.2e-5,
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
        default: // R134a and others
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
            let h = p.hLiq0C + p.cpLiq * tBubC + p.hfg0C + p.cpVap * (tC - tDewC)
            let s = 1.7 + 0.003 * (tC - tDewC) - 0.15 * log(max(0.1, pBar))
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
        let hVap = hLiq + p.hfg0C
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
        let sBase = 1.7 - 0.15 * log(max(0.1, pBar))
        let dt = max(5.0, (entropy.value(in: .kilojoulePerKgK) - sBase) / 0.003)
        let t = try Temperature.kelvin(sat.dew.value(in: .kelvin) + dt)
        let h = p.hLiq0C + p.cpLiq * sat.bubble.value(in: .celsius) + p.hfg0C + p.cpVap * dt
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
        let h = hLiq + q * p.hfg0C
        let pBar = pressure.value(in: .bar)
        let s = 1.0 + 0.004 * sat.bubble.value(in: .celsius) + q * (0.7 - 0.15 * log(max(0.1, pBar)))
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

final class CalculationCorePhase3Tests: XCTestCase {
    // MARK: - M08 Charge & Retrofit Tests

    func testM08ChargeSumAndRetrofitR404AToR448A() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase3CoolPropBridge())

        let chargeSpec = M08ChargeSpec(
            refrigerant: .R448A,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            evaporatorVolume: try Volume(value: 15, unit: .liter),
            condenserVolume: try Volume(value: 18, unit: .liter),
            receiverVolume: try Volume(value: 25, unit: .liter),
            liquidLineVolume: try Volume(value: 2.5, unit: .liter),
            suctionLineVolume: try Volume(value: 4.5, unit: .liter)
        )
        let retrofitSpec = M08RetrofitSpec(
            baselineRefrigerant: .R404A,
            candidateRefrigerant: .R448A,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper
        )

        let res = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .fast, chargeSpec: chargeSpec, retrofitSpec: retrofitSpec),
            thermo: thermo
        )
        XCTAssertTrue(res.isValid)
        guard let out = res.output,
              let chargeOut = out.charge,
              let retroOut = out.retrofit else {
            return XCTFail("Expected M08 charge and retrofit outputs")
        }

        let sumKg = chargeOut.componentCharges.reduce(0.0) { $0 + $1.totalMass.value(in: .kilogram) }
        XCTAssertEqual(chargeOut.totalCharge.value(in: .kilogram), sumKg, accuracy: 1e-9)
        XCTAssertGreaterThan(chargeOut.totalCharge.value(in: .kilogram), 5.0)
        XCTAssertFalse(res.trace.assumptions.isEmpty)

        // R404A (glide 0.4 K) -> R448A (glide 4.5 K): glide increase > 0 + TXV recalibration warning
        XCTAssertGreaterThan(retroOut.evapGlideDelta.value(in: .kelvinDelta), 3.0)
        XCTAssertTrue(res.warnings.contains { $0.code == "M08_GLIDE_INCREASE_TXV_RECAL" })
    }

    func testM08BlocksAmmoniaCopperIncompatibleOilAndDetailedMissingFillFractions() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase3CoolPropBridge())

        // 1. R717 + copper + POE oil -> M08_COPPER_AMMONIA_INCOMPATIBLE & M08_INCOMPATIBLE_OIL
        let badRetro = M08RetrofitSpec(
            baselineRefrigerant: .R404A,
            candidateRefrigerant: .R717,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(40),
            usefulSuperheat: try .kelvinDelta(5),
            subcooling: try .kelvinDelta(2),
            baselineOil: .poe,
            candidateOil: .poe,
            pipingMaterial: .copper
        )
        let badRetroRes = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .fast, retrofitSpec: badRetro),
            thermo: thermo
        )
        XCTAssertFalse(badRetroRes.isValid)
        XCTAssertEqual(badRetroRes.status, .blocked)
        XCTAssertNil(badRetroRes.output)
        XCTAssertTrue(badRetroRes.blockers.contains { $0.code == "M08_COPPER_AMMONIA_INCOMPATIBLE" })
        XCTAssertTrue(badRetroRes.blockers.contains { $0.code == "M08_INCOMPATIBLE_OIL" })

        // 2. Detailed Mode missing fillFractions -> blocked
        let detailedCharge = M08ChargeSpec(
            refrigerant: .R134a,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            evapTempReference: .dewPoint,
            condTempReference: .dewPoint,
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            evaporatorVolume: try Volume(value: 10, unit: .liter),
            condenserVolume: try Volume(value: 12, unit: .liter),
            receiverVolume: try Volume(value: 15, unit: .liter),
            liquidLineVolume: try Volume(value: 1.5, unit: .liter),
            suctionLineVolume: try Volume(value: 2.5, unit: .liter)
        )
        let detailedRes = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .detailed, chargeSpec: detailedCharge),
            thermo: thermo
        )
        XCTAssertFalse(detailedRes.isValid)
        XCTAssertEqual(detailedRes.status, .blocked)
        XCTAssertNil(detailedRes.output)
    }

    func testM08RoomSafetyThresholdsA3AndB2LOccupiedSpaceBlockers() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase3CoolPropBridge())

        // 1. Missing verifiedThresholds -> M08_MISSING_VERIFIED_SAFETY_DATA
        let missingThreshSpec = M08ChargeSpec(
            refrigerant: .R290,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            evaporatorVolume: try Volume(value: 5, unit: .liter),
            condenserVolume: try Volume(value: 5, unit: .liter),
            receiverVolume: try Volume(value: 5, unit: .liter),
            liquidLineVolume: try Volume(value: 1, unit: .liter),
            suctionLineVolume: try Volume(value: 2, unit: .liter),
            roomSafetyCheck: M08RoomSafetyCheckInput(
                roomVolume: try Volume(value: 50, unit: .cubicMeter),
                roomFloorArea: try Area(value: 20, unit: .squareMeter),
                occupancyCategory: .categoryA,
                installationLocation: .occupiedSpace,
                verifiedThresholds: nil
            )
        )
        let missingRes = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .fast, chargeSpec: missingThreshSpec),
            thermo: thermo
        )
        XCTAssertFalse(missingRes.isValid)
        XCTAssertEqual(missingRes.status, .blocked)
        XCTAssertTrue(missingRes.blockers.contains { $0.code == "M08_MISSING_VERIFIED_SAFETY_DATA" })

        // 2. R290 (A3) exceeding EN 378-1 Annex C charge limit with explicit roomFloorArea -> M08_EN378_CHARGE_LIMIT_EXCEEDED
        let en378Source = SourceCitation(sourceId: "en378", documentCode: "GOST EN 378-1", version: "2016")
        let r290Thresholds = M08VerifiedSafetyThresholds(
            lfl: try Density.kgPerM3(0.038),
            source: en378Source
        )
        let r290OverLimitSpec = M08ChargeSpec(
            refrigerant: .R290,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(45),
            usefulSuperheat: try .kelvinDelta(7),
            subcooling: try .kelvinDelta(3),
            evaporatorVolume: try Volume(value: 10, unit: .liter),
            condenserVolume: try Volume(value: 10, unit: .liter),
            receiverVolume: try Volume(value: 15, unit: .liter),
            liquidLineVolume: try Volume(value: 2, unit: .liter),
            suctionLineVolume: try Volume(value: 3, unit: .liter),
            roomSafetyCheck: M08RoomSafetyCheckInput(
                roomVolume: try Volume(value: 60, unit: .cubicMeter),
                roomFloorArea: try Area(value: 20, unit: .squareMeter),
                occupancyCategory: .categoryA,
                installationLocation: .occupiedSpace,
                verifiedThresholds: r290Thresholds,
                releaseHeight: try Length(value: 0.6, unit: .meter)
            )
        )
        let r290Res = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .fast, chargeSpec: r290OverLimitSpec),
            thermo: thermo
        )
        XCTAssertFalse(r290Res.isValid)
        XCTAssertEqual(r290Res.status, .blocked)
        XCTAssertTrue(r290Res.blockers.contains { $0.code == "M08_EN378_CHARGE_LIMIT_EXCEEDED" })

        // 3. R717 (B2L) in occupiedSpace exceeding ATEL even with mitigationMeasuresProvided: true -> M08_EN378_CHARGE_LIMIT_EXCEEDED
        let r717Thresholds = M08VerifiedSafetyThresholds(
            practicalLimitOrATEL: try Density.kgPerM3(0.00035),
            source: en378Source
        )
        let r717OccupiedSpec = M08ChargeSpec(
            refrigerant: .R717,
            evaporatingTemp: try .celsius(-10),
            condensingTemp: try .celsius(40),
            usefulSuperheat: try .kelvinDelta(5),
            subcooling: try .kelvinDelta(2),
            evaporatorVolume: try Volume(value: 10, unit: .liter),
            condenserVolume: try Volume(value: 10, unit: .liter),
            receiverVolume: try Volume(value: 10, unit: .liter),
            liquidLineVolume: try Volume(value: 1, unit: .liter),
            suctionLineVolume: try Volume(value: 2, unit: .liter),
            roomSafetyCheck: M08RoomSafetyCheckInput(
                roomVolume: try Volume(value: 100, unit: .cubicMeter),
                occupancyCategory: .categoryA,
                installationLocation: .occupiedSpace,
                verifiedThresholds: r717Thresholds,
                mitigationMeasuresProvided: true
            )
        )
        let r717Res = M08ChargeAndRetrofitCalculator.calculate(
            input: M08Input(mode: .fast, chargeSpec: r717OccupiedSpec),
            thermo: thermo
        )
        XCTAssertFalse(r717Res.isValid)
        XCTAssertEqual(r717Res.status, .blocked)
        XCTAssertTrue(r717Res.blockers.contains { $0.code == "M08_EN378_CHARGE_LIMIT_EXCEEDED" })
    }

    // MARK: - M09 Energy & Cost Tests

    func testM09AnnualEnergyAndCostCalculation() throws {
        let bins = [
            M09TemperatureBin(
                id: "summer",
                label: "Summer",
                ambientTemp: try .celsius(30),
                duration: try TimeDuration(value: 3760, unit: .hour)
            ),
            M09TemperatureBin(
                id: "winter",
                label: "Winter",
                ambientTemp: try .celsius(5),
                duration: try TimeDuration(value: 5000, unit: .hour)
            )
        ]
        let input = M09Input(
            mode: .fast,
            bins: bins,
            loadProfile: .constant(try .kW(10.0)),
            compressorSystem: .parametricEnvelope(
                ratedCoolingCapacity: try .kW(12.0),
                ratedCompressorPower: try .kW(4.0),
                condenserApproachDT: try .kelvinDelta(10),
                minAllowedCondensingTemp: try .celsius(20),
                maxAllowedCondensingTemp: try .celsius(60),
                hasHeadPressureControl: true,
                minControlledCondensingTemp: try .celsius(25)
            ),
            tariff: .flat(rate: try EnergyCostRate(perKWh: 6.5, currency: .rub))
        )

        let res = M09EnergyAndCostCalculator.calculate(input: input)
        XCTAssertTrue(res.isValid)
        guard let out = res.output else {
            return XCTFail("Expected M09 output")
        }
        XCTAssertEqual(out.annualCoolingEnergy.value(in: .kilowattHour), 87_600.0, accuracy: 1e-3)
        XCTAssertGreaterThan(out.annualElectricalEnergy.value(in: .kilowattHour), 0.0)
        XCTAssertEqual(
            out.annualElectricityCost.amount,
            out.annualElectricalEnergy.value(in: .kilowattHour) * 6.5,
            accuracy: 1e-4
        )
        XCTAssertEqual(out.annualElectricityCost.currency, .rub)
    }

    func testM09BoundaryHoursMismatchEnvelopeAndNegativeTariff() throws {
        // 1. Negative tariff rejected by CoreUnits
        XCTAssertThrowsError(try EnergyCostRate(perKWh: -1.0, currency: .rub))

        // 2. Annual hours != 8760 -> M09_ANNUAL_HOURS_MISMATCH
        let shortBin = M09TemperatureBin(
            id: "b1",
            label: "Short",
            ambientTemp: try .celsius(20),
            duration: try TimeDuration(value: 1000, unit: .hour)
        )
        let mismatchRes = M09EnergyAndCostCalculator.calculate(
            input: M09Input(
                mode: .fast,
                bins: [shortBin],
                loadProfile: .constant(try .kW(10)),
                compressorSystem: .parametricEnvelope(
                    ratedCoolingCapacity: try .kW(12),
                    ratedCompressorPower: try .kW(4),
                    condenserApproachDT: try .kelvinDelta(10),
                    minAllowedCondensingTemp: try .celsius(20),
                    maxAllowedCondensingTemp: try .celsius(60),
                    hasHeadPressureControl: true,
                    minControlledCondensingTemp: try .celsius(25)
                ),
                tariff: .flat(rate: try EnergyCostRate(perKWh: 5.0, currency: .rub))
            )
        )
        XCTAssertFalse(mismatchRes.isValid)
        XCTAssertEqual(mismatchRes.status, .blocked)
        XCTAssertTrue(mismatchRes.blockers.contains { $0.code == "M09_ANNUAL_HOURS_MISMATCH" })

        // 3. Cold ambient without head pressure control -> M09_BIN_OUT_OF_ENVELOPE
        let coldBin = M09TemperatureBin(
            id: "cold",
            label: "Cold",
            ambientTemp: try .celsius(-15),
            duration: try TimeDuration(value: 8760, unit: .hour)
        )
        let envRes = M09EnergyAndCostCalculator.calculate(
            input: M09Input(
                mode: .fast,
                bins: [coldBin],
                loadProfile: .constant(try .kW(10)),
                compressorSystem: .parametricEnvelope(
                    ratedCoolingCapacity: try .kW(12),
                    ratedCompressorPower: try .kW(4),
                    condenserApproachDT: try .kelvinDelta(10),
                    minAllowedCondensingTemp: try .celsius(20),
                    maxAllowedCondensingTemp: try .celsius(60),
                    hasHeadPressureControl: false,
                    minControlledCondensingTemp: nil
                ),
                tariff: .flat(rate: try EnergyCostRate(perKWh: 5.0, currency: .rub))
            )
        )
        XCTAssertFalse(envRes.isValid)
        XCTAssertEqual(envRes.status, .blocked)
        XCTAssertTrue(envRes.blockers.contains { $0.code == "M09_BIN_OUT_OF_ENVELOPE" })

        // 4. Negative condenserApproachDT -> M09_INVALID_APPROACH_DT
        let badApproachRes = M09EnergyAndCostCalculator.calculate(
            input: M09Input(
                mode: .fast,
                bins: [
                    M09TemperatureBin(
                        id: "all",
                        label: "All",
                        ambientTemp: try .celsius(25),
                        duration: try TimeDuration(value: 8760, unit: .hour)
                    )
                ],
                loadProfile: .constant(try .kW(10)),
                compressorSystem: .parametricEnvelope(
                    ratedCoolingCapacity: try .kW(12),
                    ratedCompressorPower: try .kW(4),
                    condenserApproachDT: try .kelvinDelta(-2),
                    minAllowedCondensingTemp: try .celsius(20),
                    maxAllowedCondensingTemp: try .celsius(60),
                    hasHeadPressureControl: true,
                    minControlledCondensingTemp: try .celsius(25)
                ),
                tariff: .flat(rate: try EnergyCostRate(perKWh: 5.0, currency: .rub))
            )
        )
        XCTAssertFalse(badApproachRes.isValid)
        XCTAssertEqual(badApproachRes.status, .blocked)
        XCTAssertTrue(badApproachRes.blockers.contains { $0.code == "M09_INVALID_APPROACH_DT" })
    }

    // MARK: - M10 Project Composer Tests

    func testM10ComposesEndToEndProjectAndPropagatesBlockedStage() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase3CoolPropBridge())

        // M02
        let meatSpec = ProductThermalSpec(
            name: "Meat",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae"
        )
        let m02Res = M02ColdRoomLoadCalculator.calculate(
            input: M02ColdRoomInput(
                mode: .fast,
                length: try Length(value: 6, unit: .meter),
                width: try Length(value: 5, unit: .meter),
                height: try Length(value: 3.6, unit: .meter),
                chamberAirTemp: try .celsius(5),
                chamberRelativeHumidity: try Percentage(percent: 80),
                ambientTemp: try .celsius(32),
                ambientRelativeHumidity: try Percentage(percent: 55),
                insulationThickness: try Length(value: 100, unit: .millimeter),
                productDailyTurnover: try Mass(value: 4000, unit: .kilogram),
                storedProductMass: try Mass(value: 20_000, unit: .kilogram),
                productIncomingTemp: try .celsius(10),
                productTargetTemp: try .celsius(5),
                productSpec: meatSpec,
                lightingPower: try .watt(240),
                evaporatorFanPower: try .watt(210)
            )
        )
        let reqCap = try XCTUnwrap(m02Res.output?.requiredEquipmentCapacity)

        // M01
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R134a,
                evaporationSpec: .temperature(try .celsius(-5), reference: nil),
                condensationSpec: .temperature(try .celsius(42), reference: nil),
                usefulSuperheat: try .kelvinDelta(7),
                subcooling: try .kelvinDelta(3),
                targetCoolingCapacity: reqCap,
                isentropicEfficiency: try Percentage(percent: 70),
                electromechanicalEfficiency: try Percentage(percent: 90)
            ),
            thermo: thermo
        )
        let m01Out = try XCTUnwrap(m01Res.output)
        let mDot = try XCTUnwrap(m01Out.massFlow)

        // M04 Condenser
        let m04CondRes = M04HeatExchangerCalculator.calculate(
            input: M04HeatExchangerInput(
                mode: .fast,
                role: .condenser,
                refrigerant: .R134a,
                saturationTemp: try .celsius(42),
                heatDuty: .enthalpyBalance(
                    massFlow: mDot,
                    inletEnthalpy: m01Out.actualDischargeState.enthalpy,
                    outletEnthalpy: m01Out.condenserOutletState.enthalpy
                ),
                secondaryFluid: M04SecondaryFluidSpec(
                    inletTemp: try .celsius(32),
                    outletTemp: try .celsius(37)
                )
            ),
            thermo: thermo
        )

        // M05 Piping
        let m05Res = M05ExpansionAndPipingCalculator.calculate(
            input: M05ExpansionAndPipingInput(
                mode: .fast,
                refrigerant: .R134a,
                massFlow: mDot,
                suctionState: m01Out.compressorSuctionState,
                dischargeState: m01Out.actualDischargeState,
                liquidState: m01Out.condenserOutletState,
                lines: [
                    M05LineSpec(
                        id: "suction-1",
                        role: .suction,
                        material: .copper,
                        innerDiameter: try Length(value: 22, unit: .millimeter),
                        straightLength: try Length(value: 10, unit: .meter),
                        verticalLift: try Length(value: 2, unit: .meter)
                    )
                ]
            ),
            thermo: thermo
        )

        // M06 Vessels
        let m06Res = M06VesselsAndOilCalculator.calculate(
            input: M06VesselsInput(
                mode: .fast,
                refrigerant: .R134a,
                systemRefrigerantCharge: try Mass(value: 12, unit: .kilogram),
                maxDesignTemp: try .celsius(50)
            ),
            thermo: thermo
        )

        // M09 Energy
        let m09Res = M09EnergyAndCostCalculator.calculate(
            input: M09Input(
                mode: .fast,
                bins: [
                    M09TemperatureBin(
                        id: "avg",
                        label: "Annual Avg",
                        ambientTemp: try .celsius(20),
                        duration: try TimeDuration(value: 8760, unit: .hour)
                    )
                ],
                loadProfile: .constant(reqCap),
                compressorSystem: .parametricEnvelope(
                    ratedCoolingCapacity: reqCap,
                    ratedCompressorPower: try .kW(1.5),
                    condenserApproachDT: try .kelvinDelta(10),
                    minAllowedCondensingTemp: try .celsius(20),
                    maxAllowedCondensingTemp: try .celsius(55),
                    hasHeadPressureControl: true,
                    minControlledCondensingTemp: try .celsius(25)
                ),
                tariff: .flat(rate: try EnergyCostRate(perKWh: 6.0, currency: .rub))
            )
        )

        // Compose M10
        let m10Res = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "proj-001",
                projectName: "Meat Cold Room",
                language: .ru,
                m02ColdRoom: M10StageEnvelope(result: m02Res),
                m01Cycle: M10StageEnvelope(result: m01Res),
                m04Condenser: M10StageEnvelope(result: m04CondRes),
                m05PipingAndValve: M10StageEnvelope(result: m05Res),
                m06Vessels: M10StageEnvelope(result: m06Res),
                m09EnergyAndCost: M10StageEnvelope(result: m09Res)
            )
        )
        XCTAssertTrue(m10Res.isValid)
        guard let m10Out = m10Res.output else {
            return XCTFail("Expected M10 output")
        }
        XCTAssertEqual(m10Out.systemBalance.refrigerant, .R134a)
        XCTAssertFalse(m10Out.billOfMaterials.isEmpty)
        XCTAssertFalse(m10Out.aggregatedAssumptions.isEmpty)
        XCTAssertFalse(m10Out.aggregatedSteps.isEmpty)
        XCTAssertFalse(m10Out.reportPayloadJSON.isEmpty)
        XCTAssertFalse(m10Out.csvBOM.isEmpty)

        // Upstream blocked stage propagation -> M10_UPSTREAM_STAGE_BLOCKED
        let blockedM06 = M06VesselsAndOilCalculator.calculate(
            input: M06VesselsInput(
                mode: .detailed,
                refrigerant: .R134a,
                systemRefrigerantCharge: try Mass(value: 12, unit: .kilogram),
                maxDesignTemp: try .celsius(50)
            ),
            thermo: thermo
        )
        let blockedM10 = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "proj-blocked",
                projectName: "Blocked Project",
                m01Cycle: M10StageEnvelope(result: m01Res),
                m06Vessels: M10StageEnvelope(result: blockedM06)
            )
        )
        XCTAssertFalse(blockedM10.isValid)
        XCTAssertEqual(blockedM10.status, .blocked)
        XCTAssertNil(blockedM10.output)
        XCTAssertTrue(blockedM10.blockers.contains { $0.code == "M10_UPSTREAM_STAGE_BLOCKED" })

        // Stale stage propagation -> M10_STALE_MODULE_STAGE
        let staleM10 = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "proj-stale",
                projectName: "Stale Project",
                m01Cycle: M10StageEnvelope(result: m01Res, isStale: true)
            )
        )
        XCTAssertFalse(staleM10.isValid)
        XCTAssertEqual(staleM10.status, .blocked)
        XCTAssertTrue(staleM10.blockers.contains { $0.code == "M10_STALE_MODULE_STAGE" })

        // Cross-module refrigerant mismatch (M01 R134a vs M06 R448A) -> M10_REFRIGERANT_MISMATCH
        let r448aM06 = M06VesselsAndOilCalculator.calculate(
            input: M06VesselsInput(
                mode: .fast,
                refrigerant: .R448A,
                systemRefrigerantCharge: try Mass(value: 12, unit: .kilogram),
                maxDesignTemp: try .celsius(50)
            ),
            thermo: thermo
        )
        let mismatchM10 = M10ProjectComposer.compose(
            input: M10Input(
                mode: .fast,
                projectId: "proj-mismatch",
                projectName: "Mismatch Project",
                m01Cycle: M10StageEnvelope(result: m01Res),
                m06Vessels: M10StageEnvelope(result: r448aM06)
            )
        )
        XCTAssertFalse(mismatchM10.isValid)
        XCTAssertEqual(mismatchM10.status, .blocked)
        XCTAssertTrue(mismatchM10.blockers.contains { $0.code == "M10_REFRIGERANT_MISMATCH" })
    }
}
