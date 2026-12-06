import Foundation
import XCTest
@testable import CoreUnits
@testable import ThermoEngine

// MARK: - Deterministic Analytical Test Double (Tests-Only)

private final class StubCoolPropBridge: CoolPropBridgeProtocol, @unchecked Sendable {
    let backendIdentifier: String = "stub-analytical-test-double"
    var injectInvertedGlide: Bool = false

    // Analytical Antoine/Clausius-Clapeyron-like curve: ln(P_bar) = A - B / T_K
    private struct FluidCurve {
        let a: Double
        let b: Double
        let glideK: Double
        let limits: RefrigerantLimits
    }

    private func curve(for fluidName: String) throws -> FluidCurve {
        switch fluidName {
        case "R134a":
            return FluidCurve(
                a: 9.75,
                b: 2450.0,
                glideK: 0.0,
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
            return FluidCurve(
                a: 10.10,
                b: 2290.0,
                glideK: 4.5,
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
            return FluidCurve(
                a: 10.0,
                b: 2350.0,
                glideK: 0.0,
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
        try curve(for: coolPropFluidName).limits
    }

    func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature) {
        let c = try curve(for: coolPropFluidName)
        let pBar = pressure.value(in: .bar)
        let tBubbleK = c.b / (c.a - log(pBar))
        let glide = injectInvertedGlide ? -0.5 : c.glideK
        let tDewK = tBubbleK + glide
        return (try .kelvin(tBubbleK), try .kelvin(tDewK))
    }

    func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure {
        let c = try curve(for: coolPropFluidName)
        let tK = temperature.value(in: .kelvin)
        // If Q == 1 (dew), T_bubble = T_dew - glide; if Q == 0 (bubble), T_bubble = T
        let tBubbleK = tK - quality.fraction * c.glideK
        let pBar = exp(c.a - c.b / tBubbleK)
        return try .bar(pBar)
    }

    func stateFromPT(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> BridgeStatePayload {
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let tK = temperature.value(in: .kelvin)
        let pBar = pressure.value(in: .bar)
        let phase: PhaseRegime
        if temperature < sat.bubble {
            phase = .subcooledLiquid
        } else if temperature > sat.dew {
            phase = .superheatedVapor
        } else {
            phase = .twoPhase
        }

        // Smooth synthetic h(T), s(P,T), rho(P,T) for deterministic verification
        let hKJ = (phase == .subcooledLiquid) ? (200.0 + 1.4 * (tK - 273.15)) : (400.0 + 0.9 * (tK - 273.15))
        let sKJ = 1.7 + 0.003 * (tK - 273.15) - 0.1 * log(pBar)
        let rho = (phase == .subcooledLiquid) ? 1200.0 : max(0.5, pBar * 4.5)

        return BridgeStatePayload(
            pressure: pressure,
            temperature: temperature,
            enthalpy: try .kJPerKg(hKJ),
            entropy: try .kJPerKgK(sKJ),
            density: try .kgPerM3(rho),
            quality: nil,
            phase: phase
        )
    }

    func stateFromPH(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> BridgeStatePayload {
        let tK = 273.15 + (enthalpy.value(in: .kilojoulePerKg) - 400.0) / 0.9
        return try stateFromPT(coolPropFluidName: coolPropFluidName, pressure: pressure, temperature: try .kelvin(tK))
    }

    func stateFromPS(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> BridgeStatePayload {
        let pBar = pressure.value(in: .bar)
        let sKJ = entropy.value(in: .kilojoulePerKgK)
        let tK = 273.15 + (sKJ - 1.7 + 0.1 * log(pBar)) / 0.003
        return try stateFromPT(coolPropFluidName: coolPropFluidName, pressure: pressure, temperature: try .kelvin(tK))
    }

    func stateFromTQ(
        coolPropFluidName: String,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let p = try saturationPressure(coolPropFluidName: coolPropFluidName, at: temperature, quality: quality)
        return try stateFromPQ(coolPropFluidName: coolPropFluidName, pressure: p, quality: quality)
    }

    func stateFromPQ(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let sat = try saturationTemperatures(coolPropFluidName: coolPropFluidName, at: pressure)
        let tBubbleK = sat.bubble.value(in: .kelvin)
        let tDewK = sat.dew.value(in: .kelvin)
        let tK = tBubbleK + quality.fraction * (tDewK - tBubbleK)
        let pBar = pressure.value(in: .bar)
        let phase: PhaseRegime
        if quality.fraction == 0.0 {
            phase = .saturatedLiquid
        } else if quality.fraction == 1.0 {
            phase = .saturatedVapor
        } else {
            phase = .twoPhase
        }
        let hKJ = 200.0 + quality.fraction * 200.0 + 0.5 * (tK - 273.15)
        let sKJ = 1.0 + quality.fraction * 0.7 - 0.05 * log(pBar)
        let rho = 1200.0 * (1.0 - quality.fraction) + max(0.5, pBar * 4.5) * quality.fraction

        return BridgeStatePayload(
            pressure: pressure,
            temperature: try .kelvin(tK),
            enthalpy: try .kJPerKg(hKJ),
            entropy: try .kJPerKgK(sKJ),
            density: try .kgPerM3(rho),
            quality: quality,
            phase: phase
        )
    }
}

// MARK: - Tests

final class ThermoEngineTests: XCTestCase {

    func testClosedNineRefrigerantsAndMetadata() {
        XCTAssertEqual(Refrigerant.allCases.count, 9)
        XCTAssertEqual(Refrigerant.R507.coolPropName, "R507A")
        XCTAssertEqual(Refrigerant.R404A.coolPropName, "R404A")
        XCTAssertEqual(Refrigerant.R448A.coolPropName, "R448A")
        XCTAssertEqual(Refrigerant.R449A.coolPropName, "R449A")

        XCTAssertEqual(Refrigerant.R32.ashraeSafetyClass, .a2l)
        XCTAssertEqual(Refrigerant.R290.ashraeSafetyClass, .a3)
        XCTAssertEqual(Refrigerant.R717.ashraeSafetyClass, .b2l)
        XCTAssertEqual(Refrigerant.R134a.ashraeSafetyClass, .a1)

        XCTAssertFalse(Refrigerant.R717.isCopperCompatible)
        XCTAssertTrue(Refrigerant.R290.isCopperCompatible)
        XCTAssertTrue(Refrigerant.R448A.isZeotropic)
        XCTAssertFalse(Refrigerant.R134a.isZeotropic)
        XCTAssertFalse(Refrigerant.R507.isZeotropic)
    }

    func testUnavailableBackendThrowsExplicitError() throws {
        let engine = CoolPropThermoEngine()
        XCTAssertEqual(engine.backendIdentifier, "unavailable")
        XCTAssertThrowsError(try engine.limits(for: .R134a)) { error in
            guard case .unavailableBackend = error as? ThermoError else {
                return XCTFail("Expected unavailableBackend, got \(error)")
            }
        }
    }

    func testBubbleDewGlideAndMidpointSolver() throws {
        let engine = CoolPropThermoEngine(bridge: StubCoolPropBridge())

        // Pure refrigerant: glide == 0 ΔK
        let pPure = try AbsolutePressure.bar(3.0)
        let satPure = try engine.saturationTemperatures(refrigerant: .R134a, at: pPure)
        XCTAssertEqual(satPure.bubbleTemp.value(in: .kelvin), satPure.dewTemp.value(in: .kelvin), accuracy: 1e-9)
        XCTAssertEqual(satPure.glide.value(in: .kelvinDelta), 0.0, accuracy: 1e-9)

        // Zeotropic blend R448A: dew > bubble, glide == 4.5 ΔK
        let tTarget = try Temperature.celsius(-10.0)
        let satDew = try engine.saturationPressures(refrigerant: .R448A, at: tTarget, reference: .dewPoint)
        let satBubble = try engine.saturationPressures(refrigerant: .R448A, at: tTarget, reference: .bubblePoint)
        let satMid = try engine.saturationPressures(refrigerant: .R448A, at: tTarget, reference: .midpoint)

        XCTAssertEqual(satDew.dewTemp.value(in: .celsius), -10.0, accuracy: 1e-9)
        XCTAssertEqual(satDew.bubbleTemp.value(in: .celsius), -14.5, accuracy: 1e-9)
        XCTAssertEqual(satDew.glide.value(in: .kelvinDelta), 4.5, accuracy: 1e-9)

        XCTAssertEqual(satBubble.bubbleTemp.value(in: .celsius), -10.0, accuracy: 1e-9)
        XCTAssertEqual(satBubble.dewTemp.value(in: .celsius), -5.5, accuracy: 1e-9)

        // IterativeMidpointSolver must satisfy 0.5 * (T_bubble + T_dew) == -10.0 °C
        let solvedMidC = satMid.temperature(for: .midpoint).value(in: .celsius)
        XCTAssertEqual(solvedMidC, -10.0, accuracy: 1e-5)
        XCTAssertEqual(satMid.bubbleTemp.value(in: .celsius), -12.25, accuracy: 1e-5)
        XCTAssertEqual(satMid.dewTemp.value(in: .celsius), -7.75, accuracy: 1e-5)
        XCTAssertLessThan(satDew.pressure, satMid.pressure)
        XCTAssertLessThan(satMid.pressure, satBubble.pressure)
    }

    func testEN12900DewBindingAndCycleStates() throws {
        let engine = CoolPropThermoEngine(bridge: StubCoolPropBridge())
        XCTAssertEqual(RatingStandard.en12900.defaultReference, .dewPoint)

        let tEvap = try Temperature.celsius(-10.0)
        let sh = try TemperatureDelta.nonNegative(value: 10.0, unit: .kelvinDelta)
        let suction = try engine.suctionVaporState(
            refrigerant: .R448A,
            evaporatingTemp: tEvap,
            reference: RatingStandard.en12900.defaultReference,
            superheat: sh
        )
        // Superheat is added to dewPoint (-10.0 °C) -> 0.0 °C
        XCTAssertEqual(suction.temperature.value(in: .celsius), 0.0, accuracy: 1e-9)
        XCTAssertEqual(suction.phase, .superheatedVapor)

        // Condensing at 45 °C dewPoint: bubblePoint is 40.5 °C; 3 K subcooling -> 37.5 °C
        let tCond = try Temperature.celsius(45.0)
        let sc = try TemperatureDelta.nonNegative(value: 3.0, unit: .kelvinDelta)
        let liquid = try engine.subcooledLiquidState(
            refrigerant: .R448A,
            condensingTemp: tCond,
            reference: RatingStandard.en12900.defaultReference,
            subcooling: sc
        )
        XCTAssertEqual(liquid.temperature.value(in: .celsius), 37.5, accuracy: 1e-9)
        XCTAssertEqual(liquid.phase, .subcooledLiquid)

        // Isentropic compression preserves entropy and raises temperature
        let dischIs = try engine.isentropicCompression(
            refrigerant: .R448A,
            suctionState: suction,
            dischargePressure: liquid.pressure
        )
        XCTAssertEqual(dischIs.entropy.value(in: .kilojoulePerKgK), suction.entropy.value(in: .kilojoulePerKgK), accuracy: 1e-9)
        XCTAssertGreaterThan(dischIs.temperature, suction.temperature)
    }

    func testBoundaryErrorsAndGuards() throws {
        let stub = StubCoolPropBridge()
        let engine = CoolPropThermoEngine(bridge: stub)

        // Critical & triple point guards
        XCTAssertThrowsError(
            try engine.saturationPressures(refrigerant: .R134a, at: try .celsius(101.0), reference: .dewPoint)
        ) { error in
            guard case .criticalPointExceeded = error as? ThermoError else {
                return XCTFail("Expected criticalPointExceeded, got \(error)")
            }
        }

        XCTAssertThrowsError(
            try engine.saturationPressures(refrigerant: .R134a, at: try .celsius(-103.0), reference: .midpoint)
        ) { error in
            guard case .belowTriplePoint = error as? ThermoError else {
                return XCTFail("Expected belowTriplePoint, got \(error)")
            }
        }

        XCTAssertThrowsError(
            try engine.saturationTemperatures(refrigerant: .R134a, at: try .bar(40.5))
        ) { error in
            guard case .criticalPointExceeded = error as? ThermoError else {
                return XCTFail("Expected criticalPointExceeded, got \(error)")
            }
        }

        XCTAssertThrowsError(
            try engine.stateFromPT(refrigerant: .R134a, pressure: try .bar(750.0), temperature: try .celsius(25.0))
        ) { error in
            guard case .outOfEOSBounds = error as? ThermoError else {
                return XCTFail("Expected outOfEOSBounds, got \(error)")
            }
        }

        // Invalid compression ratio (P_disch <= P_suction)
        let s1 = try engine.stateFromPT(refrigerant: .R134a, pressure: try .bar(5.0), temperature: try .celsius(20.0))
        XCTAssertThrowsError(
            try engine.isentropicCompression(refrigerant: .R134a, suctionState: s1, dischargePressure: try .bar(5.0))
        ) { error in
            guard case .invalidCompressionPressureRatio = error as? ThermoError else {
                return XCTFail("Expected invalidCompressionPressureRatio, got \(error)")
            }
        }

        // Negative glide detection
        stub.injectInvertedGlide = true
        XCTAssertThrowsError(
            try engine.saturationTemperatures(refrigerant: .R448A, at: try .bar(3.0))
        ) { error in
            guard case .negativeGlideComputed = error as? ThermoError else {
                return XCTFail("Expected negativeGlideComputed, got \(error)")
            }
        }
        stub.injectInvertedGlide = false

        // Refrigerant mismatch in isentropicCompression (no hidden R404A -> R507 substitution)
        let r404aSuction = try engine.stateFromPT(
            refrigerant: .R404A,
            pressure: try .bar(4.0),
            temperature: try .celsius(0.0)
        )
        XCTAssertThrowsError(
            try engine.isentropicCompression(
                refrigerant: .R507,
                suctionState: r404aSuction,
                dischargePressure: try .bar(15.0)
            )
        ) { error in
            XCTAssertEqual(error as? ThermoError, .refrigerantMismatch(expected: .R507, actual: .R404A))
        }

        // Invalid IterativeMidpointSolver configuration
        XCTAssertThrowsError(
            try IterativeMidpointSolver(tolerance: .zero, maxIterations: 100)
        ) { error in
            guard case .invalidSolverConfiguration = error as? ThermoError else {
                return XCTFail("Expected invalidSolverConfiguration, got \(error)")
            }
        }
        XCTAssertThrowsError(
            try IterativeMidpointSolver(tolerance: try .kelvinDelta(1e-6), maxIterations: 0)
        ) { error in
            guard case .invalidSolverConfiguration = error as? ThermoError else {
                return XCTFail("Expected invalidSolverConfiguration, got \(error)")
            }
        }

        // Codable negative-glide SaturationPair rejection
        let invertedSaturationJSON = Data(
            #"{"pressure":{"value":300000.0,"unit":"Pa(a)"},"bubbleTemp":{"value":270.0,"unit":"K"},"dewTemp":{"value":268.0,"unit":"K"}}"#.utf8
        )
        XCTAssertThrowsError(try JSONDecoder().decode(SaturationPair.self, from: invertedSaturationJSON))
    }
}
