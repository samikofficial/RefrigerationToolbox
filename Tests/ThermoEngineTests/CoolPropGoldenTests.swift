import CoreUnits
import Foundation
import XCTest
@testable import ThermoEngine

// MARK: - Reference Cycle DTOs

private struct CycleStateRefDTO: Codable {
    let pPa: Double
    let tK: Double
    let hJKg: Double
    let sJKgK: Double
    let rhoKgM3: Double?
    let q: Double?

    private enum CodingKeys: String, CodingKey {
        case pPa = "P_Pa"
        case tK = "T_K"
        case hJKg = "h_J_kg"
        case sJKgK = "s_J_kgK"
        case rhoKgM3 = "rho_kg_m3"
        case q = "Q"
    }
}

private struct CycleInputsRefDTO: Codable {
    let t0C: Double
    let tcC: Double
    let shK: Double
    let scK: Double

    private enum CodingKeys: String, CodingKey {
        case t0C = "T0_C"
        case tcC = "Tc_C"
        case shK = "SH_K"
        case scK = "SC_K"
    }
}

private struct CycleCaseRefDTO: Codable {
    let caseId: String
    let refrigerantCode: String
    let coolpropFluidName: String
    let referenceType: String
    let inputs: CycleInputsRefDTO
    let pEvapPa: Double
    let pCondPa: Double
    let tEvapBubbleK: Double
    let tEvapDewK: Double
    let tCondBubbleK: Double
    let tCondDewK: Double
    let evapGlideK: Double
    let condGlideK: Double
    let state1: CycleStateRefDTO
    let state2s: CycleStateRefDTO
    let state3: CycleStateRefDTO
    let state4: CycleStateRefDTO
    let q0JKg: Double
    let lsJKg: Double
    let qkJKg: Double
    let copTheo: Double

    private enum CodingKeys: String, CodingKey {
        case caseId = "case_id"
        case refrigerantCode = "refrigerant_code"
        case coolpropFluidName = "coolprop_fluid_name"
        case referenceType = "reference_type"
        case inputs
        case pEvapPa = "P_evap_Pa"
        case pCondPa = "P_cond_Pa"
        case tEvapBubbleK = "T_evap_bubble_K"
        case tEvapDewK = "T_evap_dew_K"
        case tCondBubbleK = "T_cond_bubble_K"
        case tCondDewK = "T_cond_dew_K"
        case evapGlideK = "evap_glide_K"
        case condGlideK = "cond_glide_K"
        case state1 = "state_1"
        case state2s = "state_2s"
        case state3 = "state_3"
        case state4 = "state_4"
        case q0JKg = "q0_J_kg"
        case lsJKg = "ls_J_kg"
        case qkJKg = "qk_J_kg"
        case copTheo = "COP_theo"
    }
}

private struct CycleReferenceBundleDTO: Codable {
    let schemaVersion: String
    let status: String
    let coolpropVersion: String
    let backend: String
    let totalCases: Int
    let cases: [CycleCaseRefDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case status
        case coolpropVersion = "coolprop_version"
        case backend
        case totalCases = "total_cases"
        case cases
    }
}

// MARK: - Golden & Boundary Tests against Verified CoolProp Reference Data

final class CoolPropGoldenTests: XCTestCase {

