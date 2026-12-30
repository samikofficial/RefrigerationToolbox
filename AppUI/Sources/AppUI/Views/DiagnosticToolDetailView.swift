import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
import SwiftUI
import ThermoEngine

/// Interactive SwiftUI detail screen for field diagnostic advisors
/// (`SuperheatSubcoolingAdvisor` and `MoistureCondensationChecker`).
/// Zero bare colors, zero `do/catch` in `@ViewBuilder`, zero UI formulas.
public struct DiagnosticToolDetailView: View {
    public let tool: EngineeringDiagnosticsHubView.DiagnosticToolItem

    @Environment(AppEnvironment.self) private var env

    // SH/SC Advisor inputs
    @State private var refrigerant: Refrigerant = .R448A
    @State private var suctionPressureBarAbsText: String = "3.8"
    @State private var suctionLineTempCText: String = "2.0"
    @State private var liquidPressureBarAbsText: String = "17.5"
    @State private var liquidLineTempCText: String = "34.0"
    @State private var shscResult: CalculationResult<SuperheatSubcoolingOutput>?

    // Condensation Checker inputs
    @State private var ambientTempCText: String = "25.0"
    @State private var relativeHumidityPctText: String = "65.0"
    @State private var surfaceTempCText: String = "15.0"
    @State private var condensationResult: CalculationResult<MoistureCondensationOutput>?

    @State private var inputError: String?

