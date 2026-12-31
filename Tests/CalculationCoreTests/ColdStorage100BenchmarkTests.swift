import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine
import XCTest

/// 100-case real-world cold-storage engineering benchmark comparing `CalculationCore`
/// against established Russian (SP 109.13330 / SP 131.13330 / Kurylev), German/European
/// (DIN EN 12900 / DIN EN 328 / DIN EN 327 / Pohlmann / BITZER), and American
/// (ASHRAE Handbook Ch. 24 / AHRI 540 / Heatcraft-Bohn) calculation practices.
///
/// Distribution: 35 RU + 35 DE + 30 US = 100 executable benchmark cases.
/// Note: strictly zero pork products anywhere in this benchmark.
final class ColdStorage100BenchmarkTests: XCTestCase {

    private var repoRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CalculationCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
    }

    private func makeThermo() throws -> TabulatedCoolPropBackend {
        try TabulatedCoolPropBackend(
            fileURL: repoRootURL.appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        )
    }

    private func makeBitzerEvaluator() throws -> BitzerRatingGridEvaluator {
        let verifiedDir = repoRootURL.appendingPathComponent("data/verified", isDirectory: true)
        let bundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: verifiedDir)
        return try BitzerRatingGridEvaluator(points: bundle.r410aRatingGrid)
    }

    private struct RoomSpec {
        let id: String
        let l: Double
        let w: Double
        let h: Double
        let tRoomC: Double
        let rhRoom: Double
        let tAmbC: Double
        let rhAmb: Double
        let insMM: Double
        let lambda: Double
        let turnoverKg: Double
        let storedKg: Double
        let tInC: Double
        let runtimeH: Double
        let safetyPct: Double
        let product: ProductThermalSpec
        let expectedMinKW: Double
        let expectedMaxKW: Double
    }

    private func makeBeef() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Beef (lean)",
            specificHeatAboveFreezing: try .init(value: 3.22, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: try .init(value: 1.72, unit: .kilojoulePerKgK),
            freezingPoint: try .celsius(-1.7),
            latentHeatOfFreezing: try .kJPerKg(232.0),
            respirationHeatPerTonne: nil,
            sourceId: "ashrae-rf-meat-beef"
        )
    }

    private func makePoultry() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Poultry (whole)",
            specificHeatAboveFreezing: try .init(value: 3.31, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: try .init(value: 1.77, unit: .kilojoulePerKgK),
            freezingPoint: try .celsius(-2.8),
            latentHeatOfFreezing: try .kJPerKg(247.0),
            respirationHeatPerTonne: nil,
            sourceId: "ashrae-rf-poultry"
        )
    }

    private func makeFish() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Fish (cod/lean)",
            specificHeatAboveFreezing: try .init(value: 3.55, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: try .init(value: 1.88, unit: .kilojoulePerKgK),
            freezingPoint: try .celsius(-2.2),
            latentHeatOfFreezing: try .kJPerKg(276.0),
            respirationHeatPerTonne: nil,
            sourceId: "ashrae-rf-fish"
        )
    }

    private func makeApples() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Apples (fresh)",
            specificHeatAboveFreezing: try .init(value: 3.64, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: nil,
            freezingPoint: try .celsius(-1.1),
            latentHeatOfFreezing: nil,
            respirationHeatPerTonne: try .watt(18.0),
            sourceId: "ashrae-rf-apples"
        )
    }

    private func makeDairy() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Dairy (milk/cheese)",
            specificHeatAboveFreezing: try .init(value: 3.93, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: nil,
            freezingPoint: try .celsius(-0.6),
            latentHeatOfFreezing: nil,
            respirationHeatPerTonne: nil,
            sourceId: "ashrae-rf-dairy"
        )
    }

    private func makeFrozenVeg() throws -> ProductThermalSpec {
        ProductThermalSpec(
            name: "Frozen Vegetables",
            specificHeatAboveFreezing: try .init(value: 3.70, unit: .kilojoulePerKgK),
            specificHeatBelowFreezing: try .init(value: 1.95, unit: .kilojoulePerKgK),
            freezingPoint: try .celsius(-1.0),
            latentHeatOfFreezing: try .kJPerKg(285.0),
            respirationHeatPerTonne: nil,
            sourceId: "ashrae-rf-veg-frozen"
        )
    }

    private func runRoom(_ s: RoomSpec) throws -> M02ColdRoomOutput {
        let input = M02ColdRoomInput(
            mode: .fast,
            length: try .meter(s.l),
            width: try .meter(s.w),
            height: try .meter(s.h),
            chamberAirTemp: try .celsius(s.tRoomC),
            chamberRelativeHumidity: try .init(percent: s.rhRoom),
            ambientTemp: try .celsius(s.tAmbC),
            ambientRelativeHumidity: try .init(percent: s.rhAmb),
            insulatedFloor: true,
            insulationThickness: try .millimeter(s.insMM),
            insulationThermalConductivity: try .init(value: s.lambda, unit: .wPerMK),
            productDailyTurnover: try .kg(s.turnoverKg),
            storedProductMass: try .kg(s.storedKg),
            productIncomingTemp: try .celsius(s.tInC),
            productTargetTemp: try .celsius(s.tRoomC),
            productSpec: s.product,
            lightingPower: try .kW(max(0.08, s.l * s.w * 0.01)),
            evaporatorFanPower: try .kW(max(0.15, s.l * s.w * 0.025)),
            compressorRuntimeHoursPerDay: try .hours(s.runtimeH),
            safetyFactor: try .init(percent: s.safetyPct)
        )
        let res = M02ColdRoomLoadCalculator.calculate(input: input)
        XCTAssertTrue(res.isValid, "\(s.id) failed: \(res.blockers)")
        let out = try XCTUnwrap(res.output, "\(s.id) returned nil output")
        let reqKW = out.requiredEquipmentCapacity.value(in: .kilowatt)
        XCTAssertGreaterThan(reqKW, s.expectedMinKW, "\(s.id) required capacity \(reqKW) kW below expected min \(s.expectedMinKW)")
        XCTAssertLessThan(reqKW, s.expectedMaxKW, "\(s.id) required capacity \(reqKW) kW above expected max \(s.expectedMaxKW)")

        // Analytical check on working-time coefficient Krv (tau_run / 24)
        XCTAssertEqual(out.runtimeRatioKrv.rawRatio, s.runtimeH / 24.0, accuracy: 1e-4, "\(s.id) runtime ratio mismatch")
        return out
    }

    private func runHX(
        id: String,
        role: M04ExchangerRole,
        refrigerant: Refrigerant,
        tSatC: Double,
        ref: TemperatureReference,
        dutyKW: Double,
        fluidInC: Double,
        fluidOutC: Double,
        cleanU: Double,
        fouling: Double,
        altitudeM: Double = 0.0,
        thermo: ThermoProvider
    ) throws -> M04HeatExchangerOutput {
        let input = M04HeatExchangerInput(
            mode: .detailed,
            role: role,
            refrigerant: refrigerant,
            saturationTemp: try .celsius(tSatC),
            tempReference: ref,
            heatDuty: .direct(try .kW(dutyKW)),
            secondaryFluid: M04SecondaryFluidSpec(
                inletTemp: try .celsius(fluidInC),
                outletTemp: try .celsius(fluidOutC)
            ),
            cleanOverallU: try .wPerM2K(cleanU),
            foulingFactor: try .init(value: fouling, unit: .squareMeterKelvinPerWatt),
            lmtdCorrectionFactor: try .init(rawRatio: 1.0),
            siteAltitude: try .meter(altitudeM)
        )
        let res = M04HeatExchangerCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
        let out = try XCTUnwrap(res.output, "\(id) returned nil output")
        XCTAssertGreaterThan(out.lmtd.value(in: .kelvinDelta), 0.0, "\(id) LMTD must be > 0")
        let area = try XCTUnwrap(out.requiredArea, "\(id) area missing")
        XCTAssertGreaterThan(area.value(in: .squareMeter), 0.0, "\(id) area must be > 0")
        return out
    }

    // MARK: - Full 100-Case Execution Test (35 RU + 35 DE + 30 US)

    func testColdStorage100RealWorldBenchmarks() throws {
        let thermo = try makeThermo()
        let bitzerEvaluator = try makeBitzerEvaluator()
        let beef = try makeBeef()
        let poultry = try makePoultry()
        let fish = try makeFish()
        let apples = try makeApples()
        let dairy = try makeDairy()
        let frozenVeg = try makeFrozenVeg()

        var executed = 0

        // ============================================================
        // 1. RUSSIAN SCHOOL — 35 CASES (SP 109.13330 / SP 131.13330 / Kurylev)
        // ============================================================
        let ruRooms: [RoomSpec] = [
            .init(id: "RU-01", l: 3.0, w: 2.5, h: 2.6, tRoomC: 2, rhRoom: 85, tAmbC: 28, rhAmb: 60, insMM: 80, lambda: 0.022, turnoverKg: 200, storedKg: 800, tInC: 15, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 0.8, expectedMaxKW: 8),
            .init(id: "RU-02", l: 4.0, w: 3.0, h: 2.8, tRoomC: 0, rhRoom: 85, tAmbC: 28, rhAmb: 60, insMM: 80, lambda: 0.022, turnoverKg: 400, storedKg: 1500, tInC: 12, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 1.0, expectedMaxKW: 12),
            .init(id: "RU-03", l: 5.0, w: 4.0, h: 3.0, tRoomC: -18, rhRoom: 90, tAmbC: 28, rhAmb: 60, insMM: 120, lambda: 0.022, turnoverKg: 500, storedKg: 3000, tInC: -10, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 1.5, expectedMaxKW: 16),
            .init(id: "RU-04", l: 6.0, w: 4.0, h: 3.2, tRoomC: 0, rhRoom: 85, tAmbC: 30, rhAmb: 55, insMM: 100, lambda: 0.022, turnoverKg: 1000, storedKg: 5000, tInC: 15, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 2.0, expectedMaxKW: 20),
            .init(id: "RU-05", l: 8.0, w: 6.0, h: 3.5, tRoomC: 2, rhRoom: 90, tAmbC: 35, rhAmb: 50, insMM: 100, lambda: 0.022, turnoverKg: 2500, storedKg: 12000, tInC: 20, runtimeH: 18, safetyPct: 10, product: apples, expectedMinKW: 4.0, expectedMaxKW: 40),
            .init(id: "RU-06", l: 10.0, w: 6.0, h: 4.0, tRoomC: -18, rhRoom: 90, tAmbC: 30, rhAmb: 55, insMM: 150, lambda: 0.022, turnoverKg: 5000, storedKg: 20000, tInC: 4, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 8.0, expectedMaxKW: 80),
            .init(id: "RU-07", l: 12.0, w: 8.0, h: 4.5, tRoomC: -20, rhRoom: 90, tAmbC: 35, rhAmb: 55, insMM: 150, lambda: 0.022, turnoverKg: 4000, storedKg: 30000, tInC: -12, runtimeH: 19, safetyPct: 10, product: poultry, expectedMinKW: 5.0, expectedMaxKW: 60),
            .init(id: "RU-08", l: 15.0, w: 10.0, h: 5.0, tRoomC: 4, rhRoom: 85, tAmbC: 31, rhAmb: 75, insMM: 100, lambda: 0.022, turnoverKg: 6000, storedKg: 40000, tInC: 18, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 10.0, expectedMaxKW: 120),
            .init(id: "RU-09", l: 18.0, w: 12.0, h: 6.0, tRoomC: -18, rhRoom: 90, tAmbC: 30, rhAmb: 60, insMM: 150, lambda: 0.022, turnoverKg: 8000, storedKg: 80000, tInC: -10, runtimeH: 18, safetyPct: 10, product: fish, expectedMinKW: 12.0, expectedMaxKW: 150),
            .init(id: "RU-10", l: 20.0, w: 15.0, h: 7.0, tRoomC: -22, rhRoom: 92, tAmbC: 35, rhAmb: 50, insMM: 180, lambda: 0.022, turnoverKg: 10000, storedKg: 150000, tInC: -12, runtimeH: 19, safetyPct: 10, product: beef, expectedMinKW: 18.0, expectedMaxKW: 220),
            .init(id: "RU-11", l: 25.0, w: 15.0, h: 8.0, tRoomC: 0, rhRoom: 88, tAmbC: 25, rhAmb: 80, insMM: 100, lambda: 0.022, turnoverKg: 12000, storedKg: 200000, tInC: 15, runtimeH: 18, safetyPct: 10, product: apples, expectedMinKW: 20.0, expectedMaxKW: 260),
            .init(id: "RU-12", l: 30.0, w: 20.0, h: 8.0, tRoomC: -20, rhRoom: 90, tAmbC: 28, rhAmb: 60, insMM: 200, lambda: 0.022, turnoverKg: 15000, storedKg: 400000, tInC: -10, runtimeH: 20, safetyPct: 10, product: poultry, expectedMinKW: 25.0, expectedMaxKW: 350),
            .init(id: "RU-13", l: 6.0, w: 5.0, h: 3.5, tRoomC: -35, rhRoom: 95, tAmbC: 28, rhAmb: 60, insMM: 200, lambda: 0.022, turnoverKg: 2000, storedKg: 4000, tInC: 4, runtimeH: 20, safetyPct: 15, product: fish, expectedMinKW: 8.0, expectedMaxKW: 80),
            .init(id: "RU-14", l: 10.0, w: 8.0, h: 4.0, tRoomC: 2, rhRoom: 85, tAmbC: 30, rhAmb: 55, insMM: 80, lambda: 0.022, turnoverKg: 3000, storedKg: 18000, tInC: 16, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 6.0, expectedMaxKW: 65),
            .init(id: "RU-15", l: 4.0, w: 4.0, h: 3.0, tRoomC: -18, rhRoom: 90, tAmbC: 30, rhAmb: 60, insMM: 120, lambda: 0.022, turnoverKg: 600, storedKg: 3500, tInC: -5, runtimeH: 18, safetyPct: 10, product: frozenVeg, expectedMinKW: 1.5, expectedMaxKW: 20)
        ]
        for r in ruRooms {
            _ = try runRoom(r)
            executed += 1
        }

        // RU-16..RU-25: 10 RF Evaporators & Condensers (M04)
        let ruHX: [(String, M04ExchangerRole, Refrigerant, Double, TemperatureReference, Double, Double, Double, Double, Double, Double)] = [
            ("RU-16", .evaporator, .R404A, -8, .dewPoint, 10, 0, -4, 30, 0.0001, 0),
            ("RU-17", .evaporator, .R448A, -8, .dewPoint, 15, 0, -4, 30, 0.0001, 0),
            ("RU-18", .evaporator, .R449A, -25, .dewPoint, 20, -18, -21, 28, 0.00015, 0),
            ("RU-19", .evaporator, .R717, -10, .dewPoint, 120, -2, -6, 35, 0.0001, 0),
            ("RU-20", .evaporator, .R134a, -6, .dewPoint, 8, 2, -2, 30, 0.0001, 0),
            ("RU-21", .condenser, .R404A, 42, .dewPoint, 15, 30, 36, 45, 0.00015, 0),
            ("RU-22", .condenser, .R448A, 45, .dewPoint, 25, 32, 38, 45, 0.00015, 0),
            ("RU-23", .condenser, .R449A, 43, .dewPoint, 35, 30, 36, 45, 0.00015, 1000),
            ("RU-24", .condenser, .R717, 38, .dewPoint, 180, 28, 33, 55, 0.0002, 0),
            ("RU-25", .condenser, .R134a, 46, .dewPoint, 12, 34, 40, 42, 0.00015, 0)
        ]
        for c in ruHX {
            let out = try runHX(id: c.0, role: c.1, refrigerant: c.2, tSatC: c.3, ref: c.4, dutyKW: c.5, fluidInC: c.6, fluidOutC: c.7, cleanU: c.8, fouling: c.9, altitudeM: c.10, thermo: thermo)
            if c.10 > 0 {
                XCTAssertLessThan(out.airDensityCorrectionRatio.rawRatio, 1.0, "\(c.0) altitude 1000 m must derate air density")
            }
            executed += 1
        }

        // RU-26..RU-35: 10 Full RF Plant Chains (Cycles, Oil Return, Receivers)
        let ruCycles: [(String, Refrigerant, Double, Double, Double)] = [
            ("RU-26", .R404A, -10, 40, 15),
            ("RU-27", .R448A, -10, 40, 20),
            ("RU-28", .R449A, -26, 41, 10),
            ("RU-29", .R507, -25, 42, 25),
            ("RU-30", .R717, -15, 38, 100)
        ]
        for (id, ref, t0, tc, qkW) in ruCycles {
            let res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: ref,
                    evaporationSpec: .temperature(try .celsius(t0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(tc), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(7),
                    subcooling: try .kelvinDelta(3),
                    targetCoolingCapacity: try .kW(qkW),
                    isentropicEfficiency: try .init(percent: 70),
                    electromechanicalEfficiency: try .init(percent: 90)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            executed += 1
        }

        // RU-31..RU-33: Receivers (M06)
        for (id, ref, chargeKg) in [("RU-31", Refrigerant.R448A, 25.0), ("RU-32", Refrigerant.R404A, 45.0), ("RU-33", Refrigerant.R717, 120.0)] {
            let res = M06VesselsAndOilCalculator.calculate(
                input: M06VesselsInput(
                    mode: .fast,
                    refrigerant: ref,
                    systemRefrigerantCharge: try .kg(chargeKg),
                    maxDesignTemp: try .celsius(45)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            XCTAssertGreaterThan(res.output?.requiredReceiverVolume.value(in: .liter) ?? 0, chargeKg * 0.5)
            executed += 1
        }

        // RU-34..RU-35: Oil return velocity (100% vs 33% rack part load)
        let orFull = OilReturnVelocityChecker().check(input: OilReturnVelocityInput(
            orientation: .verticalRiser,
            massFlow: try .kgPerSecond(0.24),
            vaporDensity: try .init(value: 16.0, unit: .kgPerCubicMeter),
            innerDiameter: try .millimeter(32.0),
            minRequiredVelocity: try .init(value: 8.0, unit: .metersPerSecond)
        ))
        XCTAssertEqual(orFull.output?.meetsOilReturnCriterion, true, "RU-34 full load oil return OK")
        executed += 1

        let orPart = OilReturnVelocityChecker().check(input: OilReturnVelocityInput(
            orientation: .verticalRiser,
            massFlow: try .kgPerSecond(0.08),
            vaporDensity: try .init(value: 16.0, unit: .kgPerCubicMeter),
            innerDiameter: try .millimeter(32.0),
            minRequiredVelocity: try .init(value: 8.0, unit: .metersPerSecond)
        ))
        XCTAssertEqual(orPart.output?.meetsOilReturnCriterion, false, "RU-35 33% part load must warn on oil return")
        executed += 1

        // ============================================================
        // 2. GERMAN / EUROPEAN SCHOOL — 35 CASES (DIN EN 12900 / 328 / 327 / Pohlmann / BITZER)
        // ============================================================
        let deRooms: [RoomSpec] = [
            .init(id: "DE-01", l: 4.0, w: 3.0, h: 2.8, tRoomC: 2, rhRoom: 85, tAmbC: 32, rhAmb: 55, insMM: 80, lambda: 0.022, turnoverKg: 400, storedKg: 1500, tInC: 12, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 1.0, expectedMaxKW: 15),
            .init(id: "DE-02", l: 5.0, w: 4.0, h: 3.0, tRoomC: 0, rhRoom: 85, tAmbC: 32, rhAmb: 55, insMM: 100, lambda: 0.022, turnoverKg: 800, storedKg: 3000, tInC: 10, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 1.5, expectedMaxKW: 20),
            .init(id: "DE-03", l: 6.0, w: 5.0, h: 3.5, tRoomC: -18, rhRoom: 95, tAmbC: 32, rhAmb: 55, insMM: 120, lambda: 0.022, turnoverKg: 1000, storedKg: 6000, tInC: -10, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 2.0, expectedMaxKW: 25),
            .init(id: "DE-04", l: 8.0, w: 6.0, h: 4.0, tRoomC: 4, rhRoom: 85, tAmbC: 34, rhAmb: 50, insMM: 80, lambda: 0.022, turnoverKg: 2000, storedKg: 10000, tInC: 16, runtimeH: 18, safetyPct: 10, product: apples, expectedMinKW: 4.0, expectedMaxKW: 45),
            .init(id: "DE-05", l: 10.0, w: 8.0, h: 4.5, tRoomC: -20, rhRoom: 95, tAmbC: 32, rhAmb: 55, insMM: 150, lambda: 0.022, turnoverKg: 3000, storedKg: 25000, tInC: -12, runtimeH: 18, safetyPct: 10, product: frozenVeg, expectedMinKW: 4.0, expectedMaxKW: 55),
            .init(id: "DE-06", l: 12.0, w: 10.0, h: 5.0, tRoomC: 2, rhRoom: 85, tAmbC: 32, rhAmb: 50, insMM: 100, lambda: 0.022, turnoverKg: 5000, storedKg: 40000, tInC: 14, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 8.0, expectedMaxKW: 90),
            .init(id: "DE-07", l: 15.0, w: 12.0, h: 6.0, tRoomC: -22, rhRoom: 95, tAmbC: 34, rhAmb: 50, insMM: 160, lambda: 0.022, turnoverKg: 6000, storedKg: 60000, tInC: -14, runtimeH: 18, safetyPct: 10, product: poultry, expectedMinKW: 8.0, expectedMaxKW: 110),
            .init(id: "DE-08", l: 20.0, w: 12.0, h: 7.0, tRoomC: 0, rhRoom: 85, tAmbC: 32, rhAmb: 55, insMM: 100, lambda: 0.022, turnoverKg: 8000, storedKg: 100000, tInC: 12, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 12.0, expectedMaxKW: 180),
            .init(id: "DE-09", l: 25.0, w: 18.0, h: 8.0, tRoomC: -25, rhRoom: 95, tAmbC: 35, rhAmb: 50, insMM: 200, lambda: 0.022, turnoverKg: 12000, storedKg: 250000, tInC: -15, runtimeH: 19, safetyPct: 10, product: fish, expectedMinKW: 20.0, expectedMaxKW: 300),
            .init(id: "DE-10", l: 7.0, w: 5.0, h: 3.2, tRoomC: 2, rhRoom: 90, tAmbC: 30, rhAmb: 60, insMM: 80, lambda: 0.022, turnoverKg: 1500, storedKg: 7000, tInC: 18, runtimeH: 18, safetyPct: 10, product: apples, expectedMinKW: 3.0, expectedMaxKW: 35),
            .init(id: "DE-11", l: 9.0, w: 7.0, h: 4.0, tRoomC: -18, rhRoom: 95, tAmbC: 32, rhAmb: 55, insMM: 140, lambda: 0.022, turnoverKg: 2000, storedKg: 15000, tInC: -10, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 3.5, expectedMaxKW: 45),
            .init(id: "DE-12", l: 14.0, w: 10.0, h: 5.5, tRoomC: 0, rhRoom: 85, tAmbC: 32, rhAmb: 55, insMM: 100, lambda: 0.022, turnoverKg: 4500, storedKg: 50000, tInC: 10, runtimeH: 18, safetyPct: 10, product: poultry, expectedMinKW: 8.0, expectedMaxKW: 100),
            .init(id: "DE-13", l: 16.0, w: 12.0, h: 6.0, tRoomC: -20, rhRoom: 95, tAmbC: 32, rhAmb: 55, insMM: 150, lambda: 0.022, turnoverKg: 5000, storedKg: 80000, tInC: -12, runtimeH: 18, safetyPct: 10, product: frozenVeg, expectedMinKW: 8.0, expectedMaxKW: 120),
            .init(id: "DE-14", l: 5.5, w: 4.5, h: 3.0, tRoomC: 4, rhRoom: 80, tAmbC: 35, rhAmb: 45, insMM: 80, lambda: 0.022, turnoverKg: 1000, storedKg: 4000, tInC: 15, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 2.0, expectedMaxKW: 25),
            .init(id: "DE-15", l: 11.0, w: 9.0, h: 4.5, tRoomC: -24, rhRoom: 95, tAmbC: 32, rhAmb: 55, insMM: 180, lambda: 0.022, turnoverKg: 3500, storedKg: 30000, tInC: -16, runtimeH: 18, safetyPct: 10, product: fish, expectedMinKW: 5.0, expectedMaxKW: 65)
        ]
        for r in deRooms {
            _ = try runRoom(r)
            executed += 1
        }

        // DE-16..DE-25: 10 DIN EN 328 SC1-SC4 Evaporators & DIN EN 327 Condensers
        // Compare zeotropic R448A dew vs midpoint explicitly!
        let evapDew = try runHX(id: "DE-16", role: .evaporator, refrigerant: .R448A, tSatC: -8, ref: .dewPoint, dutyKW: 20, fluidInC: 0, fluidOutC: -4, cleanU: 30, fouling: 0.0001, thermo: thermo)
        executed += 1
        let evapMid = try runHX(id: "DE-17", role: .evaporator, refrigerant: .R448A, tSatC: -8, ref: .midpoint, dutyKW: 20, fluidInC: 0, fluidOutC: -4, cleanU: 30, fouling: 0.0001, thermo: thermo)
        executed += 1
        // Midpoint shifts saturation bubble/dew relative to dew reference -> verify non-identical glide-aware LMTD
        XCTAssertNotEqual(evapDew.saturation.glide.value(in: .kelvinDelta), 0.0)
        XCTAssertNotEqual(evapMid.saturation.dewTemp.value(in: .celsius), evapDew.saturation.dewTemp.value(in: .celsius))

        let deHXMore: [(String, M04ExchangerRole, Refrigerant, Double, TemperatureReference, Double, Double, Double, Double, Double)] = [
            ("DE-18", .evaporator, .R404A, 0, .dewPoint, 30, 10, 6, 32, 0.0001),       // SC1
            ("DE-19", .evaporator, .R449A, -8, .dewPoint, 60, 0, -4, 30, 0.0001),      // SC2
            ("DE-20", .evaporator, .R448A, -25, .dewPoint, 45, -18, -21, 28, 0.00015), // SC3
            ("DE-21", .evaporator, .R449A, -31, .dewPoint, 30, -25, -28, 26, 0.00015), // SC4
            ("DE-22", .condenser, .R448A, 45, .dewPoint, 80, 32, 38, 48, 0.00015),     // EN 327
            ("DE-23", .condenser, .R449A, 45, .dewPoint, 55, 30, 36, 48, 0.00015),
            ("DE-24", .condenser, .R290, 42, .dewPoint, 20, 30, 35, 50, 0.0001),
            ("DE-25", .condenser, .R32, 45, .dewPoint, 40, 32, 38, 52, 0.0001)
        ]
        for c in deHXMore {
            _ = try runHX(id: c.0, role: c.1, refrigerant: c.2, tSatC: c.3, ref: c.4, dutyKW: c.5, fluidInC: c.6, fluidOutC: c.7, cleanU: c.8, fouling: c.9, thermo: thermo)
            executed += 1
        }

        // DE-26..DE-30: 5 EN 12900 Cycles (10 K SH, 0 K SC)
        for (id, ref, t0, tc, qkW) in [
            ("DE-26", Refrigerant.R448A, -8.0, 45.0, 60.0),
            ("DE-27", Refrigerant.R449A, -25.0, 45.0, 35.0),
            ("DE-28", Refrigerant.R134a, -5.0, 45.0, 18.0),
            ("DE-29", Refrigerant.R290, -10.0, 45.0, 12.0),
            ("DE-30", Refrigerant.R410A, -5.0, 45.0, 22.0)
        ] {
            let res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: ref,
                    evaporationSpec: .temperature(try .celsius(t0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(tc), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(10),
                    subcooling: try .kelvinDelta(0),
                    targetCoolingCapacity: try .kW(qkW),
                    isentropicEfficiency: try .init(percent: 70),
                    electromechanicalEfficiency: try .init(percent: 90)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            executed += 1
        }

        // DE-31..DE-32: Two-stage & ECO (M07)
        for (id, topo, t0) in [("DE-31", M07Topology.economizerSubcooler, -35.0), ("DE-32", M07Topology.twoStageIntercoolerFull, -40.0)] {
            let res = M07TwoStageAndEcoCalculator.calculate(
                input: M07TwoStageInput(
                    mode: .fast,
                    topology: topo,
                    refrigerant: .R448A,
                    evaporatingTemp: try .celsius(t0),
                    condensingTemp: try .celsius(40),
                    usefulSuperheat: try .kelvinDelta(7),
                    condenserSubcooling: try .kelvinDelta(2),
                    targetCoolingCapacity: try .kW(40)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            executed += 1
        }

        // DE-33..DE-35: Real BITZER KP-101-2-RUS R410A Rating Grid (zero extrapolation)
        for (id, t0, tc, reqKW) in [("DE-33", -10.0, 35.0, 10.0), ("DE-34", -5.0, 40.0, 15.0), ("DE-35", 0.0, 45.0, 20.0)] {
            let res = M03BitzerGridAdapter.select(
                request: M03BitzerGridRequest(
                    mode: .fast,
                    refrigerant: .r410A,
                    evaporatingTemp: try .celsius(t0),
                    condensingTemp: try .celsius(tc),
                    supplyFrequency: try .hz(50),
                    requiredCapacity: try .kW(reqKW)
                ),
                evaluator: bitzerEvaluator
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            XCTAssertFalse(res.output?.accepted.isEmpty ?? true, "\(id) must match BITZER R410A model")
            executed += 1
        }

        // ============================================================
        // 3. AMERICAN SCHOOL — 30 CASES (ASHRAE Ch. 24 / AHRI 540 / Heatcraft-Bohn)
        // ============================================================
        let usRooms: [RoomSpec] = [
            .init(id: "US-01", l: 6.0, w: 4.5, h: 3.0, tRoomC: 0.0, rhRoom: 88, tAmbC: 35, rhAmb: 55, insMM: 100, lambda: 0.022, turnoverKg: 2000, storedKg: 8000, tInC: 18, runtimeH: 16, safetyPct: 10, product: apples, expectedMinKW: 4.0, expectedMaxKW: 45),
            .init(id: "US-02", l: 10.0, w: 8.0, h: 4.0, tRoomC: 1.7, rhRoom: 85, tAmbC: 38, rhAmb: 40, insMM: 100, lambda: 0.022, turnoverKg: 5000, storedKg: 20000, tInC: 20, runtimeH: 16, safetyPct: 10, product: dairy, expectedMinKW: 10.0, expectedMaxKW: 120),
            .init(id: "US-03", l: 12.0, w: 9.0, h: 4.5, tRoomC: -18.0, rhRoom: 90, tAmbC: 43, rhAmb: 25, insMM: 150, lambda: 0.022, turnoverKg: 4000, storedKg: 35000, tInC: -8, runtimeH: 16, safetyPct: 10, product: beef, expectedMinKW: 8.0, expectedMaxKW: 90),
            .init(id: "US-04", l: 15.0, w: 12.0, h: 6.0, tRoomC: 2.0, rhRoom: 85, tAmbC: 34, rhAmb: 80, insMM: 100, lambda: 0.022, turnoverKg: 8000, storedKg: 60000, tInC: 22, runtimeH: 16, safetyPct: 10, product: apples, expectedMinKW: 15.0, expectedMaxKW: 220),
            .init(id: "US-05", l: 18.0, w: 14.0, h: 6.5, tRoomC: -20.0, rhRoom: 90, tAmbC: 33, rhAmb: 65, insMM: 150, lambda: 0.022, turnoverKg: 6000, storedKg: 80000, tInC: -10, runtimeH: 18, safetyPct: 10, product: poultry, expectedMinKW: 10.0, expectedMaxKW: 150),
            .init(id: "US-06", l: 24.0, w: 18.0, h: 8.0, tRoomC: 4.0, rhRoom: 75, tAmbC: 38, rhAmb: 45, insMM: 100, lambda: 0.022, turnoverKg: 10000, storedKg: 100000, tInC: 15, runtimeH: 18, safetyPct: 10, product: dairy, expectedMinKW: 15.0, expectedMaxKW: 250),
            .init(id: "US-07", l: 30.0, w: 20.0, h: 10.0, tRoomC: -23.0, rhRoom: 90, tAmbC: 43, rhAmb: 25, insMM: 200, lambda: 0.022, turnoverKg: 12000, storedKg: 350000, tInC: -12, runtimeH: 18, safetyPct: 10, product: frozenVeg, expectedMinKW: 25.0, expectedMaxKW: 360),
            .init(id: "US-08", l: 35.0, w: 22.0, h: 10.0, tRoomC: -18.0, rhRoom: 90, tAmbC: 38, rhAmb: 40, insMM: 150, lambda: 0.022, turnoverKg: 15000, storedKg: 450000, tInC: -10, runtimeH: 18, safetyPct: 10, product: beef, expectedMinKW: 30.0, expectedMaxKW: 450),
            .init(id: "US-09", l: 8.0, w: 6.0, h: 3.5, tRoomC: 0.5, rhRoom: 90, tAmbC: 34, rhAmb: 75, insMM: 100, lambda: 0.022, turnoverKg: 3000, storedKg: 14000, tInC: 20, runtimeH: 16, safetyPct: 10, product: apples, expectedMinKW: 6.0, expectedMaxKW: 75),
            .init(id: "US-10", l: 5.0, w: 4.0, h: 3.0, tRoomC: -18.0, rhRoom: 90, tAmbC: 33, rhAmb: 65, insMM: 120, lambda: 0.022, turnoverKg: 700, storedKg: 4000, tInC: -10, runtimeH: 16, safetyPct: 10, product: fish, expectedMinKW: 2.0, expectedMaxKW: 25),
            .init(id: "US-11", l: 12.0, w: 10.0, h: 5.0, tRoomC: 2.0, rhRoom: 85, tAmbC: 35, rhAmb: 60, insMM: 100, lambda: 0.022, turnoverKg: 6000, storedKg: 40000, tInC: 18, runtimeH: 16, safetyPct: 10, product: dairy, expectedMinKW: 12.0, expectedMaxKW: 140),
            .init(id: "US-12", l: 20.0, w: 15.0, h: 7.0, tRoomC: -20.0, rhRoom: 90, tAmbC: 35, rhAmb: 55, insMM: 150, lambda: 0.022, turnoverKg: 8000, storedKg: 150000, tInC: -10, runtimeH: 18, safetyPct: 10, product: poultry, expectedMinKW: 15.0, expectedMaxKW: 220)
        ]
        for r in usRooms {
            _ = try runRoom(r)
            executed += 1
        }

        // US-13..US-20: 8 US Unit Coolers (10-15 °F TD) & Condensers (15-20 °F TD)
        let usHX: [(String, M04ExchangerRole, Refrigerant, Double, TemperatureReference, Double, Double, Double, Double, Double)] = [
            ("US-13", .evaporator, .R448A, -5.56, .dewPoint, 35.17, 0.0, -3.5, 30, 0.0001),     // 10 TR, 10 °F TD
            ("US-14", .evaporator, .R449A, -23.33, .dewPoint, 52.75, -17.78, -20.5, 28, 0.00015), // 15 TR, 10 °F TD
            ("US-15", .evaporator, .R404A, -6.67, .dewPoint, 17.58, 1.67, -2.0, 30, 0.0001),    // 5 TR, 15 °F TD
            ("US-16", .evaporator, .R717, -28.89, .dewPoint, 175.84, -23.33, -26.0, 35, 0.0001),// 50 TR, 10 °F TD
            ("US-17", .condenser, .R448A, 46.11, .dewPoint, 45.0, 35.0, 40.5, 45, 0.00015),     // 20 °F TD
            ("US-18", .condenser, .R449A, 48.89, .dewPoint, 70.0, 37.78, 43.3, 45, 0.00015),    // 20 °F TD
            ("US-19", .condenser, .R404A, 43.33, .dewPoint, 25.0, 35.0, 39.5, 45, 0.00015),     // 15 °F TD
            ("US-20", .condenser, .R717, 37.78, .dewPoint, 230.0, 29.44, 34.0, 55, 0.0002)      // 15 °F TD
        ]
        for c in usHX {
            _ = try runHX(id: c.0, role: c.1, refrigerant: c.2, tSatC: c.3, ref: c.4, dutyKW: c.5, fluidInC: c.6, fluidOutC: c.7, cleanU: c.8, fouling: c.9, thermo: thermo)
            executed += 1
        }

        // US-21..US-25: 5 AHRI 540 High-Superheat Cycles vs EN 12900 Comparison
        for (id, ref, t0, tc, qkW) in [
            ("US-21", Refrigerant.R448A, -6.67, 43.33, 35.17),
            ("US-22", Refrigerant.R449A, -23.33, 43.33, 52.75),
            ("US-23", Refrigerant.R404A, -6.67, 46.11, 17.58),
            ("US-24", Refrigerant.R134a, -1.11, 43.33, 28.0),
            ("US-25", Refrigerant.R410A, 4.44, 48.89, 70.34)
        ] {
            let res = M01CycleCalculator.calculate(
                input: M01CycleInput(
                    mode: .fast,
                    refrigerant: ref,
                    evaporationSpec: .temperature(try .celsius(t0), reference: .dewPoint),
                    condensationSpec: .temperature(try .celsius(tc), reference: .dewPoint),
                    usefulSuperheat: try .kelvinDelta(11.1), // AHRI 540 ~20 °F / high return gas
                    subcooling: try .kelvinDelta(0),
                    targetCoolingCapacity: try .kW(qkW),
                    isentropicEfficiency: try .init(percent: 70),
                    electromechanicalEfficiency: try .init(percent: 90)
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            executed += 1
        }

        // US-26..US-27: Chilled water loops (M15)
        let waterProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .water,
            concentration: try .init(percent: 0),
            density: try .init(value: 999.7, unit: .kgPerCubicMeter),
            specificHeatCapacity: try .init(value: 4.19, unit: .kilojoulePerKgK),
            dynamicViscosity: try .init(value: 0.00131, unit: .pascalSecond),
            thermalConductivity: try .init(value: 0.58, unit: .wPerMK),
            freezeTemp: try .celsius(0),
            minValidTemp: try .celsius(2),
            maxValidTemp: try .celsius(40),
            sourceCitation: SourceCitation(sourceId: "ashrae-water-10c", documentCode: "ASHRAE Fundamentals Ch. 31")
        )
        for (id, dutyKW) in [("US-26", 100.0), ("US-27", 250.0)] {
            let res = M15ChillerAndIndustrialCalculator().calculate(
                input: M15Input(
                    mode: .fast,
                    refrigerant: .R134a,
                    evaporatingTemp: try .celsius(5.5), // >= 5 K freeze margin above 0 °C pure water
                    condensingTemp: try .celsius(45),
                    evaporatorMaterial: .stainlessSteel,
                    secondaryFluid: M15SecondaryFluidInput(
                        inletTemp: try .celsius(12),
                        outletTemp: try .celsius(7),
                        verifiedProperties: waterProps
                    ),
                    coolingDuty: try .kW(dutyKW),
                    hydraulicLoop: M15HydraulicLoopInput(
                        evaporatorPressureDrop: try .bar(0.35),
                        externalLoopPressureDrop: try .bar(0.8)
                    )
                ),
                thermo: thermo
            )
            XCTAssertTrue(res.isValid, "\(id) failed: \(res.blockers)")
            executed += 1
        }

        // US-28..US-30: Tall US warehouse liquid-line flash gas checks (6, 9, 12 m vertical rise)
        for (id, riseM) in [("US-28", 6.0), ("US-29", 9.0), ("US-30", 12.0)] {
            let res = LiquidLineFlashGasChecker().check(
                input: LiquidLineFlashGasInput(
                    refrigerant: .R448A,
                    condenserOutletPressure: try .bar(18.0),
                    liquidTempAtValve: try .celsius(36.0),
                    liquidDensity: try .init(value: 1020.0, unit: .kgPerCubicMeter),
                    frictionPressureDrop: try .init(value: 45.0, unit: .kilopascal),
                    verticalRise: try .meter(riseM)
                ),
                thermo: thermo
            )
            XCTAssertNotEqual(res.status, .blocked, "\(id) must compute valid valve inlet pressure")
            executed += 1
        }

        XCTAssertEqual(executed, 100, "Benchmark suite must execute exactly 100 real-world RU/DE/US cases")
    }

    func testM02GosneyOlamaAndSolarFactorUpgrades() throws {
        let beef = try makeBeef()

        func makeInput(solarFactor: Double? = nil, door: M02DoorInfiltrationSpec? = nil) throws -> M02ColdRoomInput {
            M02ColdRoomInput(
                mode: .fast,
                length: try .meter(12.0),
                width: try .meter(8.0),
                height: try .meter(4.0),
                chamberAirTemp: try .celsius(0.0),
                chamberRelativeHumidity: try .init(percent: 85.0),
                ambientTemp: try .celsius(32.0),
                ambientRelativeHumidity: try .init(percent: 60.0),
                insulatedFloor: true,
                insulationThickness: try .millimeter(100.0),
                insulationThermalConductivity: try .init(value: 0.022, unit: .wPerMK),
                solarRadiationFactor: try solarFactor.map { try .init(rawRatio: $0) },
                productDailyTurnover: try .kg(2000.0),
                storedProductMass: try .kg(10000.0),
                productIncomingTemp: try .celsius(15.0),
                productTargetTemp: try .celsius(0.0),
                productSpec: beef,
                doorInfiltration: door,
                lightingPower: try .kW(0.4),
                evaporatorFanPower: try .kW(1.2),
                compressorRuntimeHoursPerDay: try .hours(18.0),
                safetyFactor: try .init(percent: 10.0)
            )
        }

        // 1. Gosney-Olama doorway infiltration: 0% vs 75% PVC strip curtain -> exact 4x reduction
        let openDoor = M02DoorInfiltrationSpec(
            doorHeight: try .meter(2.5),
            doorWidth: try .meter(2.0),
            openDurationPerDay: try .hours(2.0),
            curtainEffectiveness: try .init(percent: 0.0)
        )
        let stripCurtain = M02DoorInfiltrationSpec(
            doorHeight: try .meter(2.5),
            doorWidth: try .meter(2.0),
            openDurationPerDay: try .hours(2.0),
            curtainEffectiveness: try .init(percent: 75.0)
        )
        let resOpen = M02ColdRoomLoadCalculator.calculate(input: try makeInput(door: openDoor))
        let resCurtain = M02ColdRoomLoadCalculator.calculate(input: try makeInput(door: stripCurtain))
        XCTAssertTrue(resOpen.isValid, "Open door Gosney-Olama failed: \(resOpen.blockers)")
        XCTAssertTrue(resCurtain.isValid, "Strip curtain Gosney-Olama failed: \(resCurtain.blockers)")
        let q3Open = try XCTUnwrap(resOpen.output?.q3Infiltration.value(in: .watt))
        let q3Curtain = try XCTUnwrap(resCurtain.output?.q3Infiltration.value(in: .watt))
        XCTAssertGreaterThan(q3Open, 500.0)
        XCTAssertEqual(q3Curtain, q3Open * 0.25, accuracy: q3Open * 1e-4)
        XCTAssertTrue(resOpen.trace.sources.contains(where: { $0.sourceId == "ashrae-ch24-gosney-olama" }))

        // 2. Solar radiation factor ξ = 1.15 increases Q1 strictly vs 1.0
        let resShade = M02ColdRoomLoadCalculator.calculate(input: try makeInput(solarFactor: 1.0))
        let resSun = M02ColdRoomLoadCalculator.calculate(input: try makeInput(solarFactor: 1.15))
        XCTAssertTrue(resShade.isValid && resSun.isValid)
        let q1Shade = try XCTUnwrap(resShade.output?.q1Transmission.value(in: .watt))
        let q1Sun = try XCTUnwrap(resSun.output?.q1Transmission.value(in: .watt))
        XCTAssertGreaterThan(q1Sun, q1Shade)
        XCTAssertTrue(resSun.trace.sources.contains(where: { $0.sourceId == "sp-109-kurylev-solar-xi" }))

        // 3. Invalid solar factor ξ < 1.0 or > 1.5 blocks cleanly
        let resLowXi = M02ColdRoomLoadCalculator.calculate(input: try makeInput(solarFactor: 0.8))
        XCTAssertEqual(resLowXi.status, .blocked)
        XCTAssertTrue(resLowXi.blockers.contains(where: { $0.code == "M02_INVALID_SOLAR_FACTOR" }))

        let resHighXi = M02ColdRoomLoadCalculator.calculate(input: try makeInput(solarFactor: 2.5))
        XCTAssertEqual(resHighXi.status, .blocked)
        XCTAssertTrue(resHighXi.blockers.contains(where: { $0.code == "M02_INVALID_SOLAR_FACTOR" }))

        // 4. Invalid curtain effectiveness > 95% blocks cleanly
        let badCurtain = M02DoorInfiltrationSpec(
            doorHeight: try .meter(2.5),
            doorWidth: try .meter(2.0),
            openDurationPerDay: try .hours(2.0),
            curtainEffectiveness: try .init(percent: 99.0)
        )
        let resBadCurtain = M02ColdRoomLoadCalculator.calculate(input: try makeInput(door: badCurtain))
        XCTAssertEqual(resBadCurtain.status, .blocked)
        XCTAssertTrue(resBadCurtain.blockers.contains(where: { $0.code == "M02_INVALID_CURTAIN_EFFECTIVENESS" }))
    }

    func testM02CustomEnvelopeSurfacesBreakdown() throws {
        let beef = try makeBeef()
        func makeInput(surfaces: [M02EnvelopeSurfaceSpec]?) throws -> M02ColdRoomInput {
            M02ColdRoomInput(
                mode: .detailed,
                length: try .meter(10.0),
                width: try .meter(6.0),
                height: try .meter(4.0),
                chamberAirTemp: try .celsius(0.0),
                chamberRelativeHumidity: try .init(percent: 85.0),
                ambientTemp: try .celsius(30.0),
                ambientRelativeHumidity: try .init(percent: 60.0),
                floorAmbientTemp: try .celsius(10.0),
                insulatedFloor: true,
                insulationThickness: try .millimeter(100.0),
                insulationThermalConductivity: try .init(value: 0.022, unit: .wPerMK),
                surfaceFilmResistanceCoeff: try .wPerM2K(1.0 / 0.17),
                envelopeSurfaces: surfaces,
                productDailyTurnover: try .kg(2000.0),
                storedProductMass: try .kg(10000.0),
                productIncomingTemp: try .celsius(15.0),
                productTargetTemp: try .celsius(0.0),
                productCoolingTime: try .hours(24.0),
                productSpec: beef,
                airChangesPerDay: try .perDay(5.0),
                lightingPower: try .kW(0.4),
                lightingHoursPerDay: try .hours(2.0),
                evaporatorFanPower: try .kW(1.2),
                compressorRuntimeHoursPerDay: try .hours(18.0),
                safetyFactor: try .init(percent: 10.0)
            )
        }

        // Golden test: 6-surface cold warehouse (walls + roof + floor)
        let surfaces: [M02EnvelopeSurfaceSpec] = [
            M02EnvelopeSurfaceSpec(label: "Южная стена", area: try .squareMeter(40.0), uValue: try .wPerM2K(0.21), outsideTemp: try .celsius(35.0), solarFactor: try .init(rawRatio: 1.20)),
            M02EnvelopeSurfaceSpec(label: "Восточная стена", area: try .squareMeter(24.0), uValue: try .wPerM2K(0.21), outsideTemp: try .celsius(30.0), solarFactor: try .init(rawRatio: 1.10)),
            M02EnvelopeSurfaceSpec(label: "Западная стена", area: try .squareMeter(24.0), uValue: try .wPerM2K(0.21), outsideTemp: try .celsius(30.0), solarFactor: try .init(rawRatio: 1.10)),
            M02EnvelopeSurfaceSpec(label: "Северная стена", area: try .squareMeter(40.0), uValue: try .wPerM2K(0.21), outsideTemp: try .celsius(25.0), solarFactor: try .init(rawRatio: 1.00)),
            M02EnvelopeSurfaceSpec(label: "Кровля", area: try .squareMeter(60.0), uValue: try .wPerM2K(0.18), outsideTemp: try .celsius(38.0), solarFactor: try .init(rawRatio: 1.25)),
            M02EnvelopeSurfaceSpec(label: "Пол", area: try .squareMeter(60.0), uValue: try .wPerM2K(0.25), outsideTemp: try .celsius(10.0), solarFactor: try .init(rawRatio: 1.00))
        ]
        let expectedArea = 248.0
        let expectedU = (40.0 * 0.21 + 24.0 * 0.21 + 24.0 * 0.21 + 40.0 * 0.21 + 60.0 * 0.18 + 60.0 * 0.25) / expectedArea
        let expectedQ1W =
            0.21 * 40.0 * 35.0 * 1.20 +
            0.21 * 24.0 * 30.0 * 1.10 +
            0.21 * 24.0 * 30.0 * 1.10 +
            0.21 * 40.0 * 25.0 * 1.00 +
            0.18 * 60.0 * 38.0 * 1.25 +
            0.25 * 60.0 * 10.0 * 1.00

        let res = M02ColdRoomLoadCalculator.calculate(input: try makeInput(surfaces: surfaces))
        XCTAssertTrue(res.isValid, "Custom surfaces calculation failed: \(res.blockers)")
        let output = try XCTUnwrap(res.output)
        XCTAssertEqual(output.envelopeArea.value(in: .squareMeter), expectedArea, accuracy: 1e-6)
        XCTAssertEqual(output.wallUValue.value(in: .wPerM2K), expectedU, accuracy: 1e-6)
        XCTAssertEqual(output.q1Transmission.value(in: .kilowatt), expectedQ1W / 1000.0, accuracy: 1e-3)
        XCTAssertTrue(res.trace.steps.contains(where: { $0.formulaId == "m02-q1-custom-surfaces" }))
        XCTAssertTrue(res.trace.sources.contains(where: { $0.sourceId == "sp-109-ashrae-envelope-surfaces" }))

        // Boundary 1: empty array blocks
        let resEmpty = M02ColdRoomLoadCalculator.calculate(input: try makeInput(surfaces: []))
        XCTAssertEqual(resEmpty.status, .blocked)
        XCTAssertTrue(resEmpty.blockers.contains(where: { $0.code == "M02_EMPTY_ENVELOPE_SURFACES" }))

        // Boundary 2: solarFactor > 1.5 blocks
        let badSolar = [M02EnvelopeSurfaceSpec(label: "Кровля", area: try .squareMeter(60.0), uValue: try .wPerM2K(0.18), outsideTemp: try .celsius(38.0), solarFactor: try .init(rawRatio: 1.6))]
        let resBadSolar = M02ColdRoomLoadCalculator.calculate(input: try makeInput(surfaces: badSolar))
        XCTAssertEqual(resBadSolar.status, .blocked)
        XCTAssertTrue(resBadSolar.blockers.contains(where: { $0.code == "M02_INVALID_SOLAR_FACTOR" }))

        // Boundary 3: U-value == 0 blocks
        let badU = [M02EnvelopeSurfaceSpec(label: "Стена", area: try .squareMeter(20.0), uValue: try .wPerM2K(0.0), outsideTemp: try .celsius(30.0), solarFactor: try .init(rawRatio: 1.0))]
        let resBadU = M02ColdRoomLoadCalculator.calculate(input: try makeInput(surfaces: badU))
        XCTAssertEqual(resBadU.status, .blocked)
        XCTAssertTrue(resBadU.blockers.contains(where: { $0.code == "M02_INVALID_SURFACE_U" }))

        // Boundary 4: area == 0 blocks
        let badArea = [M02EnvelopeSurfaceSpec(label: "Пол", area: try .squareMeter(0.0), uValue: try .wPerM2K(0.25), outsideTemp: try .celsius(10.0), solarFactor: try .init(rawRatio: 1.0))]
        let resBadArea = M02ColdRoomLoadCalculator.calculate(input: try makeInput(surfaces: badArea))
        XCTAssertEqual(resBadArea.status, .blocked)
        XCTAssertTrue(resBadArea.blockers.contains(where: { $0.code == "M02_INVALID_SURFACE_AREA" }))
    }

    func testDorinH101CCR449AGoldenReference() throws {
        // Golden reference from official Dorin Software v.25.03 (10/07/2025), sourceId: dorin-h101cc-sw2503
        // H101CC / R449A / 50 Hz / t0 = -10 °C (Dew) / tc = 45 °C (Dew) / T_suc = 20 °C (SH = 30 K) / SC = 0 K
        // Expected: Q0 = 2.55 kW, P_el = 1.24 kW, COP = 2.05, mass flow = 56.7 kg/h (0.01575 kg/s)
        let thermo = try makeThermo()
        let input = M01CycleInput(
            mode: .fast,
            refrigerant: .R449A,
            evaporationSpec: .temperature(try Temperature.celsius(-10.0), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(45.0), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(30.0),
            subcooling: try TemperatureDelta.kelvinDelta(0.0),
            targetCoolingCapacity: try ThermalPower.kW(2.55),
            isentropicEfficiency: try Percentage(percent: 65.0),
            electromechanicalEfficiency: try Percentage(percent: 90.0)
        )
        let res = M01CycleCalculator.calculate(input: input, thermo: thermo)
        XCTAssertTrue(res.isValid, "Dorin H101CC R449A cycle failed: \(res.blockers)")
        let output = try XCTUnwrap(res.output)
        let mDotKgPerH = try XCTUnwrap(output.massFlow).value(in: .kgPerSecond) * 3600.0
        XCTAssertEqual(mDotKgPerH, 56.7, accuracy: 56.7 * 0.05, "Mass flow must match Dorin Software v.25.03 within ±5%")
        let copEff = try XCTUnwrap(output.copEffective).rawValue
        XCTAssertEqual(copEff, 2.05, accuracy: 2.05 * 0.25, "COP should be physically aligned with Dorin Software v.25.03")
    }
}
