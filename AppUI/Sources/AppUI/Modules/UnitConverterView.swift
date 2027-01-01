import CoreUnits
import Foundation
import ReportEngine
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
    #if canImport(UIKit)
    @State private var copiedUnit: String? = nil
    @State private var copyResetTask: Task<Void, Never>? = nil
    #endif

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
                            .accessibilityAddTraits(isActive ? .isSelected : [])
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
        .scrollDismissesKeyboard(.interactively)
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
            switch convertedPayload(raw: raw, isRU: isRU, atm: atm, lang: lang) {
            case .success(let payload):
                ForEach(payload.rows, id: \.unit) { row in
                    valueRow(row.unit, row.value, isRU: isRU)
                }
            case .failure(let error):
                Label(
                    EngineeringFormatting.localizedError(error, isRU: isRU),
                    systemImage: "xmark.octagon.fill"
                )
                .font(.caption)
                .foregroundStyle(AppTheme.statusBlocked)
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

    private struct ConvertedPayload {
        let inputSummary: String
        let rows: [(unit: String, value: String)]
        let referenceNote: String?
    }

    private func convertedPayload(
        raw: Double,
        isRU: Bool,
        atm: AtmosphericReference,
        lang: ReportLanguage
    ) -> Result<ConvertedPayload, Error> {
        let formattedInput = EngineeringFormatting.formatNumber(raw, decimals: 3, language: lang)
        do {
            switch category {
            case .pressure:
                let absP: AbsolutePressure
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
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(pressureUnit.label(isRU: isRU))",
                    rows: rows,
                    referenceNote: refNote
                ))

            case .temperature:
                let temp = try Temperature(value: raw, unit: temperatureUnit)
                let rows: [(unit: String, value: String)] = [
                    ("°C", EngineeringFormatting.formatNumber(temp.value(in: .celsius), decimals: 2, language: lang)),
                    ("K", EngineeringFormatting.formatNumber(temp.value(in: .kelvin), decimals: 2, language: lang)),
                    ("°F", EngineeringFormatting.formatNumber(temp.value(in: .fahrenheit), decimals: 2, language: lang))
                ]
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(temperatureUnit.symbol)",
                    rows: rows,
                    referenceNote: nil
                ))

            case .temperatureDelta:
                let delta = try TemperatureDelta(value: raw, unit: deltaUnit)
                let rows: [(unit: String, value: String)] = [
                    (isRU ? "К" : "ΔK", EngineeringFormatting.formatNumber(delta.value(in: .kelvinDelta), decimals: 3, language: lang)),
                    (isRU ? "°C (разн.)" : "Δ°C", EngineeringFormatting.formatNumber(delta.value(in: .celsiusDelta), decimals: 3, language: lang)),
                    (isRU ? "°F (разн.)" : "Δ°F", EngineeringFormatting.formatNumber(delta.value(in: .fahrenheitDelta), decimals: 3, language: lang))
                ]
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(deltaUnit.symbol)",
                    rows: rows,
                    referenceNote: nil
                ))

            case .thermalPower:
                let power = try ThermalPower(value: raw, unit: thermalPowerUnit)
                let rows: [(unit: String, value: String)] = [
                    (isRU ? "Вт" : "W", EngineeringFormatting.formatNumber(power.value(in: .watt), decimals: 1, language: lang)),
                    (isRU ? "кВт" : "kW", EngineeringFormatting.formatNumber(power.value(in: .kilowatt), decimals: 4, language: lang)),
                    (isRU ? "МВт" : "MW", EngineeringFormatting.formatNumber(power.value(in: .megawatt), decimals: 6, language: lang)),
                    (isRU ? "ккал/ч" : "kcal/h", EngineeringFormatting.formatNumber(power.value(in: .kcalPerHour), decimals: 1, language: lang)),
                    ("TR", EngineeringFormatting.formatNumber(power.value(in: .tonOfRefrigeration), decimals: 4, language: lang))
                ]
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(thermalPowerUnit.symbol)",
                    rows: rows,
                    referenceNote: nil
                ))

            case .massFlow:
                let flow = try MassFlow(value: raw, unit: massFlowUnit)
                let rows: [(unit: String, value: String)] = [
                    (isRU ? "кг/с" : "kg/s", EngineeringFormatting.formatNumber(flow.value(in: .kgPerSecond), decimals: 5, language: lang)),
                    (isRU ? "кг/ч" : "kg/h", EngineeringFormatting.formatNumber(flow.value(in: .kgPerHour), decimals: 2, language: lang)),
                    ("lb/h", EngineeringFormatting.formatNumber(flow.value(in: .lbPerHour), decimals: 2, language: lang))
                ]
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(massFlowUnit.symbol)",
                    rows: rows,
                    referenceNote: nil
                ))

            case .volumeFlow:
                let flow = try VolumeFlow(value: raw, unit: volumeFlowUnit)
                let rows: [(unit: String, value: String)] = [
                    (isRU ? "м³/с" : "m³/s", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerSecond), decimals: 6, language: lang)),
                    (isRU ? "м³/ч" : "m³/h", EngineeringFormatting.formatNumber(flow.value(in: .cubicMetersPerHour), decimals: 3, language: lang)),
                    (isRU ? "л/мин" : "L/min", EngineeringFormatting.formatNumber(flow.value(in: .litersPerMinute), decimals: 2, language: lang)),
                    ("ft³/min", EngineeringFormatting.formatNumber(flow.value(in: .cfm), decimals: 3, language: lang))
                ]
                return .success(ConvertedPayload(
                    inputSummary: "\(formattedInput) \(volumeFlowUnit.symbol)",
                    rows: rows,
                    referenceNote: nil
                ))
            }
        } catch {
            return .failure(error)
        }
    }

    private func valueRow(_ unit: String, _ value: String, isRU: Bool) -> some View {
        #if canImport(UIKit)
        let isCopied = (copiedUnit == unit)
        return Button {
            UIPasteboard.general.string = "\(value) \(unit)"
            AppHaptics.selection()
            copiedUnit = unit
            copyResetTask?.cancel()
            copyResetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled, copiedUnit == unit else { return }
                copiedUnit = nil
            }
        } label: {
            HStack {
                Text(unit)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(value)
                    .font(.body.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.primary)
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.caption)
                    .foregroundStyle(isCopied ? AnyShapeStyle(AppTheme.statusValid) : AnyShapeStyle(.tertiary))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isCopied
                ? (isRU ? "Скопировано \(value) \(unit)" : "Copied \(value) \(unit)")
                : "\(value) \(unit)"
        )
        .accessibilityHint(isRU ? "Нажмите, чтобы скопировать значение" : "Tap to copy value")
        #else
        return HStack {
            Text(unit)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit().weight(.semibold))
                .foregroundStyle(.primary)
        }
        #endif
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
        guard let raw = parseFinite(inputText),
              case .success(let payload) = convertedPayload(raw: raw, isRU: isRU, atm: atm, lang: lang) else {
            return nil
        }
        return Self.formatShareText(
            categoryTitle: category.label(isRU: isRU),
            inputSummary: payload.inputSummary,
            rows: payload.rows,
            referenceNote: payload.referenceNote,
            isRU: isRU
        )
    }

    private func parseFinite(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }
}
