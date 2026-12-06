import Foundation

/// Specific enthalpy (`J/kg`, `kJ/kg`, `BTU/lb`).
public struct Enthalpy: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case joulePerKg = "J/kg"
        case kilojoulePerKg = "kJ/kg"
        case btuPerLb = "BTU/lb"

        public var symbol: String { rawValue }

        fileprivate var joulesPerKgPerUnit: Double {
            switch self {
            case .joulePerKg: return 1.0
            case .kilojoulePerKg: return 1_000.0
            case .btuPerLb: return 2_326.0
            }
        }
    }

    internal let siValue: Double // J/kg

    internal init(uncheckedSI: Double) {
        self.siValue = uncheckedSI
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.joulesPerKgPerUnit, quantity: "Enthalpy")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.joulesPerKgPerUnit
    }

    public static func kJPerKg(_ value: Double) throws -> Enthalpy {
        try Enthalpy(value: value, unit: .kilojoulePerKg)
    }

    public static func jPerKg(_ value: Double) throws -> Enthalpy {
        try Enthalpy(value: value, unit: .joulePerKg)
    }

    public static func + (lhs: Enthalpy, rhs: Enthalpy) -> Enthalpy {
        Enthalpy(uncheckedSI: lhs.siValue + rhs.siValue)
    }

    public static func - (lhs: Enthalpy, rhs: Enthalpy) -> Enthalpy {
        Enthalpy(uncheckedSI: lhs.siValue - rhs.siValue)
    }

    public static func < (lhs: Enthalpy, rhs: Enthalpy) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .joulePerKg, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Enthalpy.self, from: decoder)
    }
}

/// Specific entropy (`J/(kg·K)`, `kJ/(kg·K)`).
public struct Entropy: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case joulePerKgK = "J/(kg·K)"
        case kilojoulePerKgK = "kJ/(kg·K)"

        public var symbol: String { rawValue }

        fileprivate var joulesPerKgKPerUnit: Double {
            switch self {
            case .joulePerKgK: return 1.0
            case .kilojoulePerKgK: return 1_000.0
            }
        }
    }

    internal let siValue: Double // J/(kg·K)

    internal init(uncheckedSI: Double) {
        self.siValue = uncheckedSI
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.joulesPerKgKPerUnit, quantity: "Entropy")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.joulesPerKgKPerUnit
    }

    public static func kJPerKgK(_ value: Double) throws -> Entropy {
        try Entropy(value: value, unit: .kilojoulePerKgK)
    }

    public static func jPerKgK(_ value: Double) throws -> Entropy {
        try Entropy(value: value, unit: .joulePerKgK)
    }

    public static func - (lhs: Entropy, rhs: Entropy) -> Entropy {
        Entropy(uncheckedSI: lhs.siValue - rhs.siValue)
    }

    public static func < (lhs: Entropy, rhs: Entropy) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .joulePerKgK, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Entropy.self, from: decoder)
    }
}

/// Mass density (`kg/m³`, `g/L`, `lb/ft³`), strictly `> 0`.
public struct Density: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case kgPerCubicMeter = "kg/m³"
        case gramPerLiter = "g/L"
        case lbPerCubicFoot = "lb/ft³"

        public var symbol: String { rawValue }

        fileprivate var kgPerM3PerUnit: Double {
            switch self {
            case .kgPerCubicMeter, .gramPerLiter: return 1.0
            case .lbPerCubicFoot: return 16.01846337396014
            }
        }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(value, factor: unit.kgPerM3PerUnit, quantity: "Density")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.kgPerM3PerUnit
    }

    public static func kgPerM3(_ value: Double) throws -> Density {
        try Density(value: value, unit: .kgPerCubicMeter)
    }

    public static func < (lhs: Density, rhs: Density) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kgPerCubicMeter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Density.self, from: decoder)
    }
}

/// Dynamic viscosity (`Pa·s`, `mPa·s`, `cP`), strictly `> 0`.
public struct DynamicViscosity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case pascalSecond = "Pa·s"
        case millipascalSecond = "mPa·s"
        case centipoise = "cP"

        public var symbol: String { rawValue }

        fileprivate var paSPerUnit: Double {
            switch self {
            case .pascalSecond: return 1.0
            case .millipascalSecond, .centipoise: return 0.001
            }
        }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(value, factor: unit.paSPerUnit, quantity: "DynamicViscosity")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.paSPerUnit
    }

    public static func < (lhs: DynamicViscosity, rhs: DynamicViscosity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .pascalSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(DynamicViscosity.self, from: decoder)
    }
}

