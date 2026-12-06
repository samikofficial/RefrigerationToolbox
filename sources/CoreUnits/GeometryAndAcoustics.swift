import Foundation

/// Linear length (`mm`, `cm`, `m`, `in`), `>= 0`.
public struct Length: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case millimeter = "mm"
        case centimeter = "cm"
        case meter = "m"
        case inch = "in"

        public var symbol: String { rawValue }

        fileprivate var metersPerUnit: Double {
            switch self {
            case .millimeter: return 0.001
            case .centimeter: return 0.01
            case .meter: return 1.0
            case .inch: return 0.0254
            }
        }
    }

    internal let siValue: Double // m

    internal init(uncheckedMeters: Double) {
        self.siValue = uncheckedMeters
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.metersPerUnit, quantity: "Length")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.metersPerUnit
    }

    public static func millimeter(_ value: Double) throws -> Length {
        try Length(value: value, unit: .millimeter)
    }

    public static func meter(_ value: Double) throws -> Length {
        try Length(value: value, unit: .meter)
    }

    public static func + (lhs: Length, rhs: Length) -> Length {
        Length(uncheckedMeters: lhs.siValue + rhs.siValue)
    }

    public static func * (lhs: Length, rhs: Length) -> Area {
        Area(uncheckedSquareMeters: lhs.siValue * rhs.siValue)
    }

    public static func < (lhs: Length, rhs: Length) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .meter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Length.self, from: decoder)
    }
}

/// Surface or cross-sectional area (`mm²`, `m²`), `>= 0`.
public struct Area: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case squareMillimeter = "mm²"
        case squareMeter = "m²"

        public var symbol: String { rawValue }

        fileprivate var squareMetersPerUnit: Double {
            switch self {
            case .squareMillimeter: return 1e-6
            case .squareMeter: return 1.0
            }
        }
    }

    internal let siValue: Double // m²

    internal init(uncheckedSquareMeters: Double) {
        self.siValue = uncheckedSquareMeters
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.squareMetersPerUnit, quantity: "Area")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.squareMetersPerUnit
    }

    public static func squareMeter(_ value: Double) throws -> Area {
        try Area(value: value, unit: .squareMeter)
    }

    public static func + (lhs: Area, rhs: Area) -> Area {
        Area(uncheckedSquareMeters: lhs.siValue + rhs.siValue)
    }

    public static func * (lhs: Area, rhs: Length) -> Volume {
        Volume(uncheckedCubicMeters: lhs.siValue * rhs.siValue)
    }

    public static func < (lhs: Area, rhs: Area) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .squareMeter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Area.self, from: decoder)
    }
}

/// Geometric volume (`m³`, `dm³`, `L`), `>= 0`.
public struct Volume: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case cubicMeter = "m³"
        case cubicDecimeter = "dm³"
        case liter = "L"

        public var symbol: String { rawValue }

        fileprivate var cubicMetersPerUnit: Double {
            switch self {
            case .cubicMeter: return 1.0
            case .cubicDecimeter, .liter: return 0.001
            }
        }
    }

    internal let siValue: Double // m³

    internal init(uncheckedCubicMeters: Double) {
        self.siValue = uncheckedCubicMeters
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.cubicMetersPerUnit, quantity: "Volume")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.cubicMetersPerUnit
    }

    public static func cubicMeter(_ value: Double) throws -> Volume {
        try Volume(value: value, unit: .cubicMeter)
    }

    public static func liter(_ value: Double) throws -> Volume {
        try Volume(value: value, unit: .liter)
    }

    public static func + (lhs: Volume, rhs: Volume) -> Volume {
        Volume(uncheckedCubicMeters: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: Volume, rhs: Volume) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .cubicMeter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Volume.self, from: decoder)
    }
}

/// Mass (`g`, `kg`, `t`, `lb`), `>= 0`.
public struct Mass: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case gram = "g"
        case kilogram = "kg"
        case tonne = "t"
        case pound = "lb"

        public var symbol: String { rawValue }

        fileprivate var kgPerUnit: Double {
            switch self {
            case .gram: return 0.001
            case .kilogram: return 1.0
            case .tonne: return 1_000.0
            case .pound: return 0.45359237
            }
        }
    }

    internal let siValue: Double // kg

    internal init(uncheckedKg: Double) {
        self.siValue = uncheckedKg
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.kgPerUnit, quantity: "Mass")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.kgPerUnit
    }

    public static func kg(_ value: Double) throws -> Mass {
        try Mass(value: value, unit: .kilogram)
    }

    public static func + (lhs: Mass, rhs: Mass) -> Mass {
        Mass(uncheckedKg: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: Mass, rhs: Mass) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kilogram, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Mass.self, from: decoder)
    }
}

