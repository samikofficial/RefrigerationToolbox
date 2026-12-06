import Foundation

/// Reference barometric pressure used to convert between `bar(a)` and `bar(g)`.
public struct AtmosphericReference: Sendable, Hashable, Codable {
    public let pressure: AbsolutePressure

    /// Standard sea-level atmospheric pressure: 101 325 Pa(a) = 1.01325 bar(a).
    public static let standardSeaLevel = AtmosphericReference(uncheckedPascal: 101_325.0)

    public init(pressure: AbsolutePressure) {
        self.pressure = pressure
    }

    private init(uncheckedPascal: Double) {
        self.pressure = AbsolutePressure(uncheckedPascal: uncheckedPascal)
    }

    public static func barAbs(_ value: Double) throws -> AtmosphericReference {
        AtmosphericReference(pressure: try .bar(value))
    }

    public static func kPaAbs(_ value: Double) throws -> AtmosphericReference {
        AtmosphericReference(pressure: try .kPa(value))
    }
}

/// Strictly positive absolute pressure (`> 0 Pa(a)`).
/// `ThermoEngine` accepts only `AbsolutePressure`, preventing `bar(a)` / `bar(g)` mixups.
public struct AbsolutePressure: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case pascal = "Pa(a)"
        case kilopascal = "kPa(a)"
        case megapascal = "MPa(a)"
        case bar = "bar(a)"
        case psi = "psi(a)"

        public var symbol: String { rawValue }

        fileprivate var pascalsPerUnit: Double {
            switch self {
            case .pascal: return 1.0
            case .kilopascal: return 1_000.0
            case .megapascal: return 1_000_000.0
            case .bar: return 100_000.0
            case .psi: return 6_894.757293168361
            }
        }
    }

    internal let siValue: Double

    internal init(uncheckedPascal: Double) {
        self.siValue = uncheckedPascal
    }

    public init(value: Double, unit: Unit) throws {
        let pa = try UnitValidation.convert(value, factor: unit.pascalsPerUnit, quantity: "AbsolutePressure")
        guard pa > 0.0 else {
            throw UnitError.nonPositiveAbsolutePressure(pascal: pa)
        }
        self.siValue = pa
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.pascalsPerUnit
    }

    public static func pascal(_ value: Double) throws -> AbsolutePressure {
        try AbsolutePressure(value: value, unit: .pascal)
    }

    public static func kPa(_ value: Double) throws -> AbsolutePressure {
        try AbsolutePressure(value: value, unit: .kilopascal)
    }

    public static func MPa(_ value: Double) throws -> AbsolutePressure {
        try AbsolutePressure(value: value, unit: .megapascal)
    }

    public static func bar(_ value: Double) throws -> AbsolutePressure {
        try AbsolutePressure(value: value, unit: .bar)
    }

    public static func psi(_ value: Double) throws -> AbsolutePressure {
        try AbsolutePressure(value: value, unit: .psi)
    }

    /// Converts absolute pressure to gauge pressure relative to an explicit atmospheric reference.
    public func gauge(relativeTo reference: AtmosphericReference = .standardSeaLevel) -> GaugePressure {
        GaugePressure(uncheckedGaugePa: siValue - reference.pressure.siValue, reference: reference)
    }

    public static func < (lhs: AbsolutePressure, rhs: AbsolutePressure) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .pascal, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(AbsolutePressure.self, from: decoder)
    }
}

/// Gauge pressure (`bar(g)`, `kPa(g)`, `psi(g)`) paired with an explicit `AtmosphericReference`.
/// Negative values (vacuum) are permitted only when `gauge + atmospheric > 0 Pa(a)`.
/// Intentionally does not conform to `Comparable` across arbitrary atmospheric references; compare `.absolute` instead.
public struct GaugePressure: Sendable, Hashable, Codable {
    public enum Unit: String, QuantityUnit {
        case pascal = "Pa(g)"
        case kilopascal = "kPa(g)"
        case bar = "bar(g)"
        case psi = "psi(g)"

        public var symbol: String { rawValue }

        fileprivate var pascalsPerUnit: Double {
            switch self {
            case .pascal: return 1.0
            case .kilopascal: return 1_000.0
            case .bar: return 100_000.0
            case .psi: return 6_894.757293168361
            }
        }
    }

    internal let gaugePa: Double
    public let reference: AtmosphericReference

    internal init(uncheckedGaugePa: Double, reference: AtmosphericReference) {
        self.gaugePa = uncheckedGaugePa
        self.reference = reference
    }

    public init(
        value: Double,
        unit: Unit,
        reference: AtmosphericReference = .standardSeaLevel
    ) throws {
        let pa = try UnitValidation.convert(value, factor: unit.pascalsPerUnit, quantity: "GaugePressure")
        let absPa = try UnitValidation.requireFinite(
            pa + reference.pressure.siValue,
            quantity: "GaugePressure.absolute"
        )
        guard absPa > 0.0 else {
            throw UnitError.vacuumBelowAbsoluteZero(gaugePa: pa, atmosphericPa: reference.pressure.siValue)
        }
        self.gaugePa = pa
        self.reference = reference
    }

    public func value(in unit: Unit) -> Double {
        gaugePa / unit.pascalsPerUnit
    }

    public var absolute: AbsolutePressure {
        AbsolutePressure(uncheckedPascal: gaugePa + reference.pressure.siValue)
    }

    public static func bar(
        _ value: Double,
        reference: AtmosphericReference = .standardSeaLevel
    ) throws -> GaugePressure {
        try GaugePressure(value: value, unit: .bar, reference: reference)
    }

