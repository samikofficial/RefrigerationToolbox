import Foundation
import CoreUnits

/// Default placeholder bridge used when the native `CoolProp.xcframework` is not yet linked.
/// Never invents refrigerant data; always throws `ThermoError.unavailableBackend`.
public struct UnavailableCoolPropBridge: CoolPropBridgeProtocol {
    public let backendIdentifier: String = "unavailable"
    private let reason: String

    public init(reason: String = "CoolProp.xcframework is not linked in this build environment.") {
        self.reason = reason
    }

    public func limits(for coolPropFluidName: String) throws -> RefrigerantLimits {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature) {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func stateFromPT(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> BridgeStatePayload {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func stateFromPH(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> BridgeStatePayload {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func stateFromPS(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> BridgeStatePayload {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func stateFromTQ(
        coolPropFluidName: String,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        throw ThermoError.unavailableBackend(detail: reason)
    }

    public func stateFromPQ(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> BridgeStatePayload {
        throw ThermoError.unavailableBackend(detail: reason)
    }
}

/// Primary `ThermoProvider` implementation enforcing EOS limits, `bubble`/`dew`/`glide` semantics,
/// and strict `Refrigerant` identity without hidden substitutions.
public final class CoolPropThermoEngine: ThermoProvider {
    private let bridge: any CoolPropBridgeProtocol
    private let midpointSolver: IterativeMidpointSolver

    public var backendIdentifier: String { bridge.backendIdentifier }

    public init(
        bridge: any CoolPropBridgeProtocol = UnavailableCoolPropBridge(),
        midpointSolver: IterativeMidpointSolver = .standard
    ) {
        self.bridge = bridge
        self.midpointSolver = midpointSolver
    }

    public func limits(for refrigerant: Refrigerant) throws -> RefrigerantLimits {
        try bridge.limits(for: refrigerant.coolPropName)
    }

    public func saturationTemperatures(
        refrigerant: Refrigerant,
        at pressure: AbsolutePressure
    ) throws -> SaturationPair {
        let lim = try limits(for: refrigerant)
        try validateSubcriticalSaturationPressure(pressure, refrigerant: refrigerant, limits: lim)
        let pair = try bridge.saturationTemperatures(coolPropFluidName: refrigerant.coolPropName, at: pressure)
        return try SaturationPair(pressure: pressure, bubbleTemp: pair.bubble, dewTemp: pair.dew)
    }

    public func saturationPressures(
        refrigerant: Refrigerant,
        at temperature: Temperature,
        reference: TemperatureReference
    ) throws -> SaturationPair {
        let lim = try limits(for: refrigerant)
        try validateSubcriticalSaturationTemperature(temperature, refrigerant: refrigerant, limits: lim)

        switch reference {
        case .bubblePoint:
            let p = try bridge.saturationPressure(
                coolPropFluidName: refrigerant.coolPropName,
                at: temperature,
                quality: .saturatedLiquid
            )
            return try saturationTemperatures(refrigerant: refrigerant, at: p)

        case .dewPoint:
            let p = try bridge.saturationPressure(
                coolPropFluidName: refrigerant.coolPropName,
                at: temperature,
                quality: .saturatedVapor
            )
            return try saturationTemperatures(refrigerant: refrigerant, at: p)

        case .midpoint:
            return try midpointSolver.solve(
                refrigerant: refrigerant,
                targetMidpointTemp: temperature,
                limits: lim
            ) { candidatePressure in
                try self.saturationTemperatures(refrigerant: refrigerant, at: candidatePressure)
            }
        }
    }

    public func stateFromPT(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> ThermodynamicState {
        let lim = try limits(for: refrigerant)
        try validateGeneralBounds(refrigerant: refrigerant, pressure: pressure, temperature: temperature, limits: lim)
        let payload = try bridge.stateFromPT(
            coolPropFluidName: refrigerant.coolPropName,
            pressure: pressure,
            temperature: temperature
        )
        return makeState(refrigerant: refrigerant, payload: payload)
    }

    public func stateFromPH(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> ThermodynamicState {
        let lim = try limits(for: refrigerant)
        try validateGeneralPressure(refrigerant: refrigerant, pressure: pressure, limits: lim)
        let payload = try bridge.stateFromPH(
            coolPropFluidName: refrigerant.coolPropName,
            pressure: pressure,
            enthalpy: enthalpy
        )
        try validateGeneralTemperature(refrigerant: refrigerant, temperature: payload.temperature, limits: lim)
        return makeState(refrigerant: refrigerant, payload: payload)
    }

    public func stateFromPS(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> ThermodynamicState {
        let lim = try limits(for: refrigerant)
        try validateGeneralPressure(refrigerant: refrigerant, pressure: pressure, limits: lim)
        let payload = try bridge.stateFromPS(
            coolPropFluidName: refrigerant.coolPropName,
            pressure: pressure,
            entropy: entropy
        )
        try validateGeneralTemperature(refrigerant: refrigerant, temperature: payload.temperature, limits: lim)
        return makeState(refrigerant: refrigerant, payload: payload)
    }

    public func stateFromTQ(
        refrigerant: Refrigerant,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> ThermodynamicState {
        let lim = try limits(for: refrigerant)
        try validateSubcriticalSaturationTemperature(temperature, refrigerant: refrigerant, limits: lim)
        let payload = try bridge.stateFromTQ(
            coolPropFluidName: refrigerant.coolPropName,
            temperature: temperature,
            quality: quality
        )
        return makeState(refrigerant: refrigerant, payload: payload)
    }

    public func stateFromPQ(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> ThermodynamicState {
        let lim = try limits(for: refrigerant)
        try validateSubcriticalSaturationPressure(pressure, refrigerant: refrigerant, limits: lim)
        let payload = try bridge.stateFromPQ(
            coolPropFluidName: refrigerant.coolPropName,
            pressure: pressure,
            quality: quality
        )
        return makeState(refrigerant: refrigerant, payload: payload)
    }

    // MARK: - Private Validation & Mapping

    private func makeState(refrigerant: Refrigerant, payload: BridgeStatePayload) -> ThermodynamicState {
        ThermodynamicState(
            refrigerant: refrigerant,
            pressure: payload.pressure,
            temperature: payload.temperature,
            enthalpy: payload.enthalpy,
            entropy: payload.entropy,
            density: payload.density,
            dynamicViscosity: payload.dynamicViscosity,
            thermalConductivity: payload.thermalConductivity,
            specificHeatCapacity: payload.specificHeatCapacity,
            quality: payload.quality,
            phase: payload.phase,
            backendId: backendIdentifier
        )
    }

    private func validateSubcriticalSaturationPressure(
        _ pressure: AbsolutePressure,
        refrigerant: Refrigerant,
        limits: RefrigerantLimits
    ) throws {
        if pressure <= limits.triplePressure {
            throw ThermoError.belowTriplePoint(refrigerant: refrigerant, temperature: nil, pressure: pressure)
        }
        if pressure >= limits.criticalPressure {
            throw ThermoError.criticalPointExceeded(refrigerant: refrigerant, temperature: nil, pressure: pressure)
        }
    }

    private func validateSubcriticalSaturationTemperature(
        _ temperature: Temperature,
        refrigerant: Refrigerant,
        limits: RefrigerantLimits
    ) throws {
        if temperature <= limits.tripleTemp {
            throw ThermoError.belowTriplePoint(refrigerant: refrigerant, temperature: temperature, pressure: nil)
        }
        if temperature >= limits.criticalTemp {
            throw ThermoError.criticalPointExceeded(refrigerant: refrigerant, temperature: temperature, pressure: nil)
        }
    }

    private func validateGeneralPressure(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        limits: RefrigerantLimits
    ) throws {
        if pressure <= limits.triplePressure {
            throw ThermoError.belowTriplePoint(refrigerant: refrigerant, temperature: nil, pressure: pressure)
        }
        if pressure > limits.maxPressure {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Pressure \(pressure.value(in: .bar)) bar(a) exceeds EOS max \(limits.maxPressure.value(in: .bar)) bar(a)."
            )
        }
    }

    private func validateGeneralTemperature(
        refrigerant: Refrigerant,
        temperature: Temperature,
        limits: RefrigerantLimits
    ) throws {
        if temperature <= limits.tripleTemp {
            throw ThermoError.belowTriplePoint(refrigerant: refrigerant, temperature: temperature, pressure: nil)
        }
        if temperature > limits.maxTemp {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Temperature \(temperature.value(in: .celsius)) °C exceeds EOS max \(limits.maxTemp.value(in: .celsius)) °C."
            )
        }
    }

    private func validateGeneralBounds(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        temperature: Temperature,
        limits: RefrigerantLimits
    ) throws {
        try validateGeneralPressure(refrigerant: refrigerant, pressure: pressure, limits: limits)
        try validateGeneralTemperature(refrigerant: refrigerant, temperature: temperature, limits: limits)
    }
}
