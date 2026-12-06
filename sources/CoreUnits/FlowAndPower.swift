import Foundation

/// Mass flow rate (`kg/s`, `kg/h`, `lb/h`), `>= 0`.
public struct MassFlow: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case kgPerSecond = "kg/s"
        case kgPerHour = "kg/h"
        case lbPerHour = "lb/h"

        public var symbol: String { rawValue }

        fileprivate var kgPerSecondPerUnit: Double {
            switch self {
            case .kgPerSecond: return 1.0
            case .kgPerHour: return 1.0 / 3_600.0
            case .lbPerHour: return 0.45359237 / 3_600.0
            }
        }
    }

    internal let siValue: Double // kg/s

    internal init(uncheckedSI: Double) {
        self.siValue = uncheckedSI
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.kgPerSecondPerUnit, quantity: "MassFlow")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.kgPerSecondPerUnit
    }

    public static func kgPerSecond(_ value: Double) throws -> MassFlow {
        try MassFlow(value: value, unit: .kgPerSecond)
    }

    public static func kgPerHour(_ value: Double) throws -> MassFlow {
        try MassFlow(value: value, unit: .kgPerHour)
    }

    public static func + (lhs: MassFlow, rhs: MassFlow) -> MassFlow {
        MassFlow(uncheckedSI: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: MassFlow, rhs: MassFlow) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kgPerSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(MassFlow.self, from: decoder)
    }
}

/// Volumetric flow rate (`m³/s`, `m³/h`, `L/min`, `CFM`), `>= 0`.
public struct VolumeFlow: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case cubicMetersPerSecond = "m³/s"
        case cubicMetersPerHour = "m³/h"
        case litersPerMinute = "L/min"
        case cfm = "ft³/min"

        public var symbol: String { rawValue }

        fileprivate var m3PerSecondPerUnit: Double {
            switch self {
            case .cubicMetersPerSecond: return 1.0
            case .cubicMetersPerHour: return 1.0 / 3_600.0
            case .litersPerMinute: return 0.001 / 60.0
            case .cfm: return 0.028316846592 / 60.0
            }
        }
    }

    internal let siValue: Double // m³/s

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.m3PerSecondPerUnit, quantity: "VolumeFlow")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.m3PerSecondPerUnit
    }

    public static func m3PerHour(_ value: Double) throws -> VolumeFlow {
        try VolumeFlow(value: value, unit: .cubicMetersPerHour)
    }

    public static func m3PerSecond(_ value: Double) throws -> VolumeFlow {
        try VolumeFlow(value: value, unit: .cubicMetersPerSecond)
    }

    public static func < (lhs: VolumeFlow, rhs: VolumeFlow) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .cubicMetersPerSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(VolumeFlow.self, from: decoder)
    }
}

/// Thermal power / cooling or heating capacity (`W`, `kW`, `MW`, `kcal/h`, `TR`).
/// Intentionally distinct from `MechanicalPower` and `ElectricalPower` to prevent invalid additions.
public struct ThermalPower: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case watt = "W"
        case kilowatt = "kW"
        case megawatt = "MW"
        case kcalPerHour = "kcal/h"
        case tonOfRefrigeration = "TR"

        public var symbol: String { rawValue }

        fileprivate var wattsPerUnit: Double {
            switch self {
            case .watt: return 1.0
            case .kilowatt: return 1_000.0
            case .megawatt: return 1_000_000.0
            case .kcalPerHour: return 4_186.8 / 3_600.0 // International Table kcal (GOST 8.417-2002) = 1.163 W
            case .tonOfRefrigeration: return 3_516.8528420667
            }
        }
    }

    internal let siValue: Double // W

    internal init(uncheckedWatts: Double) {
        self.siValue = uncheckedWatts
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.wattsPerUnit, quantity: "ThermalPower")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.wattsPerUnit
    }

    public static func watt(_ value: Double) throws -> ThermalPower {
        try ThermalPower(value: value, unit: .watt)
    }

    public static func kW(_ value: Double) throws -> ThermalPower {
        try ThermalPower(value: value, unit: .kilowatt)
    }

    public static let zero = ThermalPower(uncheckedWatts: 0.0)

    public static func + (lhs: ThermalPower, rhs: ThermalPower) -> ThermalPower {
        ThermalPower(uncheckedWatts: lhs.siValue + rhs.siValue)
    }

    public static func - (lhs: ThermalPower, rhs: ThermalPower) -> ThermalPower {
        ThermalPower(uncheckedWatts: lhs.siValue - rhs.siValue)
    }

    public static func < (lhs: ThermalPower, rhs: ThermalPower) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .watt, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ThermalPower.self, from: decoder)
    }
}