    public init(tool: EngineeringDiagnosticsHubView.DiagnosticToolItem) {
        self.tool = tool
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang = env.unitPreferences.language

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                EngineeringSectionHeader(
                    title: isRU ? tool.titleRU : tool.titleEN,
                    subtitle: "\(tool.estimatorType) • \(tool.standardRef)",
                    systemImage: tool.systemImage,
                    verificationLevel: tool.verificationLevel
                )
                .engineeringCard()

                if tool.id == "sh-sc-advisor" {
                    shscSection(isRU: isRU, lang: lang)
                } else if tool.id == "condensation-checker" {
                    condensationSection(isRU: isRU, lang: lang)
                } else {
                    EngineeringBannerView(
                        status: .warning,
                        title: isRU ? "Интерактивная форма в разработке" : "Interactive form pending",
                        message: isRU
                            ? "Расчётчик \(tool.estimatorType) уже доступен в CalculationCore и CLI."
                            : "\(tool.estimatorType) is already available in CalculationCore and CLI.",
                        isRU: isRU
                    )
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .navigationTitle(isRU ? tool.titleRU : tool.titleEN)
    }

    // MARK: - Superheat / Subcooling Advisor

    @ViewBuilder
    private func shscSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(isRU ? "Хладагент" : "Refrigerant", selection: $refrigerant) {
                ForEach(Refrigerant.allCases, id: \.self) { ref in
                    Text(ref.rawValue).tag(ref)
                }
            }
            .pickerStyle(.menu)

            NumericQuantityField(label: isRU ? "P всас." : "P suction", unit: "bar(a)", text: $suctionPressureBarAbsText)
            NumericQuantityField(label: isRU ? "T всас." : "T suction", unit: "°C", text: $suctionLineTempCText)
            NumericQuantityField(label: isRU ? "P жидк." : "P liquid", unit: "bar(a)", text: $liquidPressureBarAbsText)
            NumericQuantityField(label: isRU ? "T жидк." : "T liquid", unit: "°C", text: $liquidLineTempCText)

            Button {
                runSHSC()
            } label: {
                Text(isRU ? "Выполнить диагностику SH / SC" : "Run SH / SC Diagnostics")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(
                status: .blocked,
                title: isRU ? "Ошибка ввода" : "Input Error",
                message: inputError,
                isRU: isRU
            )
        }

        if let res = shscResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Первичный диагноз" : "Primary State",
                    value: out.primaryState.rawValue,
                    status: res.status,
                    subtitle: out.findings.map(\.rawValue).joined(separator: ", "),
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Перегрев (SH, dew)" : "Superheat (SH, dew)",
                        value: EngineeringFormatting.formatNumber(out.superheat.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: "ΔK",
                        status: res.status
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Переохлаждение (SC, bubble)" : "Subcooling (SC, bubble)",
                        value: EngineeringFormatting.formatNumber(out.subcooling.value(in: .kelvinDelta), decimals: 2, language: lang),
                        unit: "ΔK",
                        status: res.status
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T кип. (dew)" : "T evap (dew)",
                        value: EngineeringFormatting.formatNumber(out.evaporatingDewTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T конд. (bubble)" : "T cond (bubble)",
                        value: EngineeringFormatting.formatNumber(out.condensingBubbleTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                }
                .engineeringCard()
            }

            EngineeringTraceSection(trace: res.trace, status: res.status, isRU: isRU)

            if !res.trace.sources.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(res.trace.sources.indices, id: \.self) { idx in
                        EngineeringSourceCitationRow(citation: res.trace.sources[idx])
                    }
                }
                .engineeringCard()
            }
        }
    }

    // MARK: - Moisture Condensation Checker

    @ViewBuilder
    private func condensationSection(isRU: Bool, lang: ReportLanguage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NumericQuantityField(label: isRU ? "T воздуха (dry-bulb)" : "Ambient T (dry-bulb)", unit: "°C", text: $ambientTempCText)
            NumericQuantityField(label: isRU ? "Отн. влажность (RH)" : "Relative Humidity (RH)", unit: "%", text: $relativeHumidityPctText)
            NumericQuantityField(label: isRU ? "T поверхности" : "Surface Temp", unit: "°C", text: $surfaceTempCText)

            Button {
                runCondensation()
            } label: {
                Text(isRU ? "Проверить риск конденсации" : "Check Condensation Risk")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .engineeringCard()

        if let inputError {
            EngineeringBannerView(
                status: .blocked,
                title: isRU ? "Ошибка ввода" : "Input Error",
                message: inputError,
                isRU: isRU
            )
        }

        if let res = condensationResult {
            EngineeringDivider(label: isRU ? "Результат" : "Result")

            if res.status == .blocked || res.output == nil {
                EngineeringBannerView(
                    status: .blocked,
                    title: isRU ? "Расчёт заблокирован" : "Calculation Blocked",
                    message: res.blockers.first?.message,
                    code: res.blockers.first?.code,
                    isRU: isRU
                )
            } else if let out = res.output {
                EngineeringMetricCard(
                    title: isRU ? "Запас до точки росы" : "Dew-Point Margin",
                    value: EngineeringFormatting.formatNumber(out.marginAboveDewPoint.value(in: .kelvinDelta), decimals: 2, language: lang),
                    unit: "ΔK",
                    status: res.status,
                    subtitle: out.isFrosting
                        ? (isRU ? "Риск обмерзания / инея" : "Frost / icing risk")
                        : (out.isCondensing ? (isRU ? "Риск конденсации" : "Condensation risk") : (isRU ? "Безопасный запас" : "Safe margin")),
                    isRU: isRU
                )

                VStack(alignment: .leading, spacing: 6) {
                    EngineeringKeyValueRow(
                        label: isRU ? "Точка росы (T_dew)" : "Dew Point (T_dew)",
                        value: EngineeringFormatting.formatNumber(out.dewPointTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "T поверхности" : "Surface Temp",
                        value: EngineeringFormatting.formatNumber(out.surfaceTemp.value(in: .celsius), decimals: 2, language: lang),
                        unit: "°C"
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Конденсация" : "Condensing",
                        value: out.isCondensing ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.isCondensing ? .warning : .valid
                    )
                    EngineeringKeyValueRow(
                        label: isRU ? "Иней / обмерзание" : "Frosting",
                        value: out.isFrosting ? (isRU ? "ДА" : "YES") : (isRU ? "НЕТ" : "NO"),
                        status: out.isFrosting ? .warning : .valid
                    )
                }
                .engineeringCard()
            }

            EngineeringTraceSection(trace: res.trace, status: res.status, isRU: isRU)

            if !res.trace.sources.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(res.trace.sources.indices, id: \.self) { idx in
                        EngineeringSourceCitationRow(citation: res.trace.sources[idx])
                    }
                }
                .engineeringCard()
            }
        }
    }

    // MARK: - Throwing Helpers (Isolated Outside @ViewBuilder)

    private func runSHSC() {
        inputError = nil
        condensationResult = nil
        let built = Result<SuperheatSubcoolingInput, Error> {
            let pSuc = try AbsolutePressure.bar(try parseFinite(suctionPressureBarAbsText, label: "P suction (bar(a))"))
            let tSuc = try Temperature.celsius(try parseFinite(suctionLineTempCText, label: "T suction (°C)"))
            let pLiq = try AbsolutePressure.bar(try parseFinite(liquidPressureBarAbsText, label: "P liquid (bar(a))"))
            let tLiq = try Temperature.celsius(try parseFinite(liquidLineTempCText, label: "T liquid (°C)"))
            return SuperheatSubcoolingInput(
                mode: .detailed,
                refrigerant: refrigerant,
                suctionPressure: pSuc,
                suctionLineTemp: tSuc,
                liquidPressure: pLiq,
                liquidLineTemp: tLiq
            )
        }
        switch built {
        case .success(let input):
            shscResult = SuperheatSubcoolingAdvisor().diagnose(input: input, thermo: env.thermo)
        case .failure(let error):
            shscResult = nil
            inputError = error.localizedDescription
        }
    }

    private func runCondensation() {
        inputError = nil
        shscResult = nil
        let atm = env.unitPreferences.atmosphericReference
        let built = Result<MoistureCondensationInput, Error> {
            let tAmb = try Temperature.celsius(try parseFinite(ambientTempCText, label: "Ambient T (°C)"))
            let rh = try Percentage(percent: try parseFinite(relativeHumidityPctText, label: "RH (%)"))
            let tSurf = try Temperature.celsius(try parseFinite(surfaceTempCText, label: "Surface T (°C)"))
            return MoistureCondensationInput(
                mode: .detailed,
                ambientDryBulbTemp: tAmb,
                ambientRelativeHumidity: rh,
                surfaceTemp: tSurf,
                atmosphericReference: atm
            )
        }
        switch built {
        case .success(let input):
            condensationResult = MoistureCondensationChecker().check(input: input)
        case .failure(let error):
            condensationResult = nil
            inputError = error.localizedDescription
        }
    }

    private func parseFinite(_ text: String, label: String) throws -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else {
            throw UnitError.nonFiniteValue(quantity: label)
        }
        return value
    }
}
