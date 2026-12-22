import CoreUnits
import Foundation
#if canImport(CoolPropC)
import CoolPropC
#endif

// MARK: - Backend Selection Descriptor

/// Describes which thermodynamic backend was selected by `CoolPropBridgeFactory`.
public enum CoolPropBackendKind: Sendable, Hashable, Codable {
    case nativeCoolPropHEOS
    case tabulatedPlanB(version: String)
    case unavailable(reason: String)
}

/// Bundled factory output pairing the active `ThermoProvider` with its explicit provenance kind.
public struct CoolPropBridgeSelection: Sendable {
    public let provider: any ThermoProvider
    public let kind: CoolPropBackendKind

    public var backendIdentifier: String { provider.backendIdentifier }

    public init(provider: any ThermoProvider, kind: CoolPropBackendKind) {
        self.provider = provider
        self.kind = kind
    }
}

// MARK: - Closed 9-Refrigerant CoolProp 8.1.0 Fluid Name Mapping

public extension Refrigerant {
    /// Exact CoolProp 8.1.0 fluid identifier including `.mix` suffix for predefined mixtures.
    /// Zero hidden substitutions (`R404A != R507A`, `R448A != R449A`).
    var coolPropHEOSFluidName: String {
        switch self {
        case .R404A: return "R404A.mix"
        case .R134a: return "R134a"
        case .R507:  return "R507A.mix"
        case .R448A: return "R448A.mix"
        case .R449A: return "R449A.mix"
        case .R32:   return "R32"
        case .R410A: return "R410A.mix"
        case .R290:  return "R290"
        case .R717:  return "R717"
        }
    }

    var isCoolPropMixture: Bool {
        coolPropHEOSFluidName.hasSuffix(".mix")
    }

    /// Strict reverse mapping from CoolProp fluid strings to the closed v1 `Refrigerant` enum.
    static func fromCoolPropFluidName(_ name: String) -> Refrigerant? {
        switch name {
        case "R404A", "R404A.mix": return .R404A
        case "R134a": return .R134a
        case "R507", "R507A", "R507A.mix": return .R507
        case "R448A", "R448A.mix": return .R448A
        case "R449A", "R449A.mix": return .R449A
        case "R32": return .R32
        case "R410A", "R410A.mix": return .R410A
        case "R290": return .R290
        case "R717": return .R717
        default: return nil
        }
    }
}

// MARK: - Native CoolProp C-ABI Bridge (Linked on iOS/macOS when CoolProp.xcframework is present)

#if canImport(CoolPropC)
public struct NativeCoolPropCBridge: CoolPropBridgeProtocol {
    public let backendIdentifier: String = "CoolPropNativeHEOS(8.1.0)"

    public init() {}

    private func propsSI(_ output: String, _ name1: String, _ val1: Double, _ name2: String, _ val2: Double, _ fluid: String) throws -> Double {
        let heosFluid = fluid.hasPrefix("HEOS::") ? fluid : "HEOS::\(fluid)"
        let value = PropsSI(output, name1, val1, name2, val2, heosFluid)
        guard value.isFinite, abs(value) < 1e30 else {
            throw ThermoError.unavailableBackend(
                detail: "CoolProp PropsSI(\(output), \(name1)=\(val1), \(name2)=\(val2), \(heosFluid)) returned non-finite/error value: \(value)"
            )
        }
        return value
    }

    private func resolveFluidName(_ raw: String) -> String {
        Refrigerant.fromCoolPropFluidName(raw)?.coolPropHEOSFluidName ?? raw
    }

    public func limits(for coolPropFluidName: String) throws -> RefrigerantLimits {
        let fluid = resolveFluidName(coolPropFluidName)
        let tTripleK = try propsSI("Ttriple", "", 0, "", 0, fluid)
        let pTriplePa = try propsSI("ptriple", "", 0, "", 0, fluid)
        let tCritK = try propsSI("Tcrit", "", 0, "", 0, fluid)
        let pCritPa = try propsSI("pcrit", "", 0, "", 0, fluid)
        let tMaxK = try propsSI("Tmax", "", 0, "", 0, fluid)
        let pMaxPa = try propsSI("pmax", "", 0, "", 0, fluid)
        return RefrigerantLimits(
            tripleTemp: try Temperature.kelvin(tTripleK),
            triplePressure: try AbsolutePressure.pascal(pTriplePa),
            criticalTemp: try Temperature.kelvin(tCritK),
            criticalPressure: try AbsolutePressure.pascal(pCritPa),
            maxTemp: try Temperature.kelvin(tMaxK),
            maxPressure: try AbsolutePressure.pascal(pMaxPa)
        )
    }

