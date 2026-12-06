import Foundation

/// Marker protocol for unit enumerations attached to a `PhysicalQuantity`.
public protocol QuantityUnit: RawRepresentable, Hashable, Sendable, Codable, CaseIterable where RawValue == String {
    var symbol: String { get }
}

/// Base contract for all strictly typed physical quantities in `CoreUnits`.
/// Raw numeric storage (`siValue`) remains internal so no bare `Double` crosses module boundaries.
public protocol PhysicalQuantity: Sendable, Hashable, Codable {
    associatedtype Unit: QuantityUnit
    init(value: Double, unit: Unit) throws
    func value(in unit: Unit) -> Double
}

internal enum UnitValidation {
    static func requireFinite(_ value: Double, quantity: String) throws -> Double {
        guard value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: quantity)
        }
        return value
    }

    static func convert(_ value: Double, factor: Double, quantity: String) throws -> Double {
        let finiteInput = try requireFinite(value, quantity: quantity)
        return try requireFinite(finiteInput * factor, quantity: quantity)
    }

    static func convertPositive(_ value: Double, factor: Double, quantity: String) throws -> Double {
        let scaled = try convert(value, factor: factor, quantity: quantity)
        guard scaled > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: quantity, value: scaled)
        }
        return scaled
    }

    static func convertNonNegative(_ value: Double, factor: Double, quantity: String) throws -> Double {
        let scaled = try convert(value, factor: factor, quantity: quantity)
        guard scaled >= 0.0 else {
            throw UnitError.negativeQuantity(quantity: quantity, value: scaled)
        }
        return scaled
    }

    static func requirePositive(_ value: Double, quantity: String) throws -> Double {
        try convertPositive(value, factor: 1.0, quantity: quantity)
    }

    static func requireNonNegative(_ value: Double, quantity: String) throws -> Double {
        try convertNonNegative(value, factor: 1.0, quantity: quantity)
    }

    static func requireRange(_ value: Double, min: Double, max: Double, quantity: String) throws -> Double {
        let finite = try requireFinite(value, quantity: quantity)
        guard finite >= min && finite <= max else {
            throw UnitError.outOfRange(quantity: quantity, value: finite, min: min, max: max)
        }
        return finite
    }
}

/// Shared Codable envelope ensuring every serialized quantity carries an explicit unit tag
/// and passes domain validation upon decoding.
internal struct EncodedQuantity: Codable {
    let value: Double
    let unit: String
}

internal enum QuantityCoding {
    static func encode<Q: PhysicalQuantity>(_ quantity: Q, unit: Q.Unit, to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(EncodedQuantity(value: quantity.value(in: unit), unit: unit.rawValue))
    }

    static func decode<Q: PhysicalQuantity>(_ type: Q.Type, from decoder: Decoder) throws -> Q {
        let container = try decoder.singleValueContainer()
        let payload = try container.decode(EncodedQuantity.self)
        guard let unit = Q.Unit(rawValue: payload.unit) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown unit '\(payload.unit)' for \(Q.self)."
            )
        }
        do {
            return try Q(value: payload.value, unit: unit)
        } catch {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid \(Q.self) value \(payload.value) \(unit.rawValue): \(error.localizedDescription)"
            )
        }
    }
}
