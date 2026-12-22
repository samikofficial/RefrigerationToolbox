import CoreUnits
import Foundation

// MARK: - JSON Decodable Structures for Verified CoolProp Saturation Tables

public struct CoolPropSaturationPointDTO: Sendable, Codable {
    public let pAbsPa: Double
    public let tBubbleK: Double
    public let tDewK: Double
    public let glideK: Double
    public let hLiq: Double
    public let hVap: Double
    public let sLiq: Double
    public let sVap: Double
    public let rhoLiq: Double
    public let rhoVap: Double
    public let cpLiq: Double?
    public let cpVap: Double?
    public let muLiq: Double?
    public let muVap: Double?
    public let kLiq: Double?
    public let kVap: Double?

    private enum CodingKeys: String, CodingKey {
        case pAbsPa = "P_abs_Pa"
        case tBubbleK = "T_bubble_K"
        case tDewK = "T_dew_K"
        case glideK = "glide_K"
        case hLiq = "h_liq"
        case hVap = "h_vap"
        case sLiq = "s_liq"
        case sVap = "s_vap"
        case rhoLiq = "rho_liq"
        case rhoVap = "rho_vap"
        case cpLiq = "cp_liq"
        case cpVap = "cp_vap"
        case muLiq = "mu_liq"
        case muVap = "mu_vap"
        case kLiq = "k_liq"
        case kVap = "k_vap"
    }
}

public struct CoolPropRefrigerantTableDTO: Sendable, Codable {
    public let refrigerantCode: String
    public let coolpropFluidName: String
    public let backend: String
    public let isPure: Bool
    public let tTripleK: Double
    public let tCritK: Double
    public let pCritPa: Double
    public let molarMassKgMol: Double
    public let gridStepK: Double
    public let skippedNearCriticalTK: [Double]
    public let pointCount: Int
    public let points: [CoolPropSaturationPointDTO]

    private enum CodingKeys: String, CodingKey {
        case refrigerantCode = "refrigerant_code"
        case coolpropFluidName = "coolprop_fluid_name"
        case backend
        case isPure = "is_pure"
        case tTripleK = "T_triple_K"
        case tCritK = "T_crit_K"
        case pCritPa = "P_crit_Pa"
        case molarMassKgMol = "molar_mass_kg_mol"
        case gridStepK = "grid_step_K"
        case skippedNearCriticalTK = "skipped_near_critical_T_K"
        case pointCount = "point_count"
        case points
    }
}

public struct CoolPropSaturationTableBundleDTO: Sendable, Codable {
    public let schemaVersion: String
    public let status: String
    public let coolpropVersion: String
    public let backend: String
    public let refrigerants: [CoolPropRefrigerantTableDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case status
        case coolpropVersion = "coolprop_version"
        case backend
        case refrigerants
    }
}

// MARK: - Plan B Tabulated CoolProp ThermoProvider (Zero Extrapolation)

/// Plan B `ThermoProvider` backed strictly by verified CoolProp saturation tables (`thermo_saturation_tables_v1.json`).
/// Enforces zero extrapolation outside `[T_min, T_max]` / `[P_min, P_max]` and never substitutes default transport properties for `null`.
public final class TabulatedCoolPropBackend: ThermoProvider {
    public let backendIdentifier: String
    public let strictTransportProperties: Bool
    private let tablesByRefrigerant: [Refrigerant: CoolPropRefrigerantTableDTO]
    private let midpointSolver: IterativeMidpointSolver