/// Flow or fluid velocity (`m/s`, `m/min`, `ft/s`), `>= 0`.
public struct Velocity: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case metersPerSecond = "m/s"
        case metersPerMinute = "m/min"
        case feetPerSecond = "ft/s"

        public var symbol: String { rawValue }

        fileprivate var mpsPerUnit: Double {
            switch self {
            case .metersPerSecond: return 1.0
            case .metersPerMinute: return 1.0 / 60.0
            case .feetPerSecond: return 0.3048
            }
        }
    }

    internal let siValue: Double // m/s

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.mpsPerUnit, quantity: "Velocity")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.mpsPerUnit
    }

    public static func mps(_ value: Double) throws -> Velocity {
        try Velocity(value: value, unit: .metersPerSecond)
    }

    public static func < (lhs: Velocity, rhs: Velocity) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .metersPerSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Velocity.self, from: decoder)
    }
}

/// Time duration (`s`, `min`, `h`, `day`, `year` = 8760 h), `>= 0`.
public struct TimeDuration: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case second = "s"
        case minute = "min"
        case hour = "h"
        case day = "day"
        case year = "year"

        public var symbol: String { rawValue }

        fileprivate var secondsPerUnit: Double {
            switch self {
            case .second: return 1.0
            case .minute: return 60.0
            case .hour: return 3_600.0
            case .day: return 86_400.0
            case .year: return 8_760.0 * 3_600.0
            }
        }
    }

    internal let siValue: Double // s

    internal init(uncheckedSeconds: Double) {
        self.siValue = uncheckedSeconds
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.secondsPerUnit, quantity: "TimeDuration")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.secondsPerUnit
    }

    public static func hours(_ value: Double) throws -> TimeDuration {
        try TimeDuration(value: value, unit: .hour)
    }

    public static func seconds(_ value: Double) throws -> TimeDuration {
        try TimeDuration(value: value, unit: .second)
    }

    public static func + (lhs: TimeDuration, rhs: TimeDuration) -> TimeDuration {
        TimeDuration(uncheckedSeconds: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: TimeDuration, rhs: TimeDuration) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .second, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(TimeDuration.self, from: decoder)
    }
}

/// Product of design gauge pressure and internal volume (`PS · V`) used for TR TS 032/2013 classification.
public struct PressureVolumeProduct: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case pascalCubicMeter = "Pa·m³"
        case megapascalCubicMeter = "MPa·m³"
        case barGaugeLiter = "bar(g)·L"

        public var symbol: String { rawValue }

        fileprivate var siPerUnit: Double {
            switch self {
            case .pascalCubicMeter: return 1.0
            case .megapascalCubicMeter: return 1_000_000.0
            case .barGaugeLiter: return 100.0 // 1 bar * 1 L = 1e5 Pa * 1e-3 m³ = 100 Pa·m³
            }
        }
    }

    internal let siValue: Double // Pa·m³

    internal init(uncheckedSI: Double) {
        self.siValue = uncheckedSI
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.siPerUnit, quantity: "PressureVolumeProduct")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.siPerUnit
    }

    public static func < (lhs: PressureVolumeProduct, rhs: PressureVolumeProduct) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .pascalCubicMeter, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(PressureVolumeProduct.self, from: decoder)
    }
}

/// Logarithmic A-weighted sound pressure level (`dB(A)`).
/// Linear `+` is intentionally absent; use `combine(_:)` for logarithmic decibel summation.
public struct SoundPressureLevel: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case dBA = "dB(A)"

        public var symbol: String { rawValue }
    }

    internal let siValue: Double // dB(A)

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.requireFinite(value, quantity: "SoundPressureLevel")
    }

    public func value(in unit: Unit) -> Double {
        siValue
    }

    public static func dBA(_ value: Double) throws -> SoundPressureLevel {
        try SoundPressureLevel(value: value, unit: .dBA)
    }

    /// Energetic logarithmic addition: `10 * log10(sum(10^(Li / 10)))`.
    public static func combine(_ levels: [SoundPressureLevel]) -> SoundPressureLevel? {
        guard !levels.isEmpty else { return nil }
        let linearSum = levels.reduce(0.0) { $0 + pow(10.0, $1.siValue / 10.0) }
        guard linearSum > 0.0 else { return nil }
        return try? SoundPressureLevel(value: 10.0 * log10(linearSum), unit: .dBA)
    }

    public static func < (lhs: SoundPressureLevel, rhs: SoundPressureLevel) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .dBA, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(SoundPressureLevel.self, from: decoder)
    }
}

