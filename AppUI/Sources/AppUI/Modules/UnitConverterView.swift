import CoreUnits
import Foundation
import ReportEngine
import SwiftUI

/// Pure thin field engineering unit converter backed 100% by `CoreUnits`.
/// Contains ZERO manual conversion constants and explicitly separates `bar(a)`/`bar(g)`
/// (bound to `env.unitPreferences.atmosphericReference`) as well as state `Temperature`
/// vs `TemperatureDelta` (`AGENTS.md` §2.3).
public struct UnitConverterView: View {
    private enum Category: String, CaseIterable, Identifiable {
        case pressure
        case temperature
        case temperatureDelta
        case thermalPower
        case massFlow
        case volumeFlow

        var id: String { rawValue }

        func label(isRU: Bool) -> String {
            switch self {
            case .pressure: return isRU ? "Давление" : "Pressure"
            case .temperature: return isRU ? "Темп." : "Temp"
            case .temperatureDelta: return "ΔT"
            case .thermalPower: return isRU ? "Мощн." : "Power"
            case .massFlow: return isRU ? "Масс." : "Mass"
            case .volumeFlow: return isRU ? "Объём" : "Volume"
            }
        }
    }

    private enum PressureInputUnit: String, CaseIterable, Identifiable {
        case barAbs = "bar(a)"
        case barGauge = "bar(g)"
        case kPaAbs = "kPa(a)"
        case psiAbs = "psi(a)"
        case psiGauge = "psi(g)"

        var id: String { rawValue }

        func label(isRU: Bool) -> String {
            guard isRU else { return rawValue }
            switch self {
            case .barAbs: return "бар (абс.)"
            case .barGauge: return "бар (изб.)"
            case .kPaAbs: return "кПа (абс.)"
            case .psiAbs: return "psi (абс.)"
            case .psiGauge: return "psi (изб.)"
            }
        }
    }

    @Environment(AppEnvironment.self) private var env
    @State private var category: Category = .pressure
    @State private var inputText: String = "1.0"

    @State private var pressureUnit: PressureInputUnit = .barAbs
    @State private var temperatureUnit: Temperature.Unit = .celsius
    @State private var deltaUnit: TemperatureDelta.Unit = .kelvinDelta
    @State private var thermalPowerUnit: ThermalPower.Unit = .kilowatt
    @State private var massFlowUnit: MassFlow.Unit = .kgPerHour
    @State private var volumeFlowUnit: VolumeFlow.Unit = .cubicMetersPerHour

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language
        let atm = env.unitPreferences.atmosphericReference

