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

    public init() {}

    public var body: some View {
        @Bindable var bindableEnv = env
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            Form {
                Section(isRU ? "Язык и единицы отображения" : "Language & Display Units") {
                    Picker(isRU ? "Язык интерфейса и отчётов" : "Language", selection: $bindableEnv.unitPreferences.language) {
                        Text("Русский (ГОСТ / СП)").tag(ReportLanguage.ru)
                        Text("English (EN 12900)").tag(ReportLanguage.en)
                    }

                    Picker(isRU ? "Шкала давления" : "Pressure Scale", selection: $bindableEnv.unitPreferences.pressureScale) {
                        ForEach(PressureDisplayScale.allCases, id: \.self) { scale in
                            Text(scale.rawValue).tag(scale)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker(isRU ? "Единица температуры" : "Temperature Unit", selection: $bindableEnv.unitPreferences.temperatureUnit) {
                        ForEach(TemperatureDisplayUnit.allCases, id: \.self) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(isRU ? "Атмосферное давление (AtmosphericReference)" : "Atmospheric Reference") {
                    LabeledContent(
                        isRU ? "Активное P_атм" : "Active P_atm",
                        value: String(format: "%.5f bar(a)", env.unitPreferences.atmosphericReference.pressure.value(in: .bar))
                    )
                    .monospacedDigit()

                    Button("ISO 2533 / Sea Level (1.01325 bar(a))") {
                        env.unitPreferences.atmosphericReference = .standardSeaLevel
                        env.unitPreferences.atmosphericStationLabel = "ISO 2533 / Sea Level (1.01325 bar(a))"
                    }
                    Button(isRU ? "Москва / СП 131 (0.99300 bar(a))" : "Moscow / SP 131 (0.99300 bar(a))") {
                        if let ref = try? AtmosphericReference.barAbs(0.99300) {
                            env.unitPreferences.atmosphericReference = ref
                            env.unitPreferences.atmosphericStationLabel = "Moscow / SP 131 (0.99300 bar(a))"
                        }
                    }
                    Button(isRU ? "Высокогорье ~900 м (0.91000 bar(a))" : "Highland ~900 m (0.91000 bar(a))") {
                        if let ref = try? AtmosphericReference.barAbs(0.91000) {
                            env.unitPreferences.atmosphericReference = ref
                            env.unitPreferences.atmosphericStationLabel = "Highland ~900 m (0.91000 bar(a))"
                        }
                    }
                }

                Section(isRU ? "Подписка (StoreKit 2)" : "Subscription (StoreKit 2)") {
                    LabeledContent(isRU ? "Текущий уровень" : "Active Tier", value: env.activeTier.rawValue.uppercased())
                    Button(isRU ? "Управление подпиской Pro" : "Upgrade / Manage Pro") {
                        showPaywall = true
                    }
                }

                Section(isRU ? "Обновления каталога (OTA)" : "Catalog Updates (OTA)") {
                    Toggle(isRU ? "Только по Wi-Fi" : "Wi-Fi Only", isOn: $bindableEnv.unitPreferences.wifiOnlyOTA)
                    LabeledContent(isRU ? "Активный каталог" : "Active Catalog", value: env.activeCatalogPointer.catalogVersion)
                    LabeledContent(isRU ? "Ядро расчётов" : "Calculation Core", value: env.coreVersion.stringValue)
                    LabeledContent("Thermo Backend", value: env.thermo.backendIdentifier)
                    LabeledContent("Backend Kind", value: backendKindLabel(env.thermoBackendKind))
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
                            isRU ? "Конвертер величин (CoreUnits)" : "Engineering Unit Converter (CoreUnits)",
                            systemImage: "arrow.left.arrow.right.square"
                        )
                    }
                }
            }
            .navigationTitle(isRU ? "Настройки" : "Settings")
            .sheet(isPresented: $showPaywall) {
                ProPaywallSheet()
            }
        }
    }

    private func backendKindLabel(_ kind: CoolPropBackendKind) -> String {
        switch kind {
        case .nativeCoolPropHEOS:
            return "nativeCoolPropHEOS"
        case .tabulatedPlanB(let version):
            return "tabulatedPlanB (\(version))"
        case .unavailable(let reason):
            return "unavailable: \(reason)"
        }
    }
}
