import CatalogUpdate
import EquipmentDatabase
import SwiftUI
import ThermoEngine

/// Catalog browser & OTA status view (`04-ios-appui-architecture.md` §2, §7.3).
public struct CatalogBrowserView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var searchText: String = ""

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            List {
                // Catalog Status Banner
                Section(isRU ? "Статус каталога оборудования" : "Equipment Catalog Status") {
                    LabeledContent(isRU ? "Версия" : "Version", value: env.activeCatalogPointer.catalogVersion)
                    LabeledContent(isRU ? "Канал" : "Channel", value: env.activeCatalogPointer.channel)
                    LabeledContent("Schema", value: "v\(env.activeCatalogPointer.schemaVersion)")
                    LabeledContent("SHA-256", value: String(env.activeCatalogPointer.sha256.prefix(16)) + "...")
                        .font(.caption.monospaced())
                    if env.activeCatalogPointer.channel == "beta" {
                        Label(
                            isRU ? "BETA DATA — проверьте пометки верификации" : "BETA DATA — check verification badges",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }
                }

                Section(isRU ? "Поддерживаемые хладагенты (AGENTS.md §2.4)" : "Supported Refrigerants") {
                    ForEach(filteredRefrigerants, id: \.self) { ref in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ref.rawValue)
                                    .font(.headline)
                                Text("\(ref.glideClassification.rawValue) • \(ref.isCopperCompatible ? "Cu OK" : "No Cu/Brass")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(ref.ashraeSafetyClass.rawValue)
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.accentColor.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
                }

                Section(isRU ? "Производители компрессоров" : "Compressor Manufacturers") {
                    ForEach(Manufacturer.allCases, id: \.self) { mfg in
                        LabeledContent(mfg.rawValue, value: isRU ? "Полиномы EN 12900 / Конверты" : "EN 12900 Polynomials & Envelopes")
                    }
                }
            }
            .searchable(text: $searchText, prompt: isRU ? "Поиск хладагента или серии" : "Search refrigerant or series")
            .navigationTitle(isRU ? "Справочник" : "Catalog")
        }
    }

    private var filteredRefrigerants: [Refrigerant] {
        if searchText.isEmpty { return Refrigerant.allCases }
        return Refrigerant.allCases.filter {
            $0.rawValue.localizedCaseInsensitiveContains(searchText)
        }
    }
}
