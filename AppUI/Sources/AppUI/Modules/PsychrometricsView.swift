import CalculationCore
import CoreUnits
import Foundation
import Observation
import ReportEngine
import SwiftUI

/// `@MainActor @Observable` coordinator for moist-air psychrometrics (`ASHRAE Fundamentals Ch. 1`).
/// Captures a `Sendable` snapshot on `@MainActor`, runs `PsychrometricsCalculator` on `Task.detached`,
/// and enforces strict `.blocked` zero-number guards (zero engineering formulas in UI).
@MainActor
@Observable
public final class PsychrometricsViewModel {
    public var dryBulbTempText: String = "20.0"
    public var relativeHumidityText: String = "50.0"
    public var surfaceTempEnabled: Bool = false
    public var surfaceTempText: String = "8.0"

    public var isRunning: Bool = false
    public var result: CalculationResult<PsychrometricsOutput>?
    public var errorMessage: String?

    public init() {}

    private struct Snapshot: Sendable {
        let dryBulbTempText: String
        let relativeHumidityText: String
        let surfaceTempEnabled: Bool
        let surfaceTempText: String
        let atmosphericReference: AtmosphericReference
    }

    private nonisolated static func parseFinite(_ text: String, label: String) throws -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: label)
        }
        return value
    }

    public func calculate(env: AppEnvironment) {
        errorMessage = nil
        result = nil
        let isRU = env.unitPreferences.isRU

        let snapshot = Snapshot(
            dryBulbTempText: dryBulbTempText,
            relativeHumidityText: relativeHumidityText,
            surfaceTempEnabled: surfaceTempEnabled,
            surfaceTempText: surfaceTempText,
            atmosphericReference: env.unitPreferences.atmosphericReference
        )

        isRunning = true
        Task { [weak self] in
            guard let self else { return }
            let outcome: Result<CalculationResult<PsychrometricsOutput>, Error> = await Task.detached(priority: .userInitiated) {
                let tDry = try Temperature.celsius(Self.parseFinite(snapshot.dryBulbTempText, label: "Dry-bulb T (°C)"))
                let rh = try Percentage(percent: Self.parseFinite(snapshot.relativeHumidityText, label: "RH (%)"))
                let surface: Temperature? = snapshot.surfaceTempEnabled
                    ? try Temperature.celsius(Self.parseFinite(snapshot.surfaceTempText, label: "Surface T (°C)"))
                    : nil

                let input = PsychrometricsInput(
                    mode: .detailed,
                    dryBulbTemp: tDry,
                    relativeHumidity: rh,
                    atmosphericReference: snapshot.atmosphericReference,
                    surfaceTemp: surface
                )
                return PsychrometricsCalculator().calculate(input: input)
            }.result

            self.isRunning = false
            switch outcome {
            case .success(let res):
                self.result = res
            case .failure(let err):
                self.errorMessage = EngineeringFormatting.localizedError(err, isRU: isRU)
            }
        }
    }
}