    public init(
        jsonData: Data,
        strictTransportProperties: Bool = false,
        midpointSolver: IterativeMidpointSolver = .standard
    ) throws {
        let bundle: CoolPropSaturationTableBundleDTO
        do {
            bundle = try JSONDecoder().decode(CoolPropSaturationTableBundleDTO.self, from: jsonData)
        } catch {
            throw ThermoError.unavailableBackend(
                detail: "Failed to decode verified CoolProp saturation tables: \(error.localizedDescription)"
            )
        }

        var map: [Refrigerant: CoolPropRefrigerantTableDTO] = [:]
        for entry in bundle.refrigerants {
            guard let ref = Refrigerant(rawValue: entry.refrigerantCode) else {
                continue
            }
            guard entry.points.count >= 2 else {
                throw ThermoError.unavailableBackend(
                    detail: "Refrigerant \(ref.rawValue) saturation table has fewer than 2 points."
                )
            }
            // Validate strictly increasing P_abs, T_bubble, T_dew and finite core thermodynamic fields
            for i in 0..<entry.points.count {
                let p = entry.points[i]
                guard p.pAbsPa.isFinite && p.pAbsPa > 0,
                      p.tBubbleK.isFinite && p.tBubbleK > 0,
                      p.tDewK.isFinite && p.tDewK >= p.tBubbleK,
                      p.rhoLiq.isFinite && p.rhoLiq > 0,
                      p.rhoVap.isFinite && p.rhoVap > 0,
                      p.hLiq.isFinite && p.hVap.isFinite && p.hVap > p.hLiq,
                      p.sLiq.isFinite && p.sVap.isFinite && p.sVap > p.sLiq
                else {
                    throw ThermoError.unavailableBackend(
                        detail: "Corrupt or non-finite entry in \(ref.rawValue) saturation table at index \(i)."
                    )
                }
                if i > 0 {
                    let prev = entry.points[i - 1]
                    guard p.pAbsPa > prev.pAbsPa,
                          p.tBubbleK > prev.tBubbleK,
                          p.tDewK > prev.tDewK
                    else {
                        throw ThermoError.unavailableBackend(
                            detail: "Non-monotonic saturation grid for \(ref.rawValue) at index \(i)."
                        )
                    }
                }
            }
            map[ref] = entry
        }

        self.tablesByRefrigerant = map
        self.strictTransportProperties = strictTransportProperties
        self.midpointSolver = midpointSolver
        self.backendIdentifier = "CoolPropTabulated(\(bundle.coolpropVersion)/\(bundle.backend))"
    }

