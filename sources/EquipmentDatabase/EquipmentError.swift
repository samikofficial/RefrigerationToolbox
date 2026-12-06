import CoreUnits
import Foundation

/// Errors thrown by `EquipmentDatabase` models and evaluators.
public enum EquipmentDatabaseError: Error, Sendable, Equatable, LocalizedError {
    case invalidRecord(String)
    case incompatiblePolynomialUnit(metric: PolynomialMetricType, outputUnit: PolynomialOutputUnit)
    case outOfPolynomialBounds(
        tEvap: Temperature,
        tCond: Temperature,
        minEvap: Temperature,
        maxEvap: Temperature,
        minCond: Temperature,
        maxCond: Temperature
    )
    case nonFinitePolynomialResult
    case unsupportedFrequency(requested: Frequency, nominal: Frequency)
    case envelopeMismatch(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidRecord(reason):
            return "Invalid equipment catalog record: \(reason)"
        case let .incompatiblePolynomialUnit(metric, outputUnit):
            return "Incompatible polynomial output unit \(outputUnit.rawValue) for metric \(metric.rawValue)."
        case let .outOfPolynomialBounds(tEvap, tCond, minEvap, maxEvap, minCond, maxCond):
            let to = tEvap.value(in: .celsius)
            let tc = tCond.value(in: .celsius)
            let toMin = minEvap.value(in: .celsius)
            let toMax = maxEvap.value(in: .celsius)
            let tcMin = minCond.value(in: .celsius)
            let tcMax = maxCond.value(in: .celsius)
            return "Operating point (To=\(to) °C, Tc=\(tc) °C) is outside polynomial bounds [\(toMin)..\(toMax) °C] × [\(tcMin)..\(tcMax) °C]; extrapolation is prohibited."
        case .nonFinitePolynomialResult:
            return "Polynomial evaluation produced a non-finite result."
        case let .unsupportedFrequency(requested, nominal):
            return "Requested frequency \(requested.value(in: .hertz)) Hz does not match polynomial nominal frequency \(nominal.value(in: .hertz)) Hz."
        case let .envelopeMismatch(reason):
            return "Envelope evaluation input mismatch: \(reason)"
        }
    }
}
