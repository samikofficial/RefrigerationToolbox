import Foundation

/// Errors thrown when constructing or combining strictly typed physical quantities.
public enum UnitError: Error, Sendable, Equatable, LocalizedError {
    case nonFiniteValue(quantity: String)
    case nonPositiveAbsolutePressure(pascal: Double)
    case vacuumBelowAbsoluteZero(gaugePa: Double, atmosphericPa: Double)
    case mismatchedAtmosphericReference
    case belowAbsoluteZero(kelvin: Double)
    case negativeQuantity(quantity: String, value: Double)
    case nonPositiveQuantity(quantity: String, value: Double)
    case outOfRange(quantity: String, value: Double, min: Double, max: Double)
    case divisionByZero(quantity: String)
    case unitMismatch(expected: String, actual: String)

    public var errorDescription: String? {
        switch self {
        case .nonFiniteValue(let quantity):
            return "Non-finite value (NaN or infinite) provided for \(quantity)."
        case .nonPositiveAbsolutePressure(let pascal):
            return "Absolute pressure must be > 0 Pa(a), got \(pascal) Pa(a)."
        case .vacuumBelowAbsoluteZero(let gaugePa, let atmosphericPa):
            return "Gauge pressure \(gaugePa) Pa(g) with atmospheric reference \(atmosphericPa) Pa(a) yields absolute pressure <= 0 Pa(a)."
        case .mismatchedAtmosphericReference:
            return "Cannot directly subtract gauge pressures with different atmospheric references."
        case .belowAbsoluteZero(let kelvin):
            return "Absolute temperature must be > 0 K, got \(kelvin) K."
        case .negativeQuantity(let quantity, let value):
            return "\(quantity) cannot be negative, got \(value)."
        case .nonPositiveQuantity(let quantity, let value):
            return "\(quantity) must be strictly positive (> 0), got \(value)."
        case .outOfRange(let quantity, let value, let min, let max):
            return "\(quantity) value \(value) is outside valid range [\(min), \(max)]."
        case .divisionByZero(let quantity):
            return "Division by zero while computing \(quantity)."
        case .unitMismatch(let expected, let actual):
            return "Decoded unit '\(actual)' does not match expected unit '\(expected)'."
        }
    }
}