/// Thermodynamic or shaft mechanical power (`W`, `kW`), `>= 0`.
/// Distinct from `ElectricalPower` (motor/grid input) and `ThermalPower`.
public struct MechanicalPower: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case watt = "W"
        case kilowatt = "kW"

        public var symbol: String { rawValue }

        fileprivate var wattsPerUnit: Double {
            switch self {
            case .watt: return 1.0
            case .kilowatt: return 1_000.0
            }
        }
    }

    internal let siValue: Double // W

    internal init(uncheckedWatts: Double) {
        self.siValue = uncheckedWatts
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.wattsPerUnit, quantity: "MechanicalPower")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.wattsPerUnit
    }

    public static func kW(_ value: Double) throws -> MechanicalPower {
        try MechanicalPower(value: value, unit: .kilowatt)
    }

    public static func watt(_ value: Double) throws -> MechanicalPower {
        try MechanicalPower(value: value, unit: .watt)
    }

    public static func + (lhs: MechanicalPower, rhs: MechanicalPower) -> MechanicalPower {
        MechanicalPower(uncheckedWatts: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: MechanicalPower, rhs: MechanicalPower) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .watt, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(MechanicalPower.self, from: decoder)
    }
}

/// Electrical input power (`W`, `kW`), `>= 0`.
public struct ElectricalPower: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case watt = "W"
        case kilowatt = "kW"

        public var symbol: String { rawValue }

        fileprivate var wattsPerUnit: Double {
            switch self {
            case .watt: return 1.0
            case .kilowatt: return 1_000.0
            }
        }
    }

    internal let siValue: Double // W

    internal init(uncheckedWatts: Double) {
        self.siValue = uncheckedWatts
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.wattsPerUnit, quantity: "ElectricalPower")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.wattsPerUnit
    }

    public static func kW(_ value: Double) throws -> ElectricalPower {
        try ElectricalPower(value: value, unit: .kilowatt)
    }

    public static func watt(_ value: Double) throws -> ElectricalPower {
        try ElectricalPower(value: value, unit: .watt)
    }

    public static func + (lhs: ElectricalPower, rhs: ElectricalPower) -> ElectricalPower {
        ElectricalPower(uncheckedWatts: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: ElectricalPower, rhs: ElectricalPower) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .watt, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ElectricalPower.self, from: decoder)
    }
}

/// Thermal energy (`J`, `kJ`, `kWh_th`, `MWh_th`). Distinct from `ElectricalEnergy`.
public struct ThermalEnergy: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case joule = "J"
        case kilojoule = "kJ"
        case kilowattHour = "kWh_th"
        case megawattHour = "MWh_th"

        public var symbol: String { rawValue }

        fileprivate var joulesPerUnit: Double {
            switch self {
            case .joule: return 1.0
            case .kilojoule: return 1_000.0
            case .kilowattHour: return 3_600_000.0
            case .megawattHour: return 3_600_000_000.0
            }
        }
    }

    internal let siValue: Double // J

    internal init(uncheckedJoules: Double) {
        self.siValue = uncheckedJoules
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convert(value, factor: unit.joulesPerUnit, quantity: "ThermalEnergy")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.joulesPerUnit
    }

    public static func kWh(_ value: Double) throws -> ThermalEnergy {
        try ThermalEnergy(value: value, unit: .kilowattHour)
    }

    public static func + (lhs: ThermalEnergy, rhs: ThermalEnergy) -> ThermalEnergy {
        ThermalEnergy(uncheckedJoules: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: ThermalEnergy, rhs: ThermalEnergy) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .joule, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ThermalEnergy.self, from: decoder)
    }
}

