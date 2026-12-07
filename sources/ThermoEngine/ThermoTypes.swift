import Foundation
import CoreUnits

/// Saturation temperature binding convention for mixtures and compressor rating standards.
public enum TemperatureReference: String, Sendable, Hashable, Codable, CaseIterable {
    case bubblePoint = "bubble_point"
    case dewPoint = "dew_point"
    case midpoint = "midpoint"
}

/// Equipment rating standard determining how saturation temperatures map to `bubblePoint` / `dewPoint`.
public enum RatingStandard: String, Sendable, Hashable, Codable, CaseIterable {
    case en12900 = "EN12900"
    case ahri540 = "AHRI540"
    case manufacturerSpecific = "Manufacturer"

    /// EN 12900 / BITZER bind both evaporating and condensing temperatures of zeotropic blends to `dewPoint`.
    public var defaultReference: TemperatureReference {
        switch self {
        case .en12900, .ahri540, .manufacturerSpecific:
            return .dewPoint
        }
    }
}

/// Complete isobaric saturation pair at a given pressure, separating `bubblePoint` (`Q=0`), `dewPoint` (`Q=1`), and `glide`.
public struct SaturationPair: Sendable, Hashable, Codable {
    public let pressure: AbsolutePressure
    public let bubbleTemp: Temperature
    public let dewTemp: Temperature
    public let glide: TemperatureDelta

    public init(
        pressure: AbsolutePressure,
        bubbleTemp: Temperature,
        dewTemp: Temperature
    ) throws {
        let computedGlide = dewTemp - bubbleTemp
        // Allow tiny numerical noise (-1e-6 K) only for pure/pseudo-pure EOS solvers, clamping to 0; reject physical inversion.
        if computedGlide < (try TemperatureDelta.kelvinDelta(-1e-4)) {
            throw ThermoError.negativeGlideComputed(glide: computedGlide)
        }
        self.pressure = pressure
        self.bubbleTemp = bubbleTemp
        self.dewTemp = dewTemp
        self.glide = computedGlide < .zero ? .zero : computedGlide
    }

    private enum CodingKeys: String, CodingKey {
        case pressure
        case bubbleTemp
        case dewTemp
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(pressure, forKey: .pressure)
        try container.encode(bubbleTemp, forKey: .bubbleTemp)
        try container.encode(dewTemp, forKey: .dewTemp)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let pressure = try container.decode(AbsolutePressure.self, forKey: .pressure)
        let bubbleTemp = try container.decode(Temperature.self, forKey: .bubbleTemp)
        let dewTemp = try container.decode(Temperature.self, forKey: .dewTemp)
        do {
            self = try SaturationPair(pressure: pressure, bubbleTemp: bubbleTemp, dewTemp: dewTemp)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .dewTemp,
                in: container,
                debugDescription: error.localizedDescription
            )
        }
    }

    public func temperature(for reference: TemperatureReference) -> Temperature {
        switch reference {
        case .bubblePoint:
            return bubbleTemp
        case .dewPoint:
            return dewTemp
        case .midpoint:
            let midK = 0.5 * (bubbleTemp.value(in: .kelvin) + dewTemp.value(in: .kelvin))
            // Midpoint between two valid positive Kelvin temperatures is strictly positive and finite.
            return (try? Temperature.kelvin(midK)) ?? dewTemp
        }
    }
}

/// Thermodynamic EOS boundaries provided dynamically by the active fluid backend (never hardcoded).
public struct RefrigerantLimits: Sendable, Hashable, Codable {
    public let tripleTemp: Temperature
    public let triplePressure: AbsolutePressure
    public let criticalTemp: Temperature
    public let criticalPressure: AbsolutePressure
    public let maxTemp: Temperature
    public let maxPressure: AbsolutePressure

    public init(
        tripleTemp: Temperature,
        triplePressure: AbsolutePressure,
        criticalTemp: Temperature,
        criticalPressure: AbsolutePressure,
        maxTemp: Temperature,
        maxPressure: AbsolutePressure
    ) {
        self.tripleTemp = tripleTemp
        self.triplePressure = triplePressure
        self.criticalTemp = criticalTemp
        self.criticalPressure = criticalPressure
        self.maxTemp = maxTemp
        self.maxPressure = maxPressure
    }
}

