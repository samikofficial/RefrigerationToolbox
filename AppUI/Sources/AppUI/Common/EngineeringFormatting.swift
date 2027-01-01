import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine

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
        "\(formatNumber(value.value(in: .ampere), decimals: decimals, language: language)) \(language == .ru ? "А" : "A")"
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

    /// Formats typed core errors (`UnitError`, `ReportValidationError`, `PHDiagramSVGError`, `ThermoError`)
    /// in user-friendly Russian when `isRU == true`, preserving exact English `localizedDescription` otherwise.
    public static func localizedError(_ error: Error, isRU: Bool) -> String {
        guard isRU else { return error.localizedDescription }

        if let unitErr = error as? UnitError {
            switch unitErr {
            case .nonFiniteValue(let q):
                return "Неконечное значение (NaN или ∞) для параметра \(q)."
            case .nonPositiveAbsolutePressure(let pa):
                return "Абсолютное давление должно быть > 0 Па (абс.), получено \(formatNumber(pa, decimals: 1, language: .ru)) Па (абс.)."
            case .vacuumBelowAbsoluteZero(let gaugePa, let atmPa):
                return "Вакуум ниже абсолютного нуля: \(formatNumber(gaugePa, decimals: 1, language: .ru)) Па (изб.) при P_атм \(formatNumber(atmPa, decimals: 1, language: .ru)) Па (абс.)."
            case .mismatchedAtmosphericReference:
                return "Несовпадающие опорные атмосферные давления (P_атм)."
            case .belowAbsoluteZero(let k):
                return "Температура ниже абсолютного нуля (0 K): получено \(formatNumber(k, decimals: 2, language: .ru)) K."
            case .negativeQuantity(let q, let v):
                return "Отрицательное значение недопустимо для \(q): \(formatNumber(v, decimals: 3, language: .ru))."
            case .nonPositiveQuantity(let q, let v):
                return "Значение для \(q) должно быть строго > 0 (получено \(formatNumber(v, decimals: 3, language: .ru)))."
            case .outOfRange(let q, let v, let min, let max):
                return "Значение \(q) (\(formatNumber(v, decimals: 3, language: .ru))) вне допустимого диапазона [\(formatNumber(min, decimals: 3, language: .ru)) … \(formatNumber(max, decimals: 3, language: .ru))]."
            case .divisionByZero(let q):
                return "Деление на ноль при вычислении \(q)."
            case .unitMismatch(let exp, let act):
                return "Несовпадение единиц измерения: ожидалось \(exp), получено \(act)."
            }
        }

        if let reportErr = error as? ReportValidationError {
            switch reportErr {
            case .noSections:
                return "Невозможно сформировать отчёт: требуется хотя бы один рассчитанный раздел модуля (RV-04)."
            case .missingAssumptions(let exp, let act):
                return "Нарушение RV-01: в реестре допущений \(act) записей вместо \(exp)."
            case .missingDiagnostics(let exp, let act):
                return "Нарушение RV-02: в диагностике \(act) записей вместо \(exp)."
            case .missingSourceCitation(let sid):
                return "Отсутствует подтверждённый источник данных: \(sid)."
            case .missingSectionMarker(let mid):
                return "Отсутствует маркер раздела модуля \(mid.rawValue)."
            case .missingDraftWatermark:
                return "Для чернового отчёта (DRAFT) обязателен водяной знак (RV-05)."
            case .documentIntegrityMismatch(let expected, let actual):
                return "Нарушена контрольная сумма (SHA-256) отчёта: ожидалось \(expected.prefix(12))…, получено \(actual.prefix(12))…."
            case .runIntegrityMismatch(let sid):
                return "Нарушена целостность расчётного запуска в разделе \(sid)."
            case .finalReportViolatesInvariants(let reasons):
                return "Итоговый отчёт нарушает инварианты: \(reasons.joined(separator: "; "))."
            case .unsafeEmbeddedSVG(let detail):
                return "Небезопасный встроенный SVG отклонён: \(detail)."
            }
        }

        if let svgErr = error as? PHDiagramSVGError {
            switch svgErr {
            case .emptyDomeCurve:
                return "Купол насыщения lg p–h содержит недостаточно точек."
            case .invalidDimensions(let w, let h):
                return "Некорректный размер диаграммы SVG (\(w)×\(h)); минимум 240×180."
            case .refrigerantMismatch(let dome, let cycle):
                return "Несовпадение хладагентов на диаграмме lg p–h: купол \(dome.rawValue), цикл \(cycle.rawValue)."
            case .nonFiniteCoordinate(let detail):
                return "Неконечная координата при построении lg p–h: \(detail)."
            }
        }

        if let thermoErr = error as? ThermoError {
            switch thermoErr {
            case .outOfEOSBounds(let ref, let detail):
                return "Состояние \(ref.rawValue) вне границ уравнения состояния (EOS): \(detail)."
            case .criticalPointExceeded(let ref, _, _):
                return "Превышена критическая точка хладагента \(ref.rawValue)."
            case .belowTriplePoint(let ref, _, _):
                return "Состояние \(ref.rawValue) ниже тройной точки."
            case .invalidTwoPhasePair(let ref, let detail):
                return "Некорректная пара параметров для двухфазной области \(ref.rawValue): \(detail)."
            case .negativeGlideComputed:
                return "Вычислен отрицательный температурный глайд — некорректные данные насыщения."
            case .refrigerantMismatch(let exp, let act):
                return "Несовпадение хладагентов: ожидался \(exp.rawValue), получен \(act.rawValue)."
            case .invalidSolverConfiguration(let detail):
                return "Некорректная конфигурация термодинамического решателя: \(detail)."
            case .invalidCompressionPressureRatio(let suction, let discharge):
                return "Некорректная степень сжатия: P_нагн (\(pressureAbsolute(discharge, language: .ru, decimals: 2))) должно превышать P_вс (\(pressureAbsolute(suction, language: .ru, decimals: 2)))."
            case .negativeSuperheatOrSubcooling(let detail):
                return "Отрицательный перегрев или переохлаждение недопустим: \(detail)."
            case .midpointConvergenceFailed(let targetTemp, let iterations):
                return "Не удалось найти точку midpoint насыщения при \(formatNumber(targetTemp.value(in: .celsius), decimals: 2, language: .ru)) °C за \(iterations) итераций."
            case .missingTransportProperty(let ref, let prop, let detail):
                return "Отсутствует транспортное свойство «\(prop)» для \(ref.rawValue): \(detail)."
            case .unavailableBackend(let detail):
                return "Термодинамический бэкенд недоступен: \(detail)."
            case .bridgeError(let code, let msg):
                return "Ошибка термодинамического ядра (\(code)): \(msg)."
            case .unitError(let inner):
                return localizedError(inner, isRU: true)
            }
        }

        return error.localizedDescription
    }
}