/// Electrical energy (`J`, `kJ`, `kWh`, `MWh`), `>= 0`. Distinct from `ThermalEnergy`.
public struct ElectricalEnergy: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case joule = "J"
        case kilojoule = "kJ"
        case kilowattHour = "kWh"
        case megawattHour = "MWh"

        public var symbol: String { rawValue }

        fileprivate var joulesPerUnit: Double {
            switch self {
            case .joule: return 1.0
            case .kilojoule: return 1_000.0
            case .kilowattHour: return 3_600_000.0
            case .megawattHour: return 3_600_000_000.0
            }
        }
    }

    internal let siValue: Double // J

    internal init(uncheckedJoules: Double) {
        self.siValue = uncheckedJoules
    }

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.joulesPerUnit, quantity: "ElectricalEnergy")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.joulesPerUnit
    }

    public static func kWh(_ value: Double) throws -> ElectricalEnergy {
        try ElectricalEnergy(value: value, unit: .kilowattHour)
    }

    public static func + (lhs: ElectricalEnergy, rhs: ElectricalEnergy) -> ElectricalEnergy {
        ElectricalEnergy(uncheckedJoules: lhs.siValue + rhs.siValue)
    }

    public static func < (lhs: ElectricalEnergy, rhs: ElectricalEnergy) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .joule, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(ElectricalEnergy.self, from: decoder)
    }
}

/// Overall heat transfer coefficient (`W/(m²·K)`, `kcal/(m²·h·K)`), `>= 0`.
public struct HeatTransferCoeff: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case wPerM2K = "W/(m²·K)"
        case kcalPerM2hK = "kcal/(m²·h·K)"

        public var symbol: String { rawValue }

        fileprivate var siPerUnit: Double {
            switch self {
            case .wPerM2K: return 1.0
            case .kcalPerM2hK: return 4_186.8 / 3_600.0 // International Table kcal (GOST 8.417-2002) = 1.163 W/(m²·K)
            }
        }
    }

    internal let siValue: Double

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.siPerUnit, quantity: "HeatTransferCoeff")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.siPerUnit
    }

    public static func wPerM2K(_ value: Double) throws -> HeatTransferCoeff {
        try HeatTransferCoeff(value: value, unit: .wPerM2K)
    }

    public static func < (lhs: HeatTransferCoeff, rhs: HeatTransferCoeff) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .wPerM2K, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(HeatTransferCoeff.self, from: decoder)
    }

    /// Combines clean heat-transfer coefficient with an additional fouling resistance: `1 / (1/U_clean + R_f)`.
    public func applyingFouling(_ foulingResistance: ThermalResistance) throws -> HeatTransferCoeff {
        guard siValue > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "HeatTransferCoeff", value: siValue)
        }
        let rTotal = (1.0 / siValue) + foulingResistance.siValue
        return try HeatTransferCoeff.wPerM2K(1.0 / rTotal)
    }
}

/// Valve flow coefficient (`Kv` in `m³/h` at `1 bar` water ΔP, or `Cv` in `US gal/min` at `1 psi`), `>= 0`.
public struct FlowCoefficient: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case kv = "Kv (m³/h)"
        case cv = "Cv (gpm)"

        public var symbol: String { rawValue }

        // Exact conversion from US gal/min @ 1 psi to m³/h @ 1 bar:
        // (0.003785411784 m³/gal * 60 min/h) / sqrt(0.06894757293168361 bar/psi)
        private static let kvPerCv: Double = (0.003785411784 * 60.0) / sqrt(0.06894757293168361)

        fileprivate var kvPerUnit: Double {
            switch self {
            case .kv: return 1.0
            case .cv: return Self.kvPerCv
            }
        }
    }

    internal let siValue: Double // Kv (m³/h @ 1 bar)

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.kvPerUnit, quantity: "FlowCoefficient")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.kvPerUnit
    }

    public static func kv(_ value: Double) throws -> FlowCoefficient {
        try FlowCoefficient(value: value, unit: .kv)
    }

    public static func < (lhs: FlowCoefficient, rhs: FlowCoefficient) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .kv, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(FlowCoefficient.self, from: decoder)
    }
}

/// Air change / infiltration rate (`1/s`, `1/h`, `1/day`), `>= 0`.
public struct AirChangeRate: PhysicalQuantity, Comparable {
    public enum Unit: String, QuantityUnit {
        case perSecond = "1/s"
        case perHour = "1/h"
        case perDay = "1/day"

        public var symbol: String { rawValue }

        fileprivate var perSecondPerUnit: Double {
            switch self {
            case .perSecond: return 1.0
            case .perHour: return 1.0 / 3_600.0
            case .perDay: return 1.0 / 86_400.0
            }
        }
    }