    public static func kPa(
        _ value: Double,
        reference: AtmosphericReference = .standardSeaLevel
    ) throws -> GaugePressure {
        try GaugePressure(value: value, unit: .kilopascal, reference: reference)
    }

    public static func psi(
        _ value: Double,
        reference: AtmosphericReference = .standardSeaLevel
    ) throws -> GaugePressure {
        try GaugePressure(value: value, unit: .psi, reference: reference)
    }

    private enum CodingKeys: String, CodingKey {
        case value
        case unit
        case reference
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(gaugePa, forKey: .value)
        try container.encode(Unit.pascal.rawValue, forKey: .unit)
        try container.encode(reference, forKey: .reference)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawValue = try container.decode(Double.self, forKey: .value)
        let rawUnit = try container.decode(String.self, forKey: .unit)
        let ref = try container.decode(AtmosphericReference.self, forKey: .reference)
        guard let unit = Unit(rawValue: rawUnit) else {
            throw DecodingError.dataCorruptedError(
                forKey: .unit,
                in: container,
                debugDescription: "Unknown GaugePressure unit '\(rawUnit)'."
            )
        }
        do {
            self = try GaugePressure(value: rawValue, unit: unit, reference: ref)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .value,
                in: container,
                debugDescription: error.localizedDescription
            )
        }
    }
}

/// Pressure difference (`ΔP`), allowing zero and signed deltas; use `nonNegative(value:unit:)` for line/valve drops.
public struct PressureDelta: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case pascal = "ΔPa"
        case kilopascal = "ΔkPa"
        case bar = "Δbar"
        case psi = "Δpsi"

        public var symbol: String { rawValue }

        fileprivate var pascalsPerUnit: Double {
            switch self {
            case .pascal: return 1.0
            case .kilopascal: return 1_000.0
            case .bar: return 100_000.0
            case .psi: return 6_894.757293168361
            }
        }
    }

    internal let siValue: Double

    internal init(uncheckedPascal: Double) {
        self.siValue = uncheckedPascal
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.pascalsPerUnit, quantity: "PressureDelta")
    }

    public static func nonNegative(value: Double, unit: Unit) throws -> PressureDelta {
        let nonNeg = try UnitValidation.convertNonNegative(value, factor: unit.pascalsPerUnit, quantity: "PressureDelta")
        return PressureDelta(uncheckedPascal: nonNeg)
    }

    public static func bar(_ value: Double) throws -> PressureDelta {
        try PressureDelta(value: value, unit: .bar)
    }

    public static func kPa(_ value: Double) throws -> PressureDelta {
        try PressureDelta(value: value, unit: .kilopascal)
    }

    public static func pascal(_ value: Double) throws -> PressureDelta {
        try PressureDelta(value: value, unit: .pascal)
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.pascalsPerUnit
    }

    public var magnitude: PressureDelta {
        PressureDelta(uncheckedPascal: Swift.abs(siValue))
    }

    public static let zero = PressureDelta(uncheckedPascal: 0.0)

    public static func < (lhs: PressureDelta, rhs: PressureDelta) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .pascal, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(PressureDelta.self, from: decoder)
    }
}

/// Unified explicit-scale pressure value for module I/O and UI display.
public enum Pressure: Sendable, Hashable, Codable {
    case absolute(AbsolutePressure)
    case gauge(GaugePressure)

    public var asAbsolute: AbsolutePressure {
        switch self {
        case .absolute(let absP):
            return absP
        case .gauge(let gaugeP):
            return gaugeP.absolute
        }
    }

    public func asGauge(relativeTo reference: AtmosphericReference = .standardSeaLevel) -> GaugePressure {
        switch self {
        case .absolute(let absP):
            return absP.gauge(relativeTo: reference)
        case .gauge(let gaugeP):
            return gaugeP.reference == reference ? gaugeP : gaugeP.absolute.gauge(relativeTo: reference)
        }
    }
}

// MARK: - Dimensional Pressure Arithmetic

public extension AbsolutePressure {
    static func + (lhs: AbsolutePressure, rhs: PressureDelta) throws -> AbsolutePressure {
        try AbsolutePressure.pascal(lhs.siValue + rhs.siValue)
    }

    static func - (lhs: AbsolutePressure, rhs: PressureDelta) throws -> AbsolutePressure {
        try AbsolutePressure.pascal(lhs.siValue - rhs.siValue)
    }

    static func - (lhs: AbsolutePressure, rhs: AbsolutePressure) -> PressureDelta {
        PressureDelta(uncheckedPascal: lhs.siValue - rhs.siValue)
    }
}

public extension GaugePressure {
    static func - (lhs: GaugePressure, rhs: GaugePressure) throws -> PressureDelta {
        guard lhs.reference == rhs.reference else {
            throw UnitError.mismatchedAtmosphericReference
        }
        return PressureDelta(uncheckedPascal: lhs.gaugePa - rhs.gaugePa)
    }
}

public extension PressureDelta {
    static func + (lhs: PressureDelta, rhs: PressureDelta) -> PressureDelta {
        PressureDelta(uncheckedPascal: lhs.siValue + rhs.siValue)
    }

    static func - (lhs: PressureDelta, rhs: PressureDelta) -> PressureDelta {
        PressureDelta(uncheckedPascal: lhs.siValue - rhs.siValue)
    }

    static prefix func - (rhs: PressureDelta) -> PressureDelta {
        PressureDelta(uncheckedPascal: -rhs.siValue)
    }
}
