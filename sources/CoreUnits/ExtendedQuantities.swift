import Foundation

/// Plane angle (`°`, `rad`), non-negative (`>= 0`) for inclination/list/trim bounds.
public struct Angle: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case degree = "°"
        case radian = "rad"

        public var symbol: String { rawValue }

        fileprivate var radiansPerUnit: Double {
            switch self {
            case .degree: return .pi / 180.0
            case .radian: return 1.0
            }
        }
    }

    internal let siValue: Double // rad

    internal init(uncheckedRadians: Double) {
        self.siValue = uncheckedRadians
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.radiansPerUnit, quantity: "Angle")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.radiansPerUnit
    }

    public static let zero = Angle(uncheckedRadians: 0.0)

    public static func degrees(_ value: Double) throws -> Angle {
        try Angle(value: value, unit: .degree)
    }

    public static func radians(_ value: Double) throws -> Angle {
        try Angle(value: value, unit: .radian)
    }

    public static func + (lhs: Angle, rhs: Angle) -> Angle {
        Angle(uncheckedRadians: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: Angle, rhs: Angle) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .degree, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Angle.self, from: decoder)
    }
}

/// Kinematic viscosity (`m²/s`, `mm²/s`, `cSt`), strictly positive (`> 0`).
public struct KinematicViscosity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case squareMeterPerSecond = "m²/s"
        case squareMillimeterPerSecond = "mm²/s"
        case centistokes = "cSt"

        public var symbol: String { rawValue }

        fileprivate var squareMetersPerSecondPerUnit: Double {
            switch self {
            case .squareMeterPerSecond: return 1.0
            case .squareMillimeterPerSecond, .centistokes: return 1e-6
            }
        }
    }

    internal let siValue: Double // m²/s

    internal init(uncheckedSquareMetersPerSecond: Double) {
        self.siValue = uncheckedSquareMetersPerSecond
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(
            value,
            factor: unit.squareMetersPerSecondPerUnit,
            quantity: "KinematicViscosity"
        )
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.squareMetersPerSecondPerUnit
    }

    public static func cSt(_ value: Double) throws -> KinematicViscosity {
        try KinematicViscosity(value: value, unit: .centistokes)
    }

    public static func squareMeterPerSecond(_ value: Double) throws -> KinematicViscosity {
        try KinematicViscosity(value: value, unit: .squareMeterPerSecond)
    }

    public static func < (lhs: KinematicViscosity, rhs: KinematicViscosity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .squareMeterPerSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(KinematicViscosity.self, from: decoder)
    }
}

/// Electrical power factor (`cos φ`), strictly bounded in `(0, 1]`.
public struct PowerFactor: Sendable, Hashable, Codable, Comparable {
    public let rawValue: Double

    public init(rawValue: Double) throws {
        let finite = try UnitValidation.requireFinite(rawValue, quantity: "PowerFactor")
        guard finite > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "PowerFactor", value: finite)
        }
        guard finite <= 1.0 else {
            throw UnitError.outOfRange(quantity: "PowerFactor", value: finite, min: 0.0, max: 1.0)
        }
        self.rawValue = finite
    }

    public static func < (lhs: PowerFactor, rhs: PowerFactor) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Double.self)
        do {
            self = try PowerFactor(rawValue: raw)
        } catch {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: error.localizedDescription)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// Electrical resistivity (`Ω·m`, `Ω·mm²/m`), strictly positive (`> 0`).
public struct ElectricalResistivity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case ohmMeter = "Ω·m"
        case ohmSquareMillimeterPerMeter = "Ω·mm²/m"

        public var symbol: String { rawValue }

        fileprivate var ohmMetersPerUnit: Double {
            switch self {
            case .ohmMeter: return 1.0
            case .ohmSquareMillimeterPerMeter: return 1e-6
            }
        }
    }

    internal let siValue: Double // Ω·m

    internal init(uncheckedOhmMeters: Double) {
        self.siValue = uncheckedOhmMeters
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(
            value,
            factor: unit.ohmMetersPerUnit,
            quantity: "ElectricalResistivity"
        )
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.ohmMetersPerUnit
    }

    public static func ohmMeter(_ value: Double) throws -> ElectricalResistivity {
        try ElectricalResistivity(value: value, unit: .ohmMeter)
    }

    public static func ohmSquareMillimeterPerMeter(_ value: Double) throws -> ElectricalResistivity {
        try ElectricalResistivity(value: value, unit: .ohmSquareMillimeterPerMeter)
    }

    public static func < (lhs: ElectricalResistivity, rhs: ElectricalResistivity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .ohmMeter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ElectricalResistivity.self, from: decoder)
    }
}

/// Thermal diffusivity (`m²/s`, `mm²/s`), strictly positive (`> 0`).
public struct ThermalDiffusivity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case squareMeterPerSecond = "m²/s"
        case squareMillimeterPerSecond = "mm²/s"

        public var symbol: String { rawValue }

        fileprivate var squareMetersPerSecondPerUnit: Double {
            switch self {
            case .squareMeterPerSecond: return 1.0
            case .squareMillimeterPerSecond: return 1e-6
            }
        }
    }

    internal let siValue: Double // m²/s

    internal init(uncheckedSquareMetersPerSecond: Double) {
        self.siValue = uncheckedSquareMetersPerSecond
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(
            value,
            factor: unit.squareMetersPerSecondPerUnit,
            quantity: "ThermalDiffusivity"
        )
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.squareMetersPerSecondPerUnit
    }

    public static func squareMeterPerSecond(_ value: Double) throws -> ThermalDiffusivity {
        try ThermalDiffusivity(value: value, unit: .squareMeterPerSecond)
    }

    /// Computes `α = k / (ρ · cp)` using strictly typed `CoreUnits` quantities.
    public static func from(
        thermalConductivity: ThermalConductivity,
        density: Density,
        specificHeatCapacity: SpecificHeatCapacity
    ) throws -> ThermalDiffusivity {
        let k = thermalConductivity.value(in: .wPerMK)
        let rho = density.value(in: .kgPerCubicMeter)
        let cp = specificHeatCapacity.value(in: .joulePerKgK)
        return try ThermalDiffusivity(value: k / (rho * cp), unit: .squareMeterPerSecond)
    }

    public static func < (lhs: ThermalDiffusivity, rhs: ThermalDiffusivity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .squareMeterPerSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ThermalDiffusivity.self, from: decoder)
    }
}