    internal let siValue: Double // 1/s

    public init(value: Double, unit: Unit) throws {
        self.siValue = try UnitValidation.convertNonNegative(value, factor: unit.perSecondPerUnit, quantity: "AirChangeRate")
    }

    public func value(in unit: Unit) -> Double {
        siValue / unit.perSecondPerUnit
    }

    public static func perDay(_ value: Double) throws -> AirChangeRate {
        try AirChangeRate(value: value, unit: .perDay)
    }

    public static func < (lhs: AirChangeRate, rhs: AirChangeRate) -> Bool {
        lhs.siValue < rhs.siValue
    }

    public func encode(to encoder: Encoder) throws {
        try QuantityCoding.encode(self, unit: .perSecond, to: encoder)
    }

    public init(from decoder: Decoder) throws {
        self = try QuantityCoding.decode(AirChangeRate.self, from: decoder)
    }
}

/// Dimensionless ratio (e.g., pressure ratio Π, safety multiplier).
public struct DimensionlessRatio: Sendable, Hashable, Codable, Comparable {
    public let rawRatio: Double

    public init(rawRatio: Double) throws {
        self.rawRatio = try UnitValidation.requireFinite(rawRatio, quantity: "DimensionlessRatio")
    }

    public static func < (lhs: DimensionlessRatio, rhs: DimensionlessRatio) -> Bool {
        lhs.rawRatio < rhs.rawRatio
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Double.self)
        do {
            self = try DimensionlessRatio(rawRatio: raw)
        } catch {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: error.localizedDescription)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawRatio)
    }
}

/// Coefficient of Performance (`COP` / `EER`), strictly finite and distinguished from raw ratios.
public struct COP: Sendable, Hashable, Codable, Comparable {
    public let rawValue: Double

    public init(rawValue: Double) throws {
        self.rawValue = try UnitValidation.requireFinite(rawValue, quantity: "COP")
    }

    public static func < (lhs: COP, rhs: COP) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Double.self)
        do {
            self = try COP(rawValue: raw)
        } catch {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: error.localizedDescription)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// Bounded percentage (`0 ... 100 %`).
public struct Percentage: Sendable, Hashable, Codable, Comparable {
    public let percent: Double

    public var fraction: Double { percent / 100.0 }

    public init(percent: Double) throws {
        self.percent = try UnitValidation.requireRange(
            percent,
            min: 0.0,
            max: 100.0,
            quantity: "Percentage"
        )
    }

    public static func fromFraction(_ fraction: Double) throws -> Percentage {
        let finite = try UnitValidation.requireFinite(fraction, quantity: "Percentage")
        return try Percentage(percent: finite * 100.0)
    }

    public static func < (lhs: Percentage, rhs: Percentage) -> Bool {
        lhs.percent < rhs.percent
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Double.self)
        do {
            self = try Percentage(percent: raw)
        } catch {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: error.localizedDescription)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(percent)
    }
}

// MARK: - Dimensional Flow & Power Arithmetic

public extension MassFlow {
    static func * (lhs: MassFlow, rhs: Enthalpy) -> ThermalPower {
        ThermalPower(uncheckedWatts: lhs.siValue * rhs.siValue)
    }
}

public extension ThermalPower {
    static func / (lhs: ThermalPower, rhs: ElectricalPower) throws -> COP {
        guard rhs.siValue > 0.0 else {
            throw UnitError.divisionByZero(quantity: "COP (ElectricalPower == 0)")
        }
        return try COP(rawValue: lhs.siValue / rhs.siValue)
    }

    static func / (lhs: ThermalPower, rhs: MechanicalPower) throws -> COP {
        guard rhs.siValue > 0.0 else {
            throw UnitError.divisionByZero(quantity: "COP (MechanicalPower == 0)")
        }
        return try COP(rawValue: lhs.siValue / rhs.siValue)
    }
}

public extension ThermalEnergy {
    static func / (lhs: ThermalEnergy, rhs: ElectricalEnergy) throws -> COP {
        guard rhs.siValue > 0.0 else {
            throw UnitError.divisionByZero(quantity: "SeasonalCOP (ElectricalEnergy == 0)")
        }
        return try COP(rawValue: lhs.siValue / rhs.siValue)
    }
}
