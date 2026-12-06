import Foundation
import CoreUnits

/// Raw typed state returned by a `CoolPropBridgeProtocol` implementation.
public struct BridgeStatePayload: Sendable, Hashable {
    public let pressure: AbsolutePressure
    public let temperature: Temperature
    public let enthalpy: Enthalpy
    public let entropy: Entropy
    public let density: Density
    public let dynamicViscosity: DynamicViscosity?
    public let thermalConductivity: ThermalConductivity?
    public let specificHeatCapacity: SpecificHeatCapacity?
    public let quality: VaporQuality?
    public let phase: PhaseRegime

    public init(
        pressure: AbsolutePressure,
        temperature: Temperature,
        enthalpy: Enthalpy,
        entropy: Entropy,
        density: Density,
        dynamicViscosity: DynamicViscosity? = nil,
        thermalConductivity: ThermalConductivity? = nil,
        specificHeatCapacity: SpecificHeatCapacity? = nil,
        quality: VaporQuality? = nil,
        phase: PhaseRegime
    ) {
        self.pressure = pressure
        self.temperature = temperature
        self.enthalpy = enthalpy
        self.entropy = entropy
        self.density = density
        self.dynamicViscosity = dynamicViscosity
        self.thermalConductivity = thermalConductivity
        self.specificHeatCapacity = specificHeatCapacity
        self.quality = quality
        self.phase = phase
    }
}

/// Boundary contract between Swift `ThermoEngine` and the native C/ObjC++ `CoolProp.xcframework` wrapper
/// (or a verified Plan B tabular-spline provider). All parameters and outputs use `CoreUnits`.
public protocol CoolPropBridgeProtocol: Sendable {
    var backendIdentifier: String { get }

    func limits(for coolPropFluidName: String) throws -> RefrigerantLimits

    func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature)

    func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure

    func stateFromPT(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> BridgeStatePayload

    func stateFromPH(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> BridgeStatePayload

    func stateFromPS(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> BridgeStatePayload

    func stateFromTQ(
        coolPropFluidName: String,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> BridgeStatePayload

    func stateFromPQ(
        coolPropFluidName: String,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> BridgeStatePayload
}

/// Public thermodynamic engine contract used by `CalculationCore` (`M01`–`M10`).
public protocol ThermoProvider: Sendable {
    var backendIdentifier: String { get }

    func limits(for refrigerant: Refrigerant) throws -> RefrigerantLimits

    func saturationTemperatures(
        refrigerant: Refrigerant,
        at pressure: AbsolutePressure
    ) throws -> SaturationPair

    func saturationPressures(
        refrigerant: Refrigerant,
        at temperature: Temperature,
        reference: TemperatureReference
    ) throws -> SaturationPair

    func stateFromPT(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        temperature: Temperature
    ) throws -> ThermodynamicState

    func stateFromPH(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        enthalpy: Enthalpy
    ) throws -> ThermodynamicState

    func stateFromPS(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        entropy: Entropy
    ) throws -> ThermodynamicState

    func stateFromTQ(
        refrigerant: Refrigerant,
        temperature: Temperature,
        quality: VaporQuality
    ) throws -> ThermodynamicState

    func stateFromPQ(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        quality: VaporQuality
    ) throws -> ThermodynamicState
}

public extension ThermoProvider {
    /// Computes isentropic compression endpoint (`s2s = s1`) at `dischargePressure > suctionState.pressure`.
    func isentropicCompression(
        refrigerant: Refrigerant,
        suctionState: ThermodynamicState,
        dischargePressure: AbsolutePressure
    ) throws -> ThermodynamicState {
        guard suctionState.refrigerant == refrigerant else {
            throw ThermoError.refrigerantMismatch(expected: refrigerant, actual: suctionState.refrigerant)
        }
        guard dischargePressure > suctionState.pressure else {
            throw ThermoError.invalidCompressionPressureRatio(
                suction: suctionState.pressure,
                discharge: dischargePressure
            )
        }
        return try stateFromPS(
            refrigerant: refrigerant,
            pressure: dischargePressure,
            entropy: suctionState.entropy
        )
    }

    /// Resolves compressor/evaporator suction vapor state with superheat referenced strictly to `dewPoint` (`Q=1`).
    func suctionVaporState(
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        reference: TemperatureReference,
        superheat: TemperatureDelta
    ) throws -> ThermodynamicState {
        guard superheat >= .zero else {
            throw ThermoError.negativeSuperheatOrSubcooling(
                detail: "Superheat \(superheat.value(in: .kelvinDelta)) ΔK < 0"
            )
        }
        let sat = try saturationPressures(refrigerant: refrigerant, at: evaporatingTemp, reference: reference)
        if superheat == .zero {
            return try stateFromPQ(refrigerant: refrigerant, pressure: sat.pressure, quality: .saturatedVapor)
        }
        let suctionTemp: Temperature
        do {
            suctionTemp = try sat.dewTemp + superheat
        } catch let err as UnitError {
            throw ThermoError.unitError(err)
        }
        return try stateFromPT(refrigerant: refrigerant, pressure: sat.pressure, temperature: suctionTemp)
    }

    /// Resolves condenser outlet liquid state with subcooling referenced strictly to `bubblePoint` (`Q=0`).
    func subcooledLiquidState(
        refrigerant: Refrigerant,
        condensingTemp: Temperature,
        reference: TemperatureReference,
        subcooling: TemperatureDelta
    ) throws -> ThermodynamicState {
        guard subcooling >= .zero else {
            throw ThermoError.negativeSuperheatOrSubcooling(
                detail: "Subcooling \(subcooling.value(in: .kelvinDelta)) ΔK < 0"
            )
        }
        let sat = try saturationPressures(refrigerant: refrigerant, at: condensingTemp, reference: reference)
        if subcooling == .zero {
            return try stateFromPQ(refrigerant: refrigerant, pressure: sat.pressure, quality: .saturatedLiquid)
        }
        let liquidTemp: Temperature
        do {
            liquidTemp = try sat.bubbleTemp - subcooling
        } catch let err as UnitError {
            throw ThermoError.unitError(err)
        }
        return try stateFromPT(refrigerant: refrigerant, pressure: sat.pressure, temperature: liquidTemp)
    }
}
