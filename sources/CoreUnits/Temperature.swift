import Foundation

/// Absolute thermodynamic state-point temperature (`> 0 K`).
/// Distinct from `TemperatureDelta` (`ΔK`): adding two state temperatures (`T1 + T2`) is disallowed at compile time.
public struct Temperature: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case kelvin = "K"
        case celsius = "°C"
        case fahrenheit = "°F"

        public var symbol: String { rawValue }
    }

    private static let kelvinOffset: Double = 273.15

    internal let siValue: Double // K

    internal init(uncheckedKelvin: Double) {
        self.siValue = uncheckedKelvin
    }

    public init(value: Double, unit: Unit) throws {
        let finite = try UnitValidation.requireFinite(value, quantity: "Temperature")
        let rawKelvin: Double
        switch unit {
        case .kelvin:
            rawKelvin = finite
        case .celsius:
            rawKelvin = finite + Self.kelvinOffset
        case .fahrenheit:
            rawKelvin = (finite - 32.0) * (5.0 / 9.0) + Self.kelvinOffset
        }
        let kelvin = try UnitValidation.requireFinite(rawKelvin, quantity: "Temperature")
        guard kelvin > 0.0 else {
            throw UnitError.belowAbsoluteZero(kelvin: kelvin)
        }
        self.siValue = kelvin
    }

    public func value(in unit: Unit) -> Double {
        switch unit {
        case .kelvin:
            return siValue
        case .celsius:
            return siValue - Self.kelvinOffset
        case .fahrenheit:
            return (siValue - Self.kelvinOffset) * (9.0 / 5.0) + 32.0
        }
    }

    public static func celsius(_ value: Double) throws -> Temperature {
        try Temperature(value: value, unit: .celsius)
    }

    public static func kelvin(_ value: Double) throws -> Temperature {
        try Temperature(value: value, unit: .kelvin)
    }

    public static func fahrenheit(_ value: Double) throws -> Temperature {
        try Temperature(value: value, unit: .fahrenheit)
    }

    public static func < (lhs: Temperature, rhs: Temperature) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kelvin, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Temperature.self, from: decoder)
    }
}

/// Temperature difference (`ΔK` / `Δ°C` / `Δ°F`), used for superheat, subcooling, glide, and LMTD.
public struct TemperatureDelta: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case kelvinDelta = "ΔK"
        case celsiusDelta = "Δ°C"
        case fahrenheitDelta = "Δ°F"

        public var symbol: String { rawValue }

        fileprivate var kelvinPerUnit: Double {
            switch self {
            case .kelvinDelta, .celsiusDelta:
                return 1.0
            case .fahrenheitDelta:
                return 5.0 / 9.0
            }
        }
    }

    internal let siValue: Double // ΔK

    internal init(uncheckedKelvinDelta: Double) {
        self.siValue = uncheckedKelvinDelta
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.kelvinPerUnit, quantity: "TemperatureDelta")
    }

    public static func nonNegative(value: Double, unit: Unit) throws -> TemperatureDelta {
        let nonNeg = try UnitValidation.convertNonNegative(
            value,
            factor: unit.kelvinPerUnit,
            quantity: "TemperatureDelta"
        )
        return TemperatureDelta(uncheckedKelvinDelta: nonNeg)
    }

    public static func kelvinDelta(_ value: Double) throws -> TemperatureDelta {
        try TemperatureDelta(value: value, unit: .kelvinDelta)
    }

    public static func celsiusDelta(_ value: Double) throws -> TemperatureDelta {
        try TemperatureDelta(value: value, unit: .celsiusDelta)
    }

    public static func fahrenheitDelta(_ value: Double) throws -> TemperatureDelta {
        try TemperatureDelta(value: value, unit: .fahrenheitDelta)
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.kelvinPerUnit
    }

    public static let zero = TemperatureDelta(uncheckedKelvinDelta: 0.0)

    public static func < (lhs: TemperatureDelta, rhs: TemperatureDelta) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kelvinDelta, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(TemperatureDelta.self, from: decoder)
    }
}

// MARK: - Dimensional Temperature Arithmetic

public extension Temperature {
    static func + (lhs: Temperature, rhs: TemperatureDelta) throws -> Temperature {
        try Temperature.kelvin(lhs.siValue + rhs.siValue)
    }

    static func - (lhs: Temperature, rhs: TemperatureDelta) throws -> Temperature {
        try Temperature.kelvin(lhs.siValue - rhs.siValue)
    }

    static func - (lhs: Temperature, rhs: Temperature) -> TemperatureDelta {
        TemperatureDelta(uncheckedKelvinDelta: lhs.siValue - rhs.siValue)
    }
}

public extension TemperatureDelta {
    static func + (lhs: TemperatureDelta, rhs: TemperatureDelta) -> TemperatureDelta {
        TemperatureDelta(uncheckedKelvinDelta: lhs.siValue + rhs.siValue)
    }

    static func - (lhs: TemperatureDelta, rhs: TemperatureDelta) -> TemperatureDelta {
        TemperatureDelta(uncheckedKelvinDelta: lhs.siValue - rhs.siValue)
    }

    static prefix func - (rhs: TemperatureDelta) -> TemperatureDelta {
        TemperatureDelta(uncheckedKelvinDelta: -rhs.siValue)
    }
}