    public convenience init(
        fileURL: URL,
        strictTransportProperties: Bool = false,
        midpointSolver: IterativeMidpointSolver = .standard
    ) throws {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw ThermoError.unavailableBackend(
                detail: "Missing CoolProp table file at \(fileURL.path): \(error.localizedDescription)"
            )
        }
        try self.init(
            jsonData: data,
            strictTransportProperties: strictTransportProperties,
            midpointSolver: midpointSolver
        )
    }

    // MARK: - ThermoProvider

    public func limits(for refrigerant: Refrigerant) throws -> RefrigerantLimits {
        let table = try table(for: refrigerant)
        guard let first = table.points.first, let last = table.points.last else {
            throw ThermoError.unavailableBackend(detail: "Empty table for \(refrigerant.rawValue).")
        }
        return RefrigerantLimits(
            tripleTemp: try Temperature.kelvin(max(table.tTripleK, first.tBubbleK)),
            triplePressure: try AbsolutePressure.pascal(first.pAbsPa),
            criticalTemp: try Temperature.kelvin(min(table.tCritK, last.tDewK)),
            criticalPressure: try AbsolutePressure.pascal(min(table.pCritPa, last.pAbsPa)),
            maxTemp: try Temperature.kelvin(last.tDewK),
            maxPressure: try AbsolutePressure.pascal(last.pAbsPa)
        )
    }

    /// Exact tabulated pressure bounds `[pMin, pMax]` inside which zero-extrapolation interpolation is permitted.
    public func tabulatedPressureBounds(for refrigerant: Refrigerant) throws -> (min: AbsolutePressure, max: AbsolutePressure) {
        let table = try table(for: refrigerant)
        guard let first = table.points.first, let last = table.points.last else {
            throw ThermoError.unavailableBackend(detail: "Empty table for \(refrigerant.rawValue).")
        }
        return (try AbsolutePressure.pascal(first.pAbsPa), try AbsolutePressure.pascal(last.pAbsPa))
    }

    public func saturationTemperatures(
        refrigerant: Refrigerant,
        at pressure: AbsolutePressure
    ) throws -> SaturationPair {
        let table = try table(for: refrigerant)
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pressure.value(in: .pascal))
        return try SaturationPair(
            pressure: pressure,
            bubbleTemp: try Temperature.kelvin(row.tBubbleK),
            dewTemp: try Temperature.kelvin(row.tDewK)
        )
    }

    public func saturationPressures(
        refrigerant: Refrigerant,
        at temperature: Temperature,
        reference: TemperatureReference
    ) throws -> SaturationPair {
        let table = try table(for: refrigerant)
        let tempK = temperature.value(in: .kelvin)

        switch reference {
        case .bubblePoint:
            let pPa = try interpolatePressure(
                table: table,
                refrigerant: refrigerant,
                targetTempK: tempK,
                keyPath: \.tBubbleK
            )
            return try saturationTemperatures(refrigerant: refrigerant, at: try AbsolutePressure.pascal(pPa))

        case .dewPoint:
            let pPa = try interpolatePressure(
                table: table,
                refrigerant: refrigerant,
                targetTempK: tempK,
                keyPath: \.tDewK
            )
            return try saturationTemperatures(refrigerant: refrigerant, at: try AbsolutePressure.pascal(pPa))

        case .midpoint:
            let lim = try limits(for: refrigerant)
            return try midpointSolver.solve(
                refrigerant: refrigerant,
                targetMidpointTemp: temperature,
                limits: lim
            ) { candidatePressure in
                try self.saturationTemperatures(refrigerant: refrigerant, at: candidatePressure)
            }
        }
    }

    public func stateFromPQ(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> ThermodynamicState {
        let table = try table(for: refrigerant)
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pressure.value(in: .pascal))
        return try buildTwoPhaseState(refrigerant: refrigerant, row: row, quality: quality)
    }

    public func stateFromTQ(
        refrigerant: Refrigerant,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> ThermodynamicState {
        let table = try table(for: refrigerant)
        let tempK = temperature.value(in: .kelvin)
        // Strict linear mapping across [T_bubble, T_dew] for pure fluids; for mixtures at exact Q=0/Q=1, invert directly.
        let pPa: Double
        if quality.fraction <= 0.0 {
            pPa = try interpolatePressure(table: table, refrigerant: refrigerant, targetTempK: tempK, keyPath: \.tBubbleK)
        } else if quality.fraction >= 1.0 {
            pPa = try interpolatePressure(table: table, refrigerant: refrigerant, targetTempK: tempK, keyPath: \.tDewK)
        } else {
            let pLiq = try interpolatePressure(table: table, refrigerant: refrigerant, targetTempK: tempK, keyPath: \.tBubbleK)
            let pVap = try interpolatePressure(table: table, refrigerant: refrigerant, targetTempK: tempK, keyPath: \.tDewK)
            pPa = (1.0 - quality.fraction) * pLiq + quality.fraction * pVap
        }
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pPa)
        return try buildTwoPhaseState(refrigerant: refrigerant, row: row, quality: quality)
    }

    public func stateFromPT(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> ThermodynamicState {
        let table = try table(for: refrigerant)
        let pPa = pressure.value(in: .pascal)
        let tempK = temperature.value(in: .kelvin)
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pPa)

        if tempK < row.tBubbleK - 1e-6 {
            // Subcooled liquid: requires verified cp_liq (never defaults)
            guard let cpLiq = row.cpLiq else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_liq",
                    detail: "Required for subcooled liquid enthalpy/entropy at P=\(pressure.value(in: .bar)) bar(a)."
                )
            }
            let dT = row.tBubbleK - tempK
            let h = row.hLiq - cpLiq * dT
            let s = row.sLiq - cpLiq * log(row.tBubbleK / tempK)
            let rhoSubcooled: Double
            if let first = table.points.first, tempK >= first.tBubbleK {
                let satAtT = try interpolateAtBubbleTemp(table: table, refrigerant: refrigerant, targetTempK: tempK)
                rhoSubcooled = satAtT.rhoLiq
            } else {
                rhoSubcooled = row.rhoLiq
            }
            return try buildSinglePhaseState(
                refrigerant: refrigerant,
                pressure: pressure,
                tempK: tempK,
                h: h,
                s: s,
                rho: rhoSubcooled,
                cp: cpLiq,
                mu: row.muLiq,
                k: row.kLiq,
                phase: .subcooledLiquid
            )
        } else if tempK > row.tDewK + 1e-6 {
            // Superheated vapor: requires verified cp_vap (never defaults)
            guard let cpVap = row.cpVap else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_vap",
                    detail: "Required for superheated vapor enthalpy/entropy at P=\(pressure.value(in: .bar)) bar(a)."
                )
            }
            let dT = tempK - row.tDewK
            let h = row.hVap + cpVap * dT
            let s = row.sVap + cpVap * log(tempK / row.tDewK)
            let rho = row.rhoVap * (row.tDewK / tempK)
            return try buildSinglePhaseState(
                refrigerant: refrigerant,
                pressure: pressure,
                tempK: tempK,
                h: h,
                s: s,
                rho: rho,
                cp: cpVap,
                mu: row.muVap,
                k: row.kVap,
                phase: .superheatedVapor
            )
        } else {
            let denom = row.tDewK - row.tBubbleK
            let q = denom > 1e-9 ? max(0.0, min(1.0, (tempK - row.tBubbleK) / denom)) : 0.5
            return try buildTwoPhaseState(refrigerant: refrigerant, row: row, quality: try VaporQuality(fraction: q))
        }
    }

    public func stateFromPH(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> ThermodynamicState {
        let table = try table(for: refrigerant)
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pressure.value(in: .pascal))
        let h = enthalpy.value(in: .joulePerKg)

        if h >= row.hLiq - 1e-6 && h <= row.hVap + 1e-6 {
            let q = max(0.0, min(1.0, (h - row.hLiq) / (row.hVap - row.hLiq)))
            return try buildTwoPhaseState(refrigerant: refrigerant, row: row, quality: try VaporQuality(fraction: q))
        } else if h < row.hLiq {
            guard let cpLiq = row.cpLiq else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_liq",
                    detail: "Required for subcooled PH evaluation."
                )
            }
            let tempK = row.tBubbleK - (row.hLiq - h) / cpLiq
            return try stateFromPT(refrigerant: refrigerant, pressure: pressure, temperature: try Temperature.kelvin(tempK))
        } else {
            guard let cpVap = row.cpVap else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_vap",
                    detail: "Required for superheated PH evaluation."
                )
            }
            let tempK = row.tDewK + (h - row.hVap) / cpVap
            return try stateFromPT(refrigerant: refrigerant, pressure: pressure, temperature: try Temperature.kelvin(tempK))
        }
    }

    public func stateFromPS(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> ThermodynamicState {
        let table = try table(for: refrigerant)
        let row = try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pressure.value(in: .pascal))
        let s = entropy.value(in: .joulePerKgK)

        if s >= row.sLiq - 1e-6 && s <= row.sVap + 1e-6 {
            let q = max(0.0, min(1.0, (s - row.sLiq) / (row.sVap - row.sLiq)))
            return try buildTwoPhaseState(refrigerant: refrigerant, row: row, quality: try VaporQuality(fraction: q))
        } else if s < row.sLiq {
            guard let cpLiq = row.cpLiq else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_liq",
                    detail: "Required for subcooled PS evaluation."
                )
            }
            let tempK = row.tBubbleK * exp((s - row.sLiq) / cpLiq)
            return try stateFromPT(refrigerant: refrigerant, pressure: pressure, temperature: try Temperature.kelvin(tempK))
        } else {
            guard let cpVap = row.cpVap else {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: "cp_vap",
                    detail: "Required for superheated PS evaluation."
                )
            }
            let tempK = row.tDewK * exp((s - row.sVap) / cpVap)
            return try stateFromPT(refrigerant: refrigerant, pressure: pressure, temperature: try Temperature.kelvin(tempK))
        }
    }

    // MARK: - Private Interpolation Helpers (Strictly No Extrapolation)

    private struct InterpolatedRow {
        let pAbsPa: Double
        let tBubbleK: Double
        let tDewK: Double
        let hLiq: Double
        let hVap: Double
        let sLiq: Double
        let sVap: Double
        let rhoLiq: Double
        let rhoVap: Double
        let cpLiq: Double?
        let cpVap: Double?
        let muLiq: Double?
        let muVap: Double?
        let kLiq: Double?
        let kVap: Double?
    }

    private func table(for refrigerant: Refrigerant) throws -> CoolPropRefrigerantTableDTO {
        guard let t = tablesByRefrigerant[refrigerant] else {
            throw ThermoError.unavailableBackend(detail: "Refrigerant \(refrigerant.rawValue) not loaded in tabulated bundle.")
        }
        return t
    }

    private func interpolatePressure(
        table: CoolPropRefrigerantTableDTO,
        refrigerant: Refrigerant,
        targetTempK: Double,
        keyPath: KeyPath<CoolPropSaturationPointDTO, Double>
    ) throws -> Double {
        let pts = table.points
        let tMin = pts.first![keyPath: keyPath]
        let tMax = pts.last![keyPath: keyPath]

        if targetTempK < tMin - 1e-6 {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Temperature \(String(format: "%.2f", targetTempK - 273.15)) °C is below tabulated minimum \(String(format: "%.2f", tMin - 273.15)) °C (extrapolation prohibited)."
            )
        }
        if targetTempK > tMax + 1e-6 {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Temperature \(String(format: "%.2f", targetTempK - 273.15)) °C exceeds tabulated maximum \(String(format: "%.2f", tMax - 273.15)) °C (extrapolation prohibited)."
            )
        }

        let clampedT = max(tMin, min(tMax, targetTempK))
        let idx = upperBracketIndex(count: pts.count) { i in pts[i][keyPath: keyPath] >= clampedT }
        let p0 = pts[idx - 1]
        let p1 = pts[idx]
        let t0 = p0[keyPath: keyPath]
        let t1 = p1[keyPath: keyPath]
        let alpha = (t1 > t0) ? (clampedT - t0) / (t1 - t0) : 0.0
        // Clausius-Clapeyron log-linear interpolation in P
        let lnP = log(p0.pAbsPa) + alpha * (log(p1.pAbsPa) - log(p0.pAbsPa))
        return exp(lnP)
    }

    private func interpolateAtBubbleTemp(
        table: CoolPropRefrigerantTableDTO,
        refrigerant: Refrigerant,
        targetTempK: Double
    ) throws -> InterpolatedRow {
        let pPa = try interpolatePressure(table: table, refrigerant: refrigerant, targetTempK: targetTempK, keyPath: \.tBubbleK)
        return try interpolateAtPressure(table: table, refrigerant: refrigerant, pressurePa: pPa)
    }

    private func interpolateAtPressure(
        table: CoolPropRefrigerantTableDTO,
        refrigerant: Refrigerant,
        pressurePa: Double
    ) throws -> InterpolatedRow {
        let pts = table.points
        let pMin = pts.first!.pAbsPa
        let pMax = pts.last!.pAbsPa

        if pressurePa < pMin * (1.0 - 1e-6) {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Pressure \(String(format: "%.4f", pressurePa / 1e5)) bar(a) is below tabulated minimum \(String(format: "%.4f", pMin / 1e5)) bar(a) (extrapolation prohibited)."
            )
        }
        if pressurePa > pMax * (1.0 + 1e-6) {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Pressure \(String(format: "%.4f", pressurePa / 1e5)) bar(a) exceeds tabulated maximum \(String(format: "%.4f", pMax / 1e5)) bar(a) (extrapolation prohibited)."
            )
        }

        let clampedP = max(pMin, min(pMax, pressurePa))
        let idx = upperBracketIndex(count: pts.count) { i in pts[i].pAbsPa >= clampedP }
        let a = pts[idx - 1]
        let b = pts[idx]
        let lnA = log(a.pAbsPa)
        let lnB = log(b.pAbsPa)
        let alpha = (lnB > lnA) ? (log(clampedP) - lnA) / (lnB - lnA) : 0.0

        return InterpolatedRow(
            pAbsPa: clampedP,
            tBubbleK: lerp(a.tBubbleK, b.tBubbleK, alpha),
            tDewK: lerp(a.tDewK, b.tDewK, alpha),
            hLiq: lerp(a.hLiq, b.hLiq, alpha),
            hVap: lerp(a.hVap, b.hVap, alpha),
            sLiq: lerp(a.sLiq, b.sLiq, alpha),
            sVap: lerp(a.sVap, b.sVap, alpha),
            rhoLiq: lerp(a.rhoLiq, b.rhoLiq, alpha),
            rhoVap: lerp(a.rhoVap, b.rhoVap, alpha),
            cpLiq: lerpOptional(a.cpLiq, b.cpLiq, alpha),
            cpVap: lerpOptional(a.cpVap, b.cpVap, alpha),
            muLiq: lerpOptional(a.muLiq, b.muLiq, alpha),
            muVap: lerpOptional(a.muVap, b.muVap, alpha),
            kLiq: lerpOptional(a.kLiq, b.kLiq, alpha),
            kVap: lerpOptional(a.kVap, b.kVap, alpha)
        )
    }

    private func buildTwoPhaseState(
        refrigerant: Refrigerant,
        row: InterpolatedRow,
        quality: VaporQuality
    ) throws -> ThermodynamicState {
        let q = quality.fraction
        let p = try AbsolutePressure.pascal(row.pAbsPa)
        let tempK = lerp(row.tBubbleK, row.tDewK, q)
        let h = lerp(row.hLiq, row.hVap, q)
        let s = lerp(row.sLiq, row.sVap, q)
        let rho = 1.0 / ((1.0 - q) / row.rhoLiq + q / row.rhoVap)

        let cpOpt: Double?
        let muOpt: Double?
        let kOpt: Double?
        let phase: PhaseRegime
        if q <= 0.0 {
            phase = .saturatedLiquid
            cpOpt = row.cpLiq.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
            muOpt = row.muLiq.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
            // Treat unphysical non-positive CoolProp transport values (e.g. R449A k_liq at -60..-56 °C) as unavailable.
            kOpt = row.kLiq.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
        } else if q >= 1.0 {
            phase = .saturatedVapor
            cpOpt = row.cpVap.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
            muOpt = row.muVap.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
            kOpt = row.kVap.flatMap { ($0.isFinite && $0 > 0) ? $0 : nil }
        } else {
            phase = .twoPhase
            cpOpt = nil
            muOpt = nil
            kOpt = nil
        }

        if strictTransportProperties && (q <= 0.0 || q >= 1.0) {
            if muOpt == nil {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: q <= 0.0 ? "mu_liq" : "mu_vap",
                    detail: "Null transport viscosity in CoolProp table at T=\(String(format: "%.2f", tempK - 273.15)) °C."
                )
            }
            if kOpt == nil {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: q <= 0.0 ? "k_liq" : "k_vap",
                    detail: "Null thermal conductivity in CoolProp table at T=\(String(format: "%.2f", tempK - 273.15)) °C."
                )
            }
            if cpOpt == nil {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: q <= 0.0 ? "cp_liq" : "cp_vap",
                    detail: "Null specific heat capacity in CoolProp table at T=\(String(format: "%.2f", tempK - 273.15)) °C."
                )
            }
        }

        return ThermodynamicState(
            refrigerant: refrigerant,
            pressure: p,
            temperature: try Temperature.kelvin(tempK),
            enthalpy: try Enthalpy.jPerKg(h),
            entropy: try Entropy.jPerKgK(s),
            density: try Density.kgPerM3(rho),
            dynamicViscosity: try muOpt.map { try DynamicViscosity(value: $0, unit: .pascalSecond) },
            thermalConductivity: try kOpt.map { try ThermalConductivity.wPerMK($0) },
            specificHeatCapacity: try cpOpt.map { try SpecificHeatCapacity(value: $0, unit: .joulePerKgK) },
            quality: quality,
            phase: phase,
            backendId: backendIdentifier
        )
    }

    private func buildSinglePhaseState(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        tempK: Double,
        h: Double,
        s: Double,
        rho: Double,
        cp: Double,
        mu: Double?,
        k: Double?,
        phase: PhaseRegime
    ) throws -> ThermodynamicState {
        if strictTransportProperties {
            if mu == nil {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: phase == .subcooledLiquid ? "mu_liq" : "mu_vap",
                    detail: "Null transport viscosity at P=\(pressure.value(in: .bar)) bar(a)."
                )
            }
            if k == nil {
                throw ThermoError.missingTransportProperty(
                    refrigerant: refrigerant,
                    property: phase == .subcooledLiquid ? "k_liq" : "k_vap",
                    detail: "Null thermal conductivity at P=\(pressure.value(in: .bar)) bar(a)."
                )
            }
        }
        return ThermodynamicState(
            refrigerant: refrigerant,
            pressure: pressure,
            temperature: try Temperature.kelvin(tempK),
            enthalpy: try Enthalpy.jPerKg(h),
            entropy: try Entropy.jPerKgK(s),
            density: try Density.kgPerM3(rho),
            dynamicViscosity: try mu.map { try DynamicViscosity(value: $0, unit: .pascalSecond) },
            thermalConductivity: try k.map { try ThermalConductivity.wPerMK($0) },
            specificHeatCapacity: try SpecificHeatCapacity(value: cp, unit: .joulePerKgK),
            quality: nil,
            phase: phase,
            backendId: backendIdentifier
        )
    }

    private func upperBracketIndex(count: Int, predicate: (Int) -> Bool) -> Int {
        var lo = 1
        var hi = count - 1
        while lo < hi {
            let mid = (lo + hi) / 2
            if predicate(mid) {
                hi = mid
            } else {
                lo = mid + 1
            }
        }
        return lo
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + t * (b - a)
    }

    private func lerpOptional(_ a: Double?, _ b: Double?, _ t: Double) -> Double? {
        guard let a, let b else { return nil }
        return a + t * (b - a)
    }
}