        Form {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Category.allCases) { item in
                            let isActive = category == item
                            Button {
                                AppHaptics.selection()
                                category = item
                            } label: {
                                Text(item.label(isRU: isRU))
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(isActive ? AppTheme.accent : AppTheme.pageBackground)
                                    .foregroundStyle(isActive ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            Section(isRU ? "Исходное значение" : "Input Value") {
                inputControls(isRU: isRU, atm: atm, lang: lang)
            }

            Section(isRU ? "Результат" : "Converted Values") {
                outputRows(isRU: isRU, atm: atm, lang: lang)
            }
        }
        .navigationTitle(isRU ? "Конвертер величин" : "Unit Converter")
        .toolbar {
            if let shareText = currentShareText(isRU: isRU, atm: atm, lang: lang) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareText) {
                        Label(isRU ? "Поделиться" : "Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func inputControls(isRU: Bool, atm: AtmosphericReference, lang: ReportLanguage) -> some View {
        switch category {
        case .pressure:
            Picker(isRU ? "Единица" : "Unit", selection: $pressureUnit) {
                ForEach(PressureInputUnit.allCases) { u in
                    Text(u.label(isRU: isRU)).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()
            HStack(spacing: 5) {
                Text(
                    isRU
                        ? "P_атм = \(EngineeringFormatting.pressureAbsolute(atm.pressure, language: lang, decimals: 5))"
                        : "P_atm = \(EngineeringFormatting.pressureAbsolute(atm.pressure, language: lang, decimals: 5))"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
            }

        case .temperature:
            Picker(isRU ? "Единица" : "Unit", selection: $temperatureUnit) {
                ForEach(Temperature.Unit.allCases, id: \.self) { u in
                    Text(u.symbol).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()

        case .temperatureDelta:
            Picker(isRU ? "Единица" : "Unit", selection: $deltaUnit) {
                ForEach(TemperatureDelta.Unit.allCases, id: \.self) { u in
                    Text(u.symbol).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()

        case .thermalPower:
            Picker(isRU ? "Единица" : "Unit", selection: $thermalPowerUnit) {
                ForEach(ThermalPower.Unit.allCases, id: \.self) { u in
                    Text(u.symbol).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()

        case .massFlow:
            Picker(isRU ? "Единица" : "Unit", selection: $massFlowUnit) {
                ForEach(MassFlow.Unit.allCases, id: \.self) { u in
                    Text(u.symbol).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()

        case .volumeFlow:
            Picker(isRU ? "Единица" : "Unit", selection: $volumeFlowUnit) {
                ForEach(VolumeFlow.Unit.allCases, id: \.self) { u in
                    Text(u.symbol).tag(u)
                }
            }
            TextField(isRU ? "Значение" : "Value", text: $inputText)
                .keyboardType(.numbersAndPunctuation)
                .monospacedDigit()
        }
    }

    @ViewBuilder
    private func outputRows(isRU: Bool, atm: AtmosphericReference, lang: ReportLanguage) -> some View {
        if let raw = parseFinite(inputText) {
            switch category {
            case .pressure:
                pressureOutput(raw: raw, atm: atm, lang: lang, isRU: isRU)
            case .temperature:
                temperatureOutput(raw: raw, lang: lang, isRU: isRU)
            case .temperatureDelta:
                deltaOutput(raw: raw, lang: lang, isRU: isRU)
            case .thermalPower:
                thermalPowerOutput(raw: raw, lang: lang, isRU: isRU)
            case .massFlow:
                massFlowOutput(raw: raw, lang: lang, isRU: isRU)
            case .volumeFlow:
                volumeFlowOutput(raw: raw, lang: lang, isRU: isRU)
            }
        } else {
            Label(
                isRU ? "Введите конечное число" : "Enter a finite number",
                systemImage: "exclamationmark.triangle"
            )
            .font(.subheadline)
            .foregroundStyle(AppTheme.statusWarning)
        }
    }

    @ViewBuilder
    private func pressureOutput(raw: Double, atm: AtmosphericReference, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted: Result<AbsolutePressure, Error> = {
            do {
                switch pressureUnit {
                case .barAbs:
                    return .success(try AbsolutePressure(value: raw, unit: .bar))
                case .kPaAbs:
                    return .success(try AbsolutePressure(value: raw, unit: .kilopascal))
                case .psiAbs:
                    return .success(try AbsolutePressure(value: raw, unit: .psi))
                case .barGauge:
                    return .success(try GaugePressure(value: raw, unit: .bar, reference: atm).absolute)
                case .psiGauge:
                    return .success(try GaugePressure(value: raw, unit: .psi, reference: atm).absolute)
                }
            } catch {
                return .failure(error)
            }
        }()

        switch converted {
        case .success(let absP):
            let gaugeP = absP.gauge(relativeTo: atm)
            valueRow(isRU ? "бар (абс.)" : "bar(a)", EngineeringFormatting.formatNumber(absP.value(in: .bar), decimals: 4, language: lang))
            valueRow(isRU ? "бар (изб.)" : "bar(g)", EngineeringFormatting.formatNumber(gaugeP.value(in: .bar), decimals: 4, language: lang))
            valueRow(isRU ? "кПа (абс.)" : "kPa(a)", EngineeringFormatting.formatNumber(absP.value(in: .kilopascal), decimals: 2, language: lang))
            valueRow(isRU ? "psi (абс.)" : "psi(a)", EngineeringFormatting.formatNumber(absP.value(in: .psi), decimals: 3, language: lang))
            valueRow(isRU ? "psi (изб.)" : "psi(g)", EngineeringFormatting.formatNumber(gaugeP.value(in: .psi), decimals: 3, language: lang))
        case .failure(let error):
            Label(
                EngineeringFormatting.localizedError(error, isRU: isRU),
                systemImage: "xmark.octagon.fill"
            )
            .font(.caption)
            .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    @ViewBuilder
    private func temperatureOutput(raw: Double, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted = Result { try Temperature(value: raw, unit: temperatureUnit) }
        switch converted {
        case .success(let temp):
            valueRow("°C", EngineeringFormatting.formatNumber(temp.value(in: .celsius), decimals: 2, language: lang))
            valueRow("K", EngineeringFormatting.formatNumber(temp.value(in: .kelvin), decimals: 2, language: lang))
            valueRow("°F", EngineeringFormatting.formatNumber(temp.value(in: .fahrenheit), decimals: 2, language: lang))
        case .failure(let error):
            Label(
                EngineeringFormatting.localizedError(error, isRU: isRU),
                systemImage: "xmark.octagon.fill"
            )
            .font(.caption)
            .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    @ViewBuilder
    private func deltaOutput(raw: Double, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted = Result { try TemperatureDelta(value: raw, unit: deltaUnit) }
        switch converted {
        case .success(let delta):
            valueRow(isRU ? "К" : "ΔK", EngineeringFormatting.formatNumber(delta.value(in: .kelvinDelta), decimals: 3, language: lang))
            valueRow(isRU ? "°C (разн.)" : "Δ°C", EngineeringFormatting.formatNumber(delta.value(in: .celsiusDelta), decimals: 3, language: lang))
            valueRow(isRU ? "°F (разн.)" : "Δ°F", EngineeringFormatting.formatNumber(delta.value(in: .fahrenheitDelta), decimals: 3, language: lang))
        case .failure(let error):
            Label(EngineeringFormatting.localizedError(error, isRU: isRU), systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    @ViewBuilder
    private func thermalPowerOutput(raw: Double, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted = Result { try ThermalPower(value: raw, unit: thermalPowerUnit) }
        switch converted {
        case .success(let power):
            valueRow(isRU ? "Вт" : "W", EngineeringFormatting.formatNumber(power.value(in: .watt), decimals: 1, language: lang))
            valueRow(isRU ? "кВт" : "kW", EngineeringFormatting.formatNumber(power.value(in: .kilowatt), decimals: 4, language: lang))
            valueRow(isRU ? "МВт" : "MW", EngineeringFormatting.formatNumber(power.value(in: .megawatt), decimals: 6, language: lang))
            valueRow(isRU ? "ккал/ч" : "kcal/h", EngineeringFormatting.formatNumber(power.value(in: .kcalPerHour), decimals: 1, language: lang))
            valueRow("TR", EngineeringFormatting.formatNumber(power.value(in: .tonOfRefrigeration), decimals: 4, language: lang))
        case .failure(let error):
            Label(EngineeringFormatting.localizedError(error, isRU: isRU), systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    @ViewBuilder
    private func massFlowOutput(raw: Double, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted = Result { try MassFlow(value: raw, unit: massFlowUnit) }
        switch converted {
        case .success(let flow):
            valueRow(isRU ? "кг/с" : "kg/s", EngineeringFormatting.formatNumber(flow.value(in: .kgPerSecond), decimals: 5, language: lang))
            valueRow(isRU ? "кг/ч" : "kg/h", EngineeringFormatting.formatNumber(flow.value(in: .kgPerHour), decimals: 2, language: lang))
            valueRow("lb/h", EngineeringFormatting.formatNumber(flow.value(in: .lbPerHour), decimals: 2, language: lang))
        case .failure(let error):
            Label(EngineeringFormatting.localizedError(error, isRU: isRU), systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    @ViewBuilder
    private func volumeFlowOutput(raw: Double, lang: ReportLanguage, isRU: Bool) -> some View {
        let converted = Result { try VolumeFlow(value: raw, unit: volumeFlowUnit) }
        switch converted {
        case .success(let flow):
            valueRow(isRU ? "м³/с" : "m³/s", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerSecond), decimals: 6, language: lang))
            valueRow(isRU ? "м³/ч" : "m³/h", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerHour), decimals: 3, language: lang))
            valueRow(isRU ? "л/мин" : "L/min", EngineeringFormatting.formatNumber(flow.value(in: .litersPerMinute), decimals: 2, language: lang))
            valueRow("ft³/min", EngineeringFormatting.formatNumber(flow.value(in: .cfm), decimals: 3, language: lang))
        case .failure(let error):
            Label(EngineeringFormatting.localizedError(error, isRU: isRU), systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(AppTheme.statusBlocked)
        }
    }

    private func valueRow(_ unit: String, _ value: String) -> some View {
        HStack {
            Text(unit)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit().weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    public static func formatShareText(
        categoryTitle: String,
        inputSummary: String,
        rows: [(unit: String, value: String)],
        referenceNote: String? = nil,
        isRU: Bool
    ) -> String {
        var lines: [String] = [
            "Refrigeration Toolbox — \(isRU ? "Конвертер величин" : "Unit Converter")",
            "\(categoryTitle): \(inputSummary)"
        ]
        if let note = referenceNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            lines.append(note)
        }
        lines.append("")
        for row in rows {
            lines.append("• \(row.unit): \(row.value)")
        }
        return lines.joined(separator: "\n")
    }

    private func currentShareText(isRU: Bool, atm: AtmosphericReference, lang: ReportLanguage) -> String? {
        guard let raw = parseFinite(inputText) else { return nil }
        let formattedInput = EngineeringFormatting.formatNumber(raw, decimals: 3, language: lang)
        let title = category.label(isRU: isRU)

        switch category {
        case .pressure:
            let absP: AbsolutePressure
            do {
                switch pressureUnit {
                case .barAbs:
                    absP = try AbsolutePressure(value: raw, unit: .bar)
                case .kPaAbs:
                    absP = try AbsolutePressure(value: raw, unit: .kilopascal)
                case .psiAbs:
                    absP = try AbsolutePressure(value: raw, unit: .psi)
                case .barGauge:
                    absP = try GaugePressure(value: raw, unit: .bar, reference: atm).absolute
                case .psiGauge:
                    absP = try GaugePressure(value: raw, unit: .psi, reference: atm).absolute
                }
            } catch {
                return nil
            }
            let gaugeP = absP.gauge(relativeTo: atm)
            let rows: [(unit: String, value: String)] = [
                (isRU ? "бар (абс.)" : "bar(a)", EngineeringFormatting.formatNumber(absP.value(in: .bar), decimals: 4, language: lang)),
                (isRU ? "бар (изб.)" : "bar(g)", EngineeringFormatting.formatNumber(gaugeP.value(in: .bar), decimals: 4, language: lang)),
                (isRU ? "кПа (абс.)" : "kPa(a)", EngineeringFormatting.formatNumber(absP.value(in: .kilopascal), decimals: 2, language: lang)),
                (isRU ? "psi (абс.)" : "psi(a)", EngineeringFormatting.formatNumber(absP.value(in: .psi), decimals: 3, language: lang)),
                (isRU ? "psi (изб.)" : "psi(g)", EngineeringFormatting.formatNumber(gaugeP.value(in: .psi), decimals: 3, language: lang))
            ]
            let refNote = isRU
                ? "P_атм = \(EngineeringFormatting.pressureAbsolute(atm.pressure, language: lang, decimals: 5))"
                : "P_atm = \(EngineeringFormatting.pressureAbsolute(atm.pressure, language: lang, decimals: 5))"
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(pressureUnit.label(isRU: isRU))",
                rows: rows,
                referenceNote: refNote,
                isRU: isRU
            )

        case .temperature:
            guard let temp = try? Temperature(value: raw, unit: temperatureUnit) else { return nil }
            let rows: [(unit: String, value: String)] = [
                ("°C", EngineeringFormatting.formatNumber(temp.value(in: .celsius), decimals: 2, language: lang)),
                ("K", EngineeringFormatting.formatNumber(temp.value(in: .kelvin), decimals: 2, language: lang)),
                ("°F", EngineeringFormatting.formatNumber(temp.value(in: .fahrenheit), decimals: 2, language: lang))
            ]
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(temperatureUnit.symbol)",
                rows: rows,
                referenceNote: nil,
                isRU: isRU
            )

        case .temperatureDelta:
            guard let delta = try? TemperatureDelta(value: raw, unit: deltaUnit) else { return nil }
            let rows: [(unit: String, value: String)] = [
                (isRU ? "К" : "ΔK", EngineeringFormatting.formatNumber(delta.value(in: .kelvinDelta), decimals: 3, language: lang)),
                (isRU ? "°C (разн.)" : "Δ°C", EngineeringFormatting.formatNumber(delta.value(in: .celsiusDelta), decimals: 3, language: lang)),
                (isRU ? "°F (разн.)" : "Δ°F", EngineeringFormatting.formatNumber(delta.value(in: .fahrenheitDelta), decimals: 3, language: lang))
            ]
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(deltaUnit.symbol)",
                rows: rows,
                referenceNote: nil,
                isRU: isRU
            )

        case .thermalPower:
            guard let power = try? ThermalPower(value: raw, unit: thermalPowerUnit) else { return nil }
            let rows: [(unit: String, value: String)] = [
                (isRU ? "Вт" : "W", EngineeringFormatting.formatNumber(power.value(in: .watt), decimals: 1, language: lang)),
                (isRU ? "кВт" : "kW", EngineeringFormatting.formatNumber(power.value(in: .kilowatt), decimals: 4, language: lang)),
                (isRU ? "МВт" : "MW", EngineeringFormatting.formatNumber(power.value(in: .megawatt), decimals: 6, language: lang)),
                (isRU ? "ккал/ч" : "kcal/h", EngineeringFormatting.formatNumber(power.value(in: .kcalPerHour), decimals: 1, language: lang)),
                ("TR", EngineeringFormatting.formatNumber(power.value(in: .tonOfRefrigeration), decimals: 4, language: lang))
            ]
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(thermalPowerUnit.symbol)",
                rows: rows,
                referenceNote: nil,
                isRU: isRU
            )

        case .massFlow:
            guard let flow = try? MassFlow(value: raw, unit: massFlowUnit) else { return nil }
            let rows: [(unit: String, value: String)] = [
                (isRU ? "кг/с" : "kg/s", EngineeringFormatting.formatNumber(flow.value(in: .kgPerSecond), decimals: 5, language: lang)),
                (isRU ? "кг/ч" : "kg/h", EngineeringFormatting.formatNumber(flow.value(in: .kgPerHour), decimals: 2, language: lang)),
                ("lb/h", EngineeringFormatting.formatNumber(flow.value(in: .lbPerHour), decimals: 2, language: lang))
            ]
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(massFlowUnit.symbol)",
                rows: rows,
                referenceNote: nil,
                isRU: isRU
            )

        case .volumeFlow:
            guard let flow = try? VolumeFlow(value: raw, unit: volumeFlowUnit) else { return nil }
            let rows: [(unit: String, value: String)] = [
                (isRU ? "м³/с" : "m³/s", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerSecond), decimals: 6, language: lang)),
                (isRU ? "м³/ч" : "m³/h", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerHour), decimals: 3, language: lang)),
                (isRU ? "л/мин" : "L/min", EngineeringFormatting.formatNumber(flow.value(in: .litersPerMinute), decimals: 2, language: lang)),
                ("ft³/min", EngineeringFormatting.formatNumber(flow.value(in: .cfm), decimals: 3, language: lang))
            ]
            return Self.formatShareText(
                categoryTitle: title,
                inputSummary: "\(formattedInput) \(volumeFlowUnit.symbol)",
                rows: rows,
                referenceNote: nil,
                isRU: isRU
            )
        }
    }

    private func parseFinite(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }
}
