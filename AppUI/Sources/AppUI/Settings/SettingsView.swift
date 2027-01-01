import CoreUnits
import Entitlements
import ReportEngine
import SwiftUI
import ThermoEngine

/// Application settings: unit display preferences, `AtmosphericReference`, OTA catalog control,
/// StoreKit 2 Pro status, and Core diagnostics (`04-ios-appui-architecture.md` §2).
public struct SettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showPaywall: Bool = false
    @State private var isMeasuringBarometer: Bool = false
    @State private var barometerStatusMessage: String? = nil
    @State private var barometerIsError: Bool = false

    public init() {}

    public var body: some View {
        @Bindable var bindableEnv = env
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            Form {
                Section(isRU ? "Язык и единицы отображения" : "Language & Display Units") {
                    Picker(isRU ? "Язык" : "Language", selection: $bindableEnv.unitPreferences.language) {
                        Text("Русский").tag(ReportLanguage.ru)
                        Text("English").tag(ReportLanguage.en)
                    }

                    Picker(isRU ? "Шкала давления" : "Pressure Scale", selection: $bindableEnv.unitPreferences.pressureScale) {
                        Text(isRU ? "бар (изб.)" : "bar(g)").tag(PressureDisplayScale.gaugeBar)
                        Text(isRU ? "бар (абс.)" : "bar(a)").tag(PressureDisplayScale.absoluteBar)
                    }
                    .pickerStyle(.segmented)

                    Picker(isRU ? "Единица температуры" : "Temperature Unit", selection: $bindableEnv.unitPreferences.temperatureUnit) {
                        ForEach(TemperatureDisplayUnit.allCases, id: \.self) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(isRU ? "Профиль инженера (шапка PDF)" : "Engineer Profile (PDF Header)") {
                    TextField(
                        isRU ? "Организация / компания" : "Company / Organization",
                        text: Binding(
                            get: { env.unitPreferences.organizationName },
                            set: { newValue in
                                env.saveEngineerProfile(
                                    organization: newValue,
                                    engineer: env.unitPreferences.engineerName
                                )
                            }
                        )
                    )
                    .textContentType(.organizationName)
                    .autocorrectionDisabled()

                    TextField(
                        isRU ? "ФИО инженера" : "Engineer Name",
                        text: Binding(
                            get: { env.unitPreferences.engineerName },
                            set: { newValue in
                                env.saveEngineerProfile(
                                    organization: env.unitPreferences.organizationName,
                                    engineer: newValue
                                )
                            }
                        )
                    )
                    .textContentType(.name)
                    .autocorrectionDisabled()

                    if let header = env.unitPreferences.formattedReportHeader {
                        LabeledContent {
                            Text(header)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.trailing)
                        } label: {
                            Text(isRU ? "Шапка PDF" : "PDF Header")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text(
                            isRU
                                ? "Указанные данные будут отображаться в шапке экспортируемых PDF-отчётов."
                                : "These details will appear in the header of exported PDF reports."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Refrigerant.allCases, id: \.self) { ref in
                                let isFavorite = env.isFavoriteRefrigerant(ref)
                                Button {
                                    AppHaptics.selection()
                                    env.toggleFavoriteRefrigerant(ref)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: isFavorite ? "star.fill" : "star")
                                            .font(.caption2)
                                        Text(ref.rawValue)
                                            .font(.caption.weight(.semibold))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(isFavorite ? Color.orange.opacity(0.18) : AppTheme.pageBackground)
                                    .foregroundStyle(isFavorite ? .orange : .primary)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(isFavorite ? Color.orange : AppTheme.subtleBorder, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isFavorite ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    Text(
                        isRU
                            ? "Закреплённые хладагенты отображаются вверху линейки P/T и подбора компрессора."
                            : "Pinned refrigerants appear at the top of the P/T ruler and compressor selector."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } header: {
                    Text(isRU ? "Избранные хладагенты" : "Favorite Refrigerants")
                }

                Section(isRU ? "Атмосферное давление" : "Atmospheric Reference") {
                    let lang: ReportLanguage = isRU ? .ru : .en
                    let activePStr = EngineeringFormatting.formatNumber(
                        env.unitPreferences.atmosphericReference.pressure.value(in: .bar),
                        decimals: 5,
                        language: lang
                    )
                    LabeledContent(
                        isRU ? "Активное P_атм" : "Active P_atm",
                        value: isRU ? "\(activePStr) бар (абс.)" : "\(activePStr) bar(a)"
                    )
                    .monospacedDigit()

                    Button("ISO 2533 / Sea Level (1.01325 bar(a))") {
                        AppHaptics.selection()
                        env.unitPreferences.atmosphericReference = .standardSeaLevel
                        env.unitPreferences.atmosphericStationLabel = "ISO 2533 / Sea Level (1.01325 bar(a))"
                        barometerStatusMessage = nil
                        barometerIsError = false
                    }
                    Button(isRU ? "Москва / СП 131 (0,99300 бар (абс.))" : "Moscow / SP 131 (0.99300 bar(a))") {
                        if let ref = try? AtmosphericReference.barAbs(0.99300) {
                            AppHaptics.selection()
                            env.unitPreferences.atmosphericReference = ref
                            env.unitPreferences.atmosphericStationLabel = isRU
                                ? "Москва / СП 131 (0,99300 бар (абс.))"
                                : "Moscow / SP 131 (0.99300 bar(a))"
                            barometerStatusMessage = nil
                            barometerIsError = false
                        }
                    }
                    Button(isRU ? "Высокогорье ~900 м (0,91000 бар (абс.))" : "Highland ~900 m (0.91000 bar(a))") {
                        if let ref = try? AtmosphericReference.barAbs(0.91000) {
                            AppHaptics.selection()
                            env.unitPreferences.atmosphericReference = ref
                            env.unitPreferences.atmosphericStationLabel = isRU
                                ? "Высокогорье ~900 м (0,91000 бар (абс.))"
                                : "Highland ~900 m (0.91000 bar(a))"
                            barometerStatusMessage = nil
                            barometerIsError = false
                        }
                    }

                    Button {
                        Task { @MainActor in
                            isMeasuringBarometer = true
                            barometerStatusMessage = nil
                            barometerIsError = false
                            defer { isMeasuringBarometer = false }
                            do {
                                let measured = try await BarometerService().measureCurrentAtmosphericPressure()
                                let barVal = measured.pressure.value(in: .bar)
                                let barStr = EngineeringFormatting.formatNumber(barVal, decimals: 5, language: lang)
                                env.unitPreferences.atmosphericReference = measured
                                env.unitPreferences.atmosphericStationLabel = isRU
                                    ? "Барометр iPhone (\(barStr) бар (абс.))"
                                    : "iPhone Barometer (\(barStr) bar(a))"
                                barometerStatusMessage = isRU
                                    ? "Обновлено по барометру: \(barStr) бар (абс.)"
                                    : "Updated from barometer: \(barStr) bar(a)"
                                barometerIsError = false
                                AppHaptics.notifySuccess()
                            } catch let err as BarometerError {
                                barometerStatusMessage = err.localizedDescription(isRU: isRU)
                                barometerIsError = true
                                AppHaptics.notifyWarning()
                            } catch {
                                barometerStatusMessage = isRU
                                    ? "Ошибка чтения барометра: \(EngineeringFormatting.localizedError(error, isRU: true))"
                                    : "Barometer error: \(EngineeringFormatting.localizedError(error, isRU: false))"
                                barometerIsError = true
                                AppHaptics.notifyWarning()
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isMeasuringBarometer {
                                ProgressView()
                            } else {
                                Image(systemName: "barometer")
                            }
                            Text(isRU ? "Измерить барометром iPhone" : "Measure with iPhone Barometer")
                        }
                    }
                    .disabled(isMeasuringBarometer)

                    if let msg = barometerStatusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(barometerIsError ? AppTheme.statusWarning : AppTheme.statusValid)
                    }
                }

                Section(isRU ? "Подписка" : "Subscription") {
                    LabeledContent(isRU ? "Текущий уровень" : "Active Tier", value: env.activeTier.rawValue.uppercased())
                    Button(isRU ? "Управление подпиской Pro" : "Upgrade / Manage Pro") {
                        showPaywall = true
                    }
                }

                Section(isRU ? "Обновления каталога" : "Catalog Updates") {
                    Toggle(isRU ? "Только по Wi-Fi" : "Wi-Fi Only", isOn: $bindableEnv.unitPreferences.wifiOnlyOTA)
                    LabeledContent(isRU ? "Активный каталог" : "Active Catalog", value: env.activeCatalogPointer.catalogVersion)
                    LabeledContent(isRU ? "Ядро расчётов" : "Calculation Core", value: env.coreVersion.stringValue)
                    LabeledContent(
                        isRU ? "Движок свойств" : "Thermo Backend",
                        value: backendKindLabel(env.thermoBackendKind, isRU: isRU)
                    )
                    .font(.caption)
                    NavigationLink {
                        VerificationStatusView()
                    } label: {
                        Label(
                            isRU ? "Достоверность данных и источники" : "Data Verification & Sources",
                            systemImage: "checkmark.shield"
                        )
                    }
                    NavigationLink {
                        EngineeringGlossaryView()
                    } label: {
                        Label(
                            isRU ? "Глоссарий инженера (ГОСТ / EN)" : "Engineering Glossary (GOST / EN)",
                            systemImage: "book.closed"
                        )
                    }
                    NavigationLink {
                        UnitConverterView()
                    } label: {
                        Label(
                            isRU ? "Конвертер величин" : "Engineering Unit Converter",
                            systemImage: "arrow.left.arrow.right.square"
                        )
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isRU ? "Настройки" : "Settings")
            .sheet(isPresented: $showPaywall) {
                ProPaywallSheet()
            }
        }
    }

    private func backendKindLabel(_ kind: CoolPropBackendKind, isRU: Bool) -> String {
        switch kind {
        case .nativeCoolPropHEOS:
            return isRU ? "CoolProp HEOS (нативный)" : "nativeCoolPropHEOS"
        case .tabulatedPlanB(let version):
            return isRU ? "Встроенные таблицы (офлайн, \(version))" : "tabulatedPlanB (\(version))"
        case .unavailable(let reason):
            return isRU ? "Недоступен: \(reason)" : "unavailable: \(reason)"
        }
    }
}
