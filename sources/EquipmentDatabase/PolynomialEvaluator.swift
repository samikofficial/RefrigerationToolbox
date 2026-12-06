import CoreUnits
import Foundation

public enum PolynomialEvaluationOutput: Sendable, Hashable, Codable {
    case coolingCapacity(ThermalPower)
    case powerInput(ElectricalPower)
    case current(ElectricCurrent)
    case massFlow(MassFlow)
}

/// Evaluates 10-coefficient EN 12900 / AHRI 540 compressor polynomials with strict bounds enforcement.
/// Zero extrapolation is permitted (AGENTS.md §2.5).
public enum PolynomialEvaluator {
    private static let btuITPerHourToWatts: Double = 1_055.05585262 / 3_600.0

    public static func evaluate(
        _ polynomial: PolynomialRecord,
        tEvap: Temperature,
        tCond: Temperature,
        frequency: Frequency? = nil
    ) throws -> PolynomialEvaluationOutput {
        if let requestedFrequency = frequency, requestedFrequency != polynomial.nominalFrequency {
            throw EquipmentDatabaseError.unsupportedFrequency(
                requested: requestedFrequency,
                nominal: polynomial.nominalFrequency
            )
        }

        guard tEvap >= polynomial.tEvapMin,
              tEvap <= polynomial.tEvapMax,
              tCond >= polynomial.tCondMin,
              tCond <= polynomial.tCondMax else {
            throw EquipmentDatabaseError.outOfPolynomialBounds(
                tEvap: tEvap,
                tCond: tCond,
                minEvap: polynomial.tEvapMin,
                maxEvap: polynomial.tEvapMax,
                minCond: polynomial.tCondMin,
                maxCond: polynomial.tCondMax
            )
        }

        let tempUnit = polynomial.polyTempUnit.temperatureUnit
        let to = tEvap.value(in: tempUnit)
        let tc = tCond.value(in: tempUnit)
        let c = polynomial.coefficients

        let to2 = to * to
        let tc2 = tc * tc
        let y = c.c1
            + c.c2 * to
            + c.c3 * tc
            + c.c4 * to2
            + c.c5 * to * tc
            + c.c6 * tc2
            + c.c7 * to2 * to
            + c.c8 * to2 * tc
            + c.c9 * to * tc2
            + c.c10 * tc2 * tc

        guard y.isFinite else {
            throw EquipmentDatabaseError.nonFinitePolynomialResult
        }
        if polynomial.metricType == .coolingCapacity && y < 0.0 {
            throw EquipmentDatabaseError.invalidRecord("Evaluated coolingCapacity must be >= 0 (got \(y)).")
        }

        switch (polynomial.metricType, polynomial.polyOutputUnit) {
        case (.coolingCapacity, .watt):
            return .coolingCapacity(try ThermalPower(value: y, unit: .watt))
        case (.coolingCapacity, .kilowatt):
            return .coolingCapacity(try ThermalPower(value: y, unit: .kilowatt))
        case (.coolingCapacity, .btuPerHour):
            return .coolingCapacity(try ThermalPower(value: y * btuITPerHourToWatts, unit: .watt))
        case (.powerInput, .watt):
            return .powerInput(try ElectricalPower(value: y, unit: .watt))
        case (.powerInput, .kilowatt):
            return .powerInput(try ElectricalPower(value: y, unit: .kilowatt))
        case (.current, .ampere):
            return .current(try ElectricCurrent(value: y, unit: .ampere))
        case (.massFlow, .kgPerHour):
            return .massFlow(try MassFlow(value: y, unit: .kgPerHour))
        case (.massFlow, .lbPerHour):
            return .massFlow(try MassFlow(value: y, unit: .lbPerHour))
        default:
            throw EquipmentDatabaseError.incompatiblePolynomialUnit(
                metric: polynomial.metricType,
                outputUnit: polynomial.polyOutputUnit
            )
        }
    }
}