/// Thermal conductivity (`W/(m·K)`), `>= 0`.
public struct ThermalConductivity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case wPerMK = "W/(m·K)"

        public var symbol: String { rawValue }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.requireNonNegative(value, quantity: "ThermalConductivity")
    }

    public func value(in unit: Unit) -> Double {
        siValue
    }

    public static func wPerMK(_ value: Double) throws -> ThermalConductivity {
        try ThermalConductivity(value: value, unit: .wPerMK)
    }

    public static func < (lhs: ThermalConductivity, rhs: ThermalConductivity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .wPerMK, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ThermalConductivity.self, from: decoder)
    }
}

/// Specific heat capacity (`J/(kg·K)`, `kJ/(kg·K)`), `>= 0`.
public struct SpecificHeatCapacity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case joulePerKgK = "J/(kg·K)"
        case kilojoulePerKgK = "kJ/(kg·K)"

        public var symbol: String { rawValue }

        fileprivate var siPerUnit: Double {
            switch self {
            case .joulePerKgK: return 1.0
            case .kilojoulePerKgK: return 1_000.0
            }
        }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.siPerUnit, quantity: "SpecificHeatCapacity")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.siPerUnit
    }

    public static func < (lhs: SpecificHeatCapacity, rhs: SpecificHeatCapacity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .joulePerKgK, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(SpecificHeatCapacity.self, from: decoder)
    }
}

/// Area-specific thermal resistance / fouling factor (`m²·K/W`, `m²·h·°C/kcal`), `>= 0`.
public struct ThermalResistance: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case squareMeterKelvinPerWatt = "m²·K/W"
        case squareMeterHourCelsiusPerKcal = "m²·h·°C/kcal"

        public var symbol: String { rawValue }

        fileprivate var siPerUnit: Double {
            switch self {
            case .squareMeterKelvinPerWatt: return 1.0
            case .squareMeterHourCelsiusPerKcal: return 3_600.0 / 4_186.8 // International Table kcal (GOST 8.417-2002)
            }
        }
    }

    internal let siValue: Double // m²·K/W

    internal init(uncheckedSI: Double) {
        self.siValue = uncheckedSI
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.siPerUnit, quantity: "ThermalResistance")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.siPerUnit
    }

    public static func m2KPerWatt(_ value: Double) throws -> ThermalResistance {
        try ThermalResistance(value: value, unit: .squareMeterKelvinPerWatt)
    }

    public static let zero = ThermalResistance(uncheckedSI: 0.0)

    public static func < (lhs: ThermalResistance, rhs: ThermalResistance) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .squareMeterKelvinPerWatt, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ThermalResistance.self, from: decoder)
    }
}

/// Two-phase vapor mass fraction strictly bounded to `[0.0, 1.0]`.
public struct VaporQuality: Sendable, Hashable, Codable, Comparable {
    public let fraction: Double

    public static let saturatedLiquid = VaporQuality(uncheckedFraction: 0.0)
    public static let saturatedVapor = VaporQuality(uncheckedFraction: 1.0)

    private init(uncheckedFraction: Double) {
        self.fraction = uncheckedFraction
    }

    public init(fraction: Double) throws {
        self.fraction = try UnitValidation.requireRange(
            fraction,
            min: 0.0,
            max: 1.0,
            quantity: "VaporQuality"
        )
    }

    public static func < (lhs: VaporQuality, rhs: VaporQuality) -> Bool {
        lhs.fraction < rhs.fraction
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Double.self)
        do {
            self = try VaporQuality(fraction: raw)
        } catch {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: error.localizedDescription
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(fraction)
    }
}

/// Explicit thermodynamic phase regime of a refrigerant state point.
public enum PhaseRegime: String, Sendable, Hashable, Codable {
    case subcooledLiquid
    case saturatedLiquid
    case twoPhase
    case saturatedVapor
    case superheatedVapor
    case supercritical
}