/// Moist-air psychrometrics screen powered by `PsychrometricsCalculator` (ASHRAE Ch. 1).
/// Strict SwiftUI `@ViewBuilder` compliance (zero `do/catch` in `@ViewBuilder`).
public struct PsychrometricsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var vm = PsychrometricsViewModel()
    @State private var showTraceSheet: Bool = false

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language
        let atm = env.unitPreferences.atmosphericReference

        Form {
            Section(isRU ? "Параметры влажного воздуха" : "Moist Air Parameters") {
                NumericQuantityField(label: isRU ? "Сухой термометр (T_db)" : "Dry-Bulb Temp (T_db)", unit: "°C", text: $vm.dryBulbTempText)
                NumericQuantityField(label: isRU ? "Отн. влажность (RH)" : "Relative Humidity (RH)", unit: "%", text: $vm.relativeHumidityText)
                LabeledContent {
                    Text(EngineeringFormatting.pressureAbsolute(atm.pressure, language: lang, decimals: 5))
                } label: {
                    HStack(spacing: 5) {
                        Text(isRU ? "Атм. давление (P_атм)" : "Atmospheric Ref (P_atm)")
                        HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Toggle(isRU ? "Проверить температуру поверхности" : "Check Surface Temperature", isOn: $vm.surfaceTempEnabled)
                if vm.surfaceTempEnabled {
                    NumericQuantityField(label: isRU ? "Т поверхности (T_surf)" : "Surface Temp (T_surf)", unit: "°C", text: $vm.surfaceTempText)
                }

                Button {
                    vm.calculate(env: env)
                } label: {
                    HStack {
                        Spacer()
                        if vm.isRunning { ProgressView().padding(.trailing, 6) }
                        Text(isRU ? "Рассчитать влажный воздух" : "Calculate Psychrometrics")
                            .font(.headline)
                        Spacer()
                    }
                }
                .disabled(vm.isRunning)
            }

            if let errorMessage = vm.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.statusBlocked)
                }
            }

            if let res = vm.result {
                Section(isRU ? "Статус и диагностика" : "Status & Diagnostics") {
                    HStack {
                        Label(
                            res.status.rawValue.uppercased(),
                            systemImage: res.status == .blocked ? "xmark.octagon.fill" : (res.status == .warning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        )
                        .foregroundStyle(AppTheme.color(for: res.status))
                        .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button(isRU ? "Источники" : "Sources") {
                            showTraceSheet = true
                        }
                        .font(.caption.weight(.semibold))
                    }

                    ForEach(res.blockers.indices, id: \.self) { idx in
                        Text("[\(res.blockers[idx].code)] \(res.blockers[idx].message)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusBlocked)
                    }

                    ForEach(res.warnings.indices, id: \.self) { idx in
                        Text("[\(res.warnings[idx].code)] \(res.warnings[idx].message)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusWarning)
                    }
                }

                // ZERO-NUMBER GUARD: suppress computed values when blocked or output == nil
                if res.status != .blocked, let output = res.output {
                    Section(isRU ? "Свойства воздуха (ASHRAE Ch. 1)" : "Air Properties (ASHRAE Ch. 1)") {
                        metricRow(
                            label: isRU ? "Точка росы (T_dew)" : "Dew Point (T_dew)",
                            value: EngineeringFormatting.temperature(output.dewPointTemp, language: lang)
                        )
                        metricRow(
                            label: isRU ? "Мокрый термометр (T_wb)" : "Wet-Bulb Temp (T_wb)",
                            value: EngineeringFormatting.temperature(output.wetBulbTemp, language: lang)
                        )
                        metricRow(
                            label: isRU ? "Влагосодержание (W)" : "Humidity Ratio (W)",
                            value: "\(EngineeringFormatting.formatNumber(output.humidityRatio.rawRatio * 1000.0, decimals: 3, language: lang)) \(isRU ? "г/кг с.в." : "g/kg_da")"
                        )
                        metricRow(
                            label: isRU ? "Энтальпия (h)" : "Enthalpy (h)",
                            value: "\(EngineeringFormatting.formatNumber(output.specificEnthalpy.value(in: .kilojoulePerKg), decimals: 2, language: lang)) \(isRU ? "кДж/кг с.в." : "kJ/kg_da")"
                        )
                        metricRow(
                            label: isRU ? "Плотность (ρ)" : "Moist Air Density (ρ)",
                            value: "\(EngineeringFormatting.formatNumber(output.moistAirDensity.value(in: .kgPerCubicMeter), decimals: 3, language: lang)) \(isRU ? "кг/м³" : "kg/m³")"
                        )
                        metricRow(
                            label: isRU ? "Парциальное давление (p_w)" : "Vapor Pressure (p_w)",
                            value: EngineeringFormatting.pressureAbsolute(output.partialVaporPressure, language: lang, decimals: 4)
                        )
                    }

                    if output.condensationRisk != nil || output.frostRisk != nil {
                        Section(isRU ? "Риски конденсата и инея" : "Condensation & Frost Risk") {
                            if let cond = output.condensationRisk {
                                riskRow(
                                    label: isRU ? "Риск конденсации" : "Condensation Risk",
                                    isAtRisk: cond,
                                    isRU: isRU
                                )
                            }
                            if let frost = output.frostRisk {
                                riskRow(
                                    label: isRU ? "Риск инея / обмерзания" : "Frost / Icing Risk",
                                    isAtRisk: frost,
                                    isRU: isRU
                                )
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(isRU ? "Психрометрия" : "Psychrometrics")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let res = vm.result, res.status != .blocked, let output = res.output {
                    ShareLink(
                        item: Self.formatShareText(
                            dryBulbText: vm.dryBulbTempText,
                            rhText: vm.relativeHumidityText,
                            output: output,
                            stationLabel: env.unitPreferences.atmosphericStationLabel,
                            isRU: isRU
                        )
                    ) {
                        Label(isRU ? "Поделиться" : "Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(isPresented: $showTraceSheet) {
            if let trace = vm.result?.trace {
                CalculationTraceSheet(trace: trace, isRU: isRU)
            }
        }
    }

    /// Formats a valid psychrometrics calculation result as deterministic RU/EN plain text for one-tap sharing.
    public static func formatShareText(
        dryBulbText: String,
        rhText: String,
        output: PsychrometricsOutput,
        stationLabel: String,
        isRU: Bool
    ) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        var lines: [String] = []
        lines.append(isRU ? "Психрометрия (ASHRAE Ch. 1)" : "Psychrometrics (ASHRAE Ch. 1)")
        lines.append("T_db: " + dryBulbText + " °C | RH: " + rhText + " %")
        lines.append((isRU ? "Точка росы (T_dew): " : "Dew Point (T_dew): ") + EngineeringFormatting.temperature(output.dewPointTemp, language: lang))
        lines.append((isRU ? "Мокрый термометр (T_wb): " : "Wet-Bulb (T_wb): ") + EngineeringFormatting.temperature(output.wetBulbTemp, language: lang))
        lines.append(
            (isRU ? "Влагосодержание (W): " : "Humidity Ratio (W): ")
                + EngineeringFormatting.formatNumber(output.humidityRatio.rawRatio * 1000.0, decimals: 3, language: lang)
                + (isRU ? " г/кг с.в." : " g/kg_da")
        )
        lines.append(
            (isRU ? "Энтальпия (h): " : "Enthalpy (h): ")
                + EngineeringFormatting.formatNumber(output.specificEnthalpy.value(in: .kilojoulePerKg), decimals: 2, language: lang)
                + (isRU ? " кДж/кг с.в." : " kJ/kg_da")
        )
        lines.append(
            (isRU ? "Плотность (ρ): " : "Moist Air Density (ρ): ")
                + EngineeringFormatting.formatNumber(output.moistAirDensity.value(in: .kgPerCubicMeter), decimals: 3, language: lang)
                + (isRU ? " кг/м³" : " kg/m³")
        )
        lines.append(
            (isRU ? "Парциальное давление (p_w): " : "Vapor Pressure (p_w): ")
                + EngineeringFormatting.pressureAbsolute(output.partialVaporPressure, language: lang, decimals: 4)
        )
        if let cond = output.condensationRisk {
            let status = cond ? (isRU ? "ДА (риск)" : "YES (risk)") : (isRU ? "Нет" : "No")
            lines.append((isRU ? "Риск конденсации: " : "Condensation Risk: ") + status)
        }
        if let frost = output.frostRisk {
            let status = frost ? (isRU ? "ДА (риск)" : "YES (risk)") : (isRU ? "Нет" : "No")
            lines.append((isRU ? "Риск инея / обмерзания: " : "Frost / Icing Risk: ") + status)
        }
        lines.append(stationLabel)
        return lines.joined(separator: "\n")
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit().weight(.semibold))
        }
    }

    private func riskRow(label: String, isAtRisk: Bool, isRU: Bool) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            Label(
                isAtRisk ? (isRU ? "ДА (риск)" : "YES (risk)") : (isRU ? "Нет" : "No"),
                systemImage: isAtRisk ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isAtRisk ? AppTheme.statusWarning : AppTheme.statusValid)
        }
    }
}