    public func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature) {
        let fluid = resolveFluidName(coolPropFluidName)
        let pPa = pressure.value(in: .pascal)
        let tBubbleK = try propsSI("T", "P", pPa, "Q", 0.0, fluid)
        let tDewK = try propsSI("T", "P", pPa, "Q", 1.0, fluid)
        return (try Temperature.kelvin(tBubbleK), try Temperature.kelvin(tDewK))
    }

    public func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure {
        let fluid = resolveFluidName(coolPropFluidName)
        let tK = temperature.value(in: .kelvin)
        let pPa = try propsSI("P", "T", tK, "Q", quality.fraction, fluid)
        return try AbsolutePressure.pascal(pPa)
    }

    public func stateFromPT(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> BridgeStatePayload {
        let fluid = resolveFluidName(coolPropFluidName)
        let pPa = pressure.value(in: .pascal)
        let tK = temperature.value(in: .kelvin)
        return try buildPayload(fluid: fluid, name1: "P", val1: pPa, name2: "T", val2: tK, knownP: pressure, knownT: temperature, knownQ: nil)
    }

    public func stateFromPH(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> BridgeStatePayload {
        let fluid = resolveFluidName(coolPropFluidName)
        let pPa = pressure.value(in: .pascal)
        let hJkg = enthalpy.value(in: .joulePerKg)
        return try buildPayload(fluid: fluid, name1: "P", val1: pPa, name2: "H", val2: hJkg, knownP: pressure, knownT: nil, knownQ: nil)
    }

    public func stateFromPS(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> BridgeStatePayload {
        let fluid = resolveFluidName(coolPropFluidName)
        let pPa = pressure.value(in: .pascal)
        let sJkgK = entropy.value(in: .joulePerKgK)
        return try buildPayload(fluid: fluid, name1: "P", val1: pPa, name2: "S", val2: sJkgK, knownP: pressure, knownT: nil, knownQ: nil)
    }

    public func stateFromTQ(
        coolPropFluidName: String,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let fluid = resolveFluidName(coolPropFluidName)
        let tK = temperature.value(in: .kelvin)
        return try buildPayload(fluid: fluid, name1: "T", val1: tK, name2: "Q", val2: quality.fraction, knownP: nil, knownT: temperature, knownQ: quality)
    }

    public func stateFromPQ(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        let fluid = resolveFluidName(coolPropFluidName)
        let pPa = pressure.value(in: .pascal)
        return try buildPayload(fluid: fluid, name1: "P", val1: pPa, name2: "Q", val2: quality.fraction, knownP: pressure, knownT: nil, knownQ: quality)
    }

    private func buildPayload(
        fluid: String,
        name1: String,
        val1: Double,
        name2: String,
        val2: Double,
        knownP: AbsolutePressure?,
        knownT: Temperature?,
        knownQ: VaporQuality?
    ) throws -> BridgeStatePayload {
        let p = try knownP ?? AbsolutePressure.pascal(try propsSI("P", name1, val1, name2, val2, fluid))
        let t = try knownT ?? Temperature.kelvin(try propsSI("T", name1, val1, name2, val2, fluid))
        let h = try Enthalpy(value: try propsSI("H", name1, val1, name2, val2, fluid), unit: .joulePerKg)
        let s = try Entropy(value: try propsSI("S", name1, val1, name2, val2, fluid), unit: .joulePerKgK)
        let rho = try Density.kgPerM3(try propsSI("D", name1, val1, name2, val2, fluid))
        let mu = try? DynamicViscosity(value: try propsSI("V", name1, val1, name2, val2, fluid), unit: .pascalSecond)
        let k = try? ThermalConductivity.wPerMK(try propsSI("L", name1, val1, name2, val2, fluid))
        let cp = try? SpecificHeatCapacity(value: try propsSI("C", name1, val1, name2, val2, fluid), unit: .joulePerKgK)

        let phaseCode = try? propsSI("Phase", name1, val1, name2, val2, fluid)
        let q: VaporQuality?
        if let knownQ {
            q = knownQ
        } else if let rawQ = try? propsSI("Q", name1, val1, name2, val2, fluid), rawQ >= 0.0, rawQ <= 1.0 {
            q = try? VaporQuality(fraction: rawQ)
        } else {
            q = nil
        }

        let phase: PhaseRegime
        if let qVal = q?.fraction {
            if abs(qVal) < 1e-6 {
                phase = .saturatedLiquid
            } else if abs(qVal - 1.0) < 1e-6 {
                phase = .saturatedVapor
            } else {
                phase = .twoPhase
            }
        } else if let code = phaseCode.map({ Int($0.rounded()) }) {
            switch code {
            case 0: phase = .subcooledLiquid
            case 1, 2, 3: phase = .supercritical
            case 5: phase = .superheatedVapor
            case 6: phase = .twoPhase
            default: phase = .superheatedVapor
            }
        } else {
            phase = .superheatedVapor
        }

        return BridgeStatePayload(
            pressure: p,
            temperature: t,
            enthalpy: h,
            entropy: s,
            density: rho,
            dynamicViscosity: mu,
            thermalConductivity: k,
            specificHeatCapacity: cp,
            quality: q,
            phase: phase
        )
    }
}
#endif

// MARK: - Factory

/// Selects the highest-fidelity verified thermodynamic backend available without inventing values.
public enum CoolPropBridgeFactory {
    public static func makeProvider(
        tabulatedJSONURL: URL? = nil,
        preferNativeIfAvailable: Bool = true,
        strictTransportProperties: Bool = false
    ) -> CoolPropBridgeSelection {
        #if canImport(CoolPropC)
        if preferNativeIfAvailable {
            let engine = CoolPropThermoEngine(bridge: NativeCoolPropCBridge())
            return CoolPropBridgeSelection(provider: engine, kind: .nativeCoolPropHEOS)
        }
        #endif

        guard let url = tabulatedJSONURL else {
            let reason = "Neither native CoolPropC XCFramework nor verified tabulated saturation JSON URL was provided."
            return CoolPropBridgeSelection(
                provider: CoolPropThermoEngine(bridge: UnavailableCoolPropBridge(reason: reason)),
                kind: .unavailable(reason: reason)
            )
        }

        do {
            let backend = try TabulatedCoolPropBackend(
                fileURL: url,
                strictTransportProperties: strictTransportProperties
            )
            return CoolPropBridgeSelection(
                provider: backend,
                kind: .tabulatedPlanB(version: backend.backendIdentifier)
            )
        } catch {
            let reason = "Failed to load tabulated CoolProp saturation tables from '\(url.lastPathComponent)': \(error.localizedDescription)"
            return CoolPropBridgeSelection(
                provider: CoolPropThermoEngine(bridge: UnavailableCoolPropBridge(reason: reason)),
                kind: .unavailable(reason: reason)
            )
        }
    }
}