    private var repoRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ThermoEngineTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
    }

    private var saturationTableURL: URL {
        repoRootURL.appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
    }

    private var cycleReferenceURL: URL {
        repoRootURL.appendingPathComponent("data/verified/thermo_cycle_reference_cases.json")
    }

    private func makeBackend(strictTransportProperties: Bool = false) throws -> TabulatedCoolPropBackend {
        try TabulatedCoolPropBackend(
            fileURL: saturationTableURL,
            strictTransportProperties: strictTransportProperties
        )
    }

    // MARK: - Golden Test 1: All 9 Refrigerants Present & Valid Limits

    func testLoadAllNineRefrigerantsAndLimits() throws {
        let backend = try makeBackend()
        XCTAssertTrue(backend.backendIdentifier.contains("CoolPropTabulated"))

        XCTAssertEqual(Refrigerant.allCases.count, 9)
        for ref in Refrigerant.allCases {
            let lim = try backend.limits(for: ref)
            XCTAssertLessThan(lim.tripleTemp.value(in: .kelvin), lim.criticalTemp.value(in: .kelvin), "\(ref.rawValue) triple < critical")
            XCTAssertLessThan(lim.triplePressure.value(in: .pascal), lim.criticalPressure.value(in: .pascal), "\(ref.rawValue) P_triple < P_crit")
        }
    }

    // MARK: - Golden Test 2: Saturation P/T, Bubble/Dew/Glide/Midpoint across All 9 Refrigerants

    func testSaturationTableGoldenAllNineRefrigerants() throws {
        let backend = try makeBackend()
        let data = try Data(contentsOf: saturationTableURL)
        let bundle = try JSONDecoder().decode(CoolPropSaturationTableBundleDTO.self, from: data)
        XCTAssertEqual(bundle.refrigerants.count, 9)

        for table in bundle.refrigerants {
            guard let ref = Refrigerant(rawValue: table.refrigerantCode) else {
                XCTFail("Unknown refrigerant code in table: \(table.refrigerantCode)")
                continue
            }
            XCTAssertEqual(table.points.count, table.pointCount)
            XCTAssertGreaterThan(table.points.count, 50)

            let step = 4
            var indices = Array(stride(from: 0, to: table.points.count, by: step))
            if indices.last != table.points.count - 1 {
                indices.append(table.points.count - 1)
            }

            for idx in indices {
                let pt = table.points[idx]
                let p = try AbsolutePressure.pascal(pt.pAbsPa)
                let satFromP = try backend.saturationTemperatures(refrigerant: ref, at: p)
                XCTAssertEqual(satFromP.bubbleTemp.value(in: .kelvin), pt.tBubbleK, accuracy: 1e-4, "\(ref.rawValue) bubble at idx \(idx)")
                XCTAssertEqual(satFromP.dewTemp.value(in: .kelvin), pt.tDewK, accuracy: 1e-4, "\(ref.rawValue) dew at idx \(idx)")
                XCTAssertEqual(satFromP.glide.value(in: .kelvinDelta), pt.glideK, accuracy: 1e-4, "\(ref.rawValue) glide at idx \(idx)")

                let satBubble = try backend.saturationPressures(
                    refrigerant: ref,
                    at: try .kelvin(pt.tBubbleK),
                    reference: .bubblePoint
                )
                XCTAssertEqual(satBubble.pressure.value(in: .pascal), pt.pAbsPa, accuracy: pt.pAbsPa * 1e-4, "\(ref.rawValue) P(T_bubble)")

                let satDew = try backend.saturationPressures(
                    refrigerant: ref,
                    at: try .kelvin(pt.tDewK),
                    reference: .dewPoint
                )
                XCTAssertEqual(satDew.pressure.value(in: .pascal), pt.pAbsPa, accuracy: pt.pAbsPa * 1e-4, "\(ref.rawValue) P(T_dew)")

                // Midpoint convergence check away from very upper critical boundary
                if idx > 0 && idx < table.points.count - 1 {
                    let tMidK = 0.5 * (pt.tBubbleK + pt.tDewK)
                    let satMid = try backend.saturationPressures(
                        refrigerant: ref,
                        at: try .kelvin(tMidK),
                        reference: .midpoint
                    )
                    XCTAssertEqual(satMid.temperature(for: .midpoint).value(in: .kelvin), tMidK, accuracy: 5e-3, "\(ref.rawValue) midpoint")
                }

                if ref.glideClassification == .pure {
                    XCTAssertEqual(satFromP.glide.value(in: .kelvinDelta), 0.0, accuracy: 1e-6, "\(ref.rawValue) pure zero glide")
                }
            }
        }
    }

    // MARK: - Golden Test 3: No Hidden Refrigerant Substitution (R448A != R449A, R404A != R507)

    func testNoHiddenRefrigerantSubstitution() throws {
        let backend = try makeBackend()
        let testTempsC = [-40.0, -20.0, -10.0, 0.0, 20.0, 40.0]

        var maxDelta448_449_Pa = 0.0
        var maxDelta404_507_Pa = 0.0

        for tC in testTempsC {
            let t = try Temperature.celsius(tC)
            let p448 = try backend.saturationPressures(refrigerant: .R448A, at: t, reference: .dewPoint).pressure.value(in: .pascal)
            let p449 = try backend.saturationPressures(refrigerant: .R449A, at: t, reference: .dewPoint).pressure.value(in: .pascal)
            maxDelta448_449_Pa = max(maxDelta448_449_Pa, abs(p448 - p449))

            let p404 = try backend.saturationPressures(refrigerant: .R404A, at: t, reference: .dewPoint).pressure.value(in: .pascal)
            let p507 = try backend.saturationPressures(refrigerant: .R507, at: t, reference: .dewPoint).pressure.value(in: .pascal)
            maxDelta404_507_Pa = max(maxDelta404_507_Pa, abs(p404 - p507))
        }

        // Verified CoolProp differences on -40..+40 °C dew curve (> 7.7 kPa R448A/R449A, > 53 kPa R404A/R507)
        XCTAssertGreaterThan(maxDelta448_449_Pa, 5_000.0, "R448A and R449A must remain distinct")
        XCTAssertGreaterThan(maxDelta404_507_Pa, 40_000.0, "R404A and R507 must remain distinct")

        // Positive glide check on zeotropic R448A / R449A at 0 °C
        let p0_448 = try backend.saturationPressures(refrigerant: .R448A, at: try .celsius(0.0), reference: .dewPoint)
        let p0_449 = try backend.saturationPressures(refrigerant: .R449A, at: try .celsius(0.0), reference: .dewPoint)
        XCTAssertGreaterThan(p0_448.glide.value(in: .kelvinDelta), 3.0)
        XCTAssertGreaterThan(p0_449.glide.value(in: .kelvinDelta), 3.0)
    }

    // MARK: - Golden Test 4: All 21 CoolProp Cycle Reference Cases

    func testCycleReferenceCasesGolden() throws {
        let backend = try makeBackend()
        let data = try Data(contentsOf: cycleReferenceURL)
        let bundle = try JSONDecoder().decode(CycleReferenceBundleDTO.self, from: data)
        XCTAssertEqual(bundle.cases.count, bundle.totalCases)
        XCTAssertEqual(bundle.cases.count, 21)

        var r448aDewEvapPa: Double?
        var r448aBubbleEvapPa: Double?

        for c in bundle.cases {
            guard let ref = Refrigerant(rawValue: c.refrigerantCode) else {
                XCTFail("Unknown refrigerant in cycle reference: \(c.refrigerantCode)")
                continue
            }
            let refType: TemperatureReference = (c.referenceType == "bubble") ? .bubblePoint : .dewPoint

            let t0 = try Temperature.celsius(c.inputs.t0C)
            let tc = try Temperature.celsius(c.inputs.tcC)
            let sh = try TemperatureDelta.kelvinDelta(c.inputs.shK)
            let sc = try TemperatureDelta.kelvinDelta(c.inputs.scK)

            let evapSat = try backend.saturationPressures(refrigerant: ref, at: t0, reference: refType)
            let condSat = try backend.saturationPressures(refrigerant: ref, at: tc, reference: refType)

            if ref == .R448A && c.caseId == "Case_A_EN12900_MT" { r448aDewEvapPa = evapSat.pressure.value(in: .pascal) }
            if ref == .R448A && c.caseId == "Case_C_BubbleRef" { r448aBubbleEvapPa = evapSat.pressure.value(in: .pascal) }

            XCTAssertEqual(evapSat.pressure.value(in: .pascal), c.pEvapPa, accuracy: c.pEvapPa * 0.002, "\(c.caseId) P_evap")
            XCTAssertEqual(condSat.pressure.value(in: .pascal), c.pCondPa, accuracy: c.pCondPa * 0.002, "\(c.caseId) P_cond")
            XCTAssertEqual(evapSat.bubbleTemp.value(in: .kelvin), c.tEvapBubbleK, accuracy: 0.05, "\(c.caseId) T_evap_bubble")
            XCTAssertEqual(evapSat.dewTemp.value(in: .kelvin), c.tEvapDewK, accuracy: 0.05, "\(c.caseId) T_evap_dew")
            XCTAssertEqual(condSat.bubbleTemp.value(in: .kelvin), c.tCondBubbleK, accuracy: 0.05, "\(c.caseId) T_cond_bubble")
            XCTAssertEqual(condSat.dewTemp.value(in: .kelvin), c.tCondDewK, accuracy: 0.05, "\(c.caseId) T_cond_dew")
            XCTAssertEqual(evapSat.glide.value(in: .kelvinDelta), c.evapGlideK, accuracy: 0.05, "\(c.caseId) evap glide")
            XCTAssertEqual(condSat.glide.value(in: .kelvinDelta), c.condGlideK, accuracy: 0.05, "\(c.caseId) cond glide")

            let s1 = try backend.suctionVaporState(
                refrigerant: ref,
                evaporatingTemp: t0,
                reference: refType,
                superheat: sh
            )
            let s2s = try backend.isentropicCompression(
                refrigerant: ref,
                suctionState: s1,
                dischargePressure: condSat.pressure
            )
            let s3 = try backend.subcooledLiquidState(
                refrigerant: ref,
                condensingTemp: tc,
                reference: refType,
                subcooling: sc
            )
            let s4 = try backend.stateFromPH(refrigerant: ref, pressure: evapSat.pressure, enthalpy: s3.enthalpy)

            let h1 = s1.enthalpy.value(in: .joulePerKg)
            let h2s = s2s.enthalpy.value(in: .joulePerKg)
            let h3 = s3.enthalpy.value(in: .joulePerKg)
            let h4 = s4.enthalpy.value(in: .joulePerKg)
            let q0 = h1 - h4
            let ls = h2s - h1
            let cop = q0 / ls

            XCTAssertEqual(h1, c.state1.hJKg, accuracy: abs(c.state1.hJKg) * 0.015, "\(c.caseId) h1")
            XCTAssertEqual(h3, c.state3.hJKg, accuracy: abs(c.state3.hJKg) * 0.015, "\(c.caseId) h3")
            XCTAssertEqual(q0, c.q0JKg, accuracy: c.q0JKg * 0.02, "\(c.caseId) q0")
            XCTAssertEqual(h2s, c.state2s.hJKg, accuracy: abs(c.state2s.hJKg) * 0.03, "\(c.caseId) h2s")
            XCTAssertEqual(ls, c.lsJKg, accuracy: c.lsJKg * 0.15, "\(c.caseId) ls")
            XCTAssertEqual(cop, c.copTheo, accuracy: c.copTheo * 0.15, "\(c.caseId) COP_theo")
        }

        // Verify explicit bubble vs dew reference binding produces measurably distinct pressures on R448A
        if let pDew = r448aDewEvapPa, let pBub = r448aBubbleEvapPa {
            XCTAssertGreaterThan(pBub, pDew + 50_000.0, "Bubble reference at -10 °C yields higher P_evap than Dew on R448A")
        } else {
            XCTFail("Expected both R448A Case A (dew) and Case C (bubble) in reference cases")
        }
    }

    // MARK: - Boundary Tests: Zero Extrapolation & Missing Transport Properties

    func testZeroExtrapolationRejectsOutOfRangeInputs() throws {
        let backend = try makeBackend()

        // Below T_min (-60 °C)
        XCTAssertThrowsError(
            try backend.saturationPressures(refrigerant: .R404A, at: try .celsius(-65.0), reference: .dewPoint)
        ) { error in
            guard case ThermoError.outOfEOSBounds = error else {
                return XCTFail("Expected ThermoError.outOfEOSBounds, got \(error)")
            }
        }

        // Above T_max for R404A (near-critical cutoff ~66 °C)
        XCTAssertThrowsError(
            try backend.saturationPressures(refrigerant: .R404A, at: try .celsius(80.0), reference: .dewPoint)
        ) { error in
            guard case ThermoError.outOfEOSBounds = error else {
                return XCTFail("Expected ThermoError.outOfEOSBounds, got \(error)")
            }
        }

        // Below P_min for R134a
        XCTAssertThrowsError(
            try backend.saturationTemperatures(refrigerant: .R134a, at: try .bar(0.05))
        ) { error in
            guard case ThermoError.outOfEOSBounds = error else {
                return XCTFail("Expected ThermoError.outOfEOSBounds, got \(error)")
            }
        }

        // Above P_max for R134a (above P_crit ~40.59 bar)
        XCTAssertThrowsError(
            try backend.saturationTemperatures(refrigerant: .R134a, at: try .bar(45.0))
        ) { error in
            guard case ThermoError.outOfEOSBounds = error else {
                return XCTFail("Expected ThermoError.outOfEOSBounds, got \(error)")
            }
        }
    }

    func testNullTransportPropertiesNeverInventedAndThrowInStrictMode() throws {
        // R448A has null mu_liq / k_liq in CoolProp table at -60 °C (213.15 K)
        let lenientBackend = try makeBackend(strictTransportProperties: false)
        let satLiq = try lenientBackend.stateFromTQ(
            refrigerant: .R448A,
            temperature: try .kelvin(213.15),
            quality: .saturatedLiquid
        )
        XCTAssertNil(satLiq.dynamicViscosity, "Null mu_liq must stay nil instead of being fabricated")
        XCTAssertNil(satLiq.thermalConductivity, "Null k_liq must stay nil instead of being fabricated")

        let strictBackend = try makeBackend(strictTransportProperties: true)
        XCTAssertThrowsError(
            try strictBackend.stateFromTQ(
                refrigerant: .R448A,
                temperature: try .kelvin(213.15),
                quality: .saturatedLiquid
            )
        ) { error in
            guard case ThermoError.missingTransportProperty(let ref, let prop, _) = error else {
                return XCTFail("Expected ThermoError.missingTransportProperty, got \(error)")
            }
            XCTAssertEqual(ref, .R448A)
            XCTAssertEqual(prop, "mu_liq")
        }
    }

    func testCorruptJSONThrowsUnavailableBackend() {
        let badData = Data("{\"invalid\":true}".utf8)
        XCTAssertThrowsError(try TabulatedCoolPropBackend(jsonData: badData)) { error in
            guard case ThermoError.unavailableBackend = error else {
                return XCTFail("Expected ThermoError.unavailableBackend, got \(error)")
            }
        }
    }
}