/// Electrical supply or VFD frequency (`Hz`, `kHz`), `> 0`.
public struct Frequency: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case hertz = "Hz"
        case kilohertz = "kHz"

        public var symbol: String { rawValue }

        fileprivate var hzPerUnit: Double {
            switch self {
            case .hertz: return 1.0
            case .kilohertz: return 1_000.0
            }
        }
    }

    internal let siValue: Double // Hz

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertPositive(value, factor: unit.hzPerUnit, quantity: "Frequency")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.hzPerUnit
    }

    public static func hz(_ value: Double) throws -> Frequency {
        try Frequency(value: value, unit: .hertz)
    }

    public static func < (lhs: Frequency, rhs: Frequency) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .hertz, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Frequency.self, from: decoder)
    }
}

/// Electrical voltage (`V`), `> 0`.
public struct Voltage: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case volt = "V"

        public var symbol: String { rawValue }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit = .volt) throws {
        self.siValue = try UnitValidation.requirePositive(value, quantity: "Voltage")
    }

    public func value(in unit: Unit = .volt) -> Double {
        siValue
    }

    public static func volts(_ value: Double) throws -> Voltage {
        try Voltage(value: value, unit: .volt)
    }

    public static func < (lhs: Voltage, rhs: Voltage) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .volt, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(Voltage.self, from: decoder)
    }
}

/// Electric current (`A`), `>= 0`.
public struct ElectricCurrent: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case ampere = "A"

        public var symbol: String { rawValue }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit = .ampere) throws {
        self.siValue = try UnitValidation.requireNonNegative(value, quantity: "ElectricCurrent")
    }

    public func value(in unit: Unit = .ampere) -> Double {
        siValue
    }

    public static func amperes(_ value: Double) throws -> ElectricCurrent {
        try ElectricCurrent(value: value, unit: .ampere)
    }

    public static func < (lhs: ElectricCurrent, rhs: ElectricCurrent) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .ampere, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ElectricCurrent.self, from: decoder)
    }
}

public enum CurrencyCode: String, Sendable, Hashable, Codable, CaseIterable {
    case rub = "RUB"
    case usd = "USD"
    case eur = "EUR"
}

/// Monetary amount tagged with explicit currency (default RF profile: `RUB`).
public struct CurrencyAmount: Sendable, Hashable, Codable {
    public let amount: Double
    public let currency: CurrencyCode

    public init(amount: Double, currency: CurrencyCode = .rub) throws {
        self.amount = try UnitValidation.requireFinite(amount, quantity: "CurrencyAmount")
        self.currency = currency
    }

    private enum CodingKeys: String, CodingKey {
        case amount
        case currency
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawAmount = try container.decode(Double.self, forKey: .amount)
        let currency = try container.decode(CurrencyCode.self, forKey: .currency)
        do {
            self = try CurrencyAmount(amount: rawAmount, currency: currency)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .amount,
                in: container,
                debugDescription: error.localizedDescription
            )
        }
    }
}

/// Electricity tariff rate (`currency / kWh`), `>= 0`.
public struct EnergyCostRate: Sendable, Hashable, Codable {
    public let perKWh: Double
    public let currency: CurrencyCode

    public init(perKWh: Double, currency: CurrencyCode = .rub) throws {
        self.perKWh = try UnitValidation.requireNonNegative(perKWh, quantity: "EnergyCostRate")
        self.currency = currency
    }

    public func cost(for energy: ElectricalEnergy) throws -> CurrencyAmount {
        try CurrencyAmount(amount: energy.value(in: .kilowattHour) * perKWh, currency: currency)
    }

    private enum CodingKeys: String, CodingKey {
        case perKWh
        case currency
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawRate = try container.decode(Double.self, forKey: .perKWh)
        let currency = try container.decode(CurrencyCode.self, forKey: .currency)
        do {
            self = try EnergyCostRate(perKWh: rawRate, currency: currency)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .perKWh,
                in: container,
                debugDescription: error.localizedDescription
            )
        }
    }
}

// MARK: - Dimensional Geometry & Energy Arithmetic

public extension GaugePressure {
    static func * (lhs: GaugePressure, rhs: Volume) -> PressureVolumeProduct {
        PressureVolumeProduct(uncheckedSI: lhs.gaugePa * rhs.siValue)
    }
}

public extension ThermalPower {
    static func * (lhs: ThermalPower, rhs: TimeDuration) -> ThermalEnergy {
        ThermalEnergy(uncheckedJoules: lhs.siValue * rhs.siValue)
    }
}

public extension ElectricalPower {
    static func * (lhs: ElectricalPower, rhs: TimeDuration) -> ElectricalEnergy {
        ElectricalEnergy(uncheckedJoules: lhs.siValue * rhs.siValue)
    }
}
