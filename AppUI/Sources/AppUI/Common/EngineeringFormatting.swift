import CoreUnits
import Foundation
import ReportEngine

/// Strictly typed RU/EN display formatters over `CoreUnits` for `AppUI`.
/// Guarantees explicit unit/scale suffixes (`bar(a)` vs `bar(g)`, `kW (th)` vs `kW (mech)` vs `kW (el)`)
/// so users never confuse pressure scales or thermal/shaft/electrical power (`AGENTS.md` §2.3).
public enum EngineeringFormatting {

    public static func formatNumber(_ value: Double, decimals: Int, language: ReportLanguage) -> String {
        let formatted = String(format: "%.\(decimals)f", locale: Locale(identifier: "en_US_POSIX"), value)
        return language == .ru ? formatted.replacingOccurrences(of: ".", with: ",") : formatted
    }

    public static func pressure(
        _ value: Pressure,
        preferredScale: PressureDisplayScale,
        atmosphericReference: AtmosphericReference,
        language: ReportLanguage = .ru,
        decimals: Int = 3
    ) -> String {
        switch preferredScale {
        case .absoluteBar:
            let absP = value.asAbsolute
            return "\(formatNumber(absP.value(in: .bar), decimals: decimals, language: language)) \(language == .ru ? "бар(а)" : "bar(a)")"
        case .gaugeBar:
            let gaugeP = value.asGauge(relativeTo: atmosphericReference)
            return "\(formatNumber(gaugeP.value(in: .bar), decimals: decimals, language: language)) \(language == .ru ? "бар(и)" : "bar(g)")"
        }
    }

    public static func pressureAbsolute(_ value: AbsolutePressure, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        "\(formatNumber(value.value(in: .bar), decimals: decimals, language: language)) \(language == .ru ? "бар(а)" : "bar(a)")"
    }

    public static func pressureGauge(_ value: GaugePressure, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        "\(formatNumber(value.value(in: .bar), decimals: decimals, language: language)) \(language == .ru ? "бар(и)" : "bar(g)")"
    }

    public static func temperature(
        _ value: Temperature,
        unit: TemperatureDisplayUnit = .celsius,
        language: ReportLanguage = .ru,
        decimals: Int = 2
    ) -> String {
        switch unit {
        case .celsius:
            return "\(formatNumber(value.value(in: .celsius), decimals: decimals, language: language)) °C"
        case .kelvin:
            return "\(formatNumber(value.value(in: .kelvin), decimals: decimals, language: language)) K"
        case .fahrenheit:
            return "\(formatNumber(value.value(in: .fahrenheit), decimals: decimals, language: language)) °F"
        }
    }

    public static func temperatureDelta(_ value: TemperatureDelta, language: ReportLanguage = .ru, decimals: Int = 2) -> String {
        "\(formatNumber(value.value(in: .kelvinDelta), decimals: decimals, language: language)) ΔK"
    }

    public static func thermalPower(_ value: ThermalPower, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        "\(formatNumber(value.value(in: .kilowatt), decimals: decimals, language: language)) \(language == .ru ? "кВт (тепл.)" : "kW (th)")"
    }

    public static func mechanicalPower(_ value: MechanicalPower, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        "\(formatNumber(value.value(in: .kilowatt), decimals: decimals, language: language)) \(language == .ru ? "кВт (вал)" : "kW (mech)")"
    }

    public static func electricalPower(_ value: ElectricalPower, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        "\(formatNumber(value.value(in: .kilowatt), decimals: decimals, language: language)) \(language == .ru ? "кВт (эл.)" : "kW (el)")"
    }

    public static func massFlow(_ value: MassFlow, language: ReportLanguage = .ru, decimals: Int = 2) -> String {
        "\(formatNumber(value.value(in: .kgPerHour), decimals: decimals, language: language)) \(language == .ru ? "кг/ч" : "kg/h")"
    }

    public static func volumeFlow(_ value: VolumeFlow, language: ReportLanguage = .ru, decimals: Int = 2) -> String {
        "\(formatNumber(value.value(in: .cubicMetersPerHour), decimals: decimals, language: language)) \(language == .ru ? "м³/ч" : "m³/h")"
    }

    public static func electricCurrent(_ value: ElectricCurrent, language: ReportLanguage = .ru, decimals: Int = 2) -> String {
        "\(formatNumber(value.value(in: .ampere), decimals: decimals, language: language)) A"
    }

    public static func angle(_ value: Angle, language: ReportLanguage = .ru, decimals: Int = 1) -> String {
        "\(formatNumber(value.value(in: .degree), decimals: decimals, language: language)) °"
    }

    public static func cop(_ value: COP, language: ReportLanguage = .ru, decimals: Int = 3) -> String {
        formatNumber(value.rawValue, decimals: decimals, language: language)
    }

    public static func percentage(_ value: Percentage, language: ReportLanguage = .ru, decimals: Int = 1) -> String {
        "\(formatNumber(value.percent, decimals: decimals, language: language)) %"
    }
}