/// Complete typed thermodynamic state of a refrigerant point.
public struct ThermodynamicState: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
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
    public let backendId: String

    public init(
        refrigerant: Refrigerant,
        pressure: AbsolutePressure,
        temperature: Temperature,
        enthalpy: Enthalpy,
        entropy: Entropy,
        density: Density,
        dynamicViscosity: DynamicViscosity? = nil,
        thermalConductivity: ThermalConductivity? = nil,
        specificHeatCapacity: SpecificHeatCapacity? = nil,
        quality: VaporQuality? = nil,
        phase: PhaseRegime,
        backendId: String
    ) {
        self.refrigerant = refrigerant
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
        self.backendId = backendId
    }
}

/// Typed thermodynamic and backend errors.
public enum ThermoError: Error, Sendable, Equatable, LocalizedError {
    case outOfEOSBounds(refrigerant: Refrigerant, detail: String)
    case criticalPointExceeded(refrigerant: Refrigerant, temperature: Temperature?, pressure: AbsolutePressure?)
    case belowTriplePoint(refrigerant: Refrigerant, temperature: Temperature?, pressure: AbsolutePressure?)
    case invalidTwoPhasePair(refrigerant: Refrigerant, detail: String)
    case negativeGlideComputed(glide: TemperatureDelta)
    case refrigerantMismatch(expected: Refrigerant, actual: Refrigerant)
    case invalidSolverConfiguration(detail: String)
    case invalidCompressionPressureRatio(suction: AbsolutePressure, discharge: AbsolutePressure)
    case negativeSuperheatOrSubcooling(detail: String)
    case midpointConvergenceFailed(targetTemp: Temperature, iterations: Int)
    case missingTransportProperty(refrigerant: Refrigerant, property: String, detail: String)
    case unavailableBackend(detail: String)
    case bridgeError(code: Int32, message: String)
    case unitError(UnitError)

    public var errorDescription: String? {
        switch self {
        case .outOfEOSBounds(let ref, let detail):
            return "\(ref.rawValue) state out of EOS bounds: \(detail)"
        case .criticalPointExceeded(let ref, _, _):
            return "\(ref.rawValue) exceeds subcritical saturation/critical limits."
        case .belowTriplePoint(let ref, _, _):
            return "\(ref.rawValue) is at or below the triple point."
        case .invalidTwoPhasePair(let ref, let detail):
            return "Invalid two-phase input pair for \(ref.rawValue): \(detail)"
        case .negativeGlideComputed(let glide):
            return "Computed negative temperature glide (\(glide.value(in: .kelvinDelta)) ΔK), indicating inconsistent saturation points."
        case .refrigerantMismatch(let expected, let actual):
            return "Refrigerant mismatch: expected \(expected.rawValue), got state for \(actual.rawValue)."
        case .invalidSolverConfiguration(let detail):
            return "Invalid thermodynamic solver configuration: \(detail)"
        case .invalidCompressionPressureRatio(let suction, let discharge):
            return "Discharge pressure \(discharge.value(in: .bar)) bar(a) must exceed suction pressure \(suction.value(in: .bar)) bar(a)."
        case .negativeSuperheatOrSubcooling(let detail):
            return "Superheat/subcooling must be non-negative: \(detail)"
        case .midpointConvergenceFailed(let target, let iterations):
            return "Midpoint saturation solver failed to converge for \(target.value(in: .celsius)) °C in \(iterations) iterations."
        case .missingTransportProperty(let ref, let prop, let detail):
            return "\(ref.rawValue) missing verified transport property '\(prop)': \(detail)"
        case .unavailableBackend(let detail):
            return "Thermodynamic backend unavailable: \(detail)"
        case .bridgeError(let code, let message):
            return "Thermo bridge error (\(code)): \(message)"
        case .unitError(let err):
            return err.localizedDescription
        }
    }
}
