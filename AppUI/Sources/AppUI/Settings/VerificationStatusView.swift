import CatalogUpdate
import SwiftUI
import ThermoEngine

/// Transparency & provenance screen (`AGENTS.md` §2.6, §2.9) displaying active thermodynamic backend,
/// signed catalog manifest SHA-256, loaded record counts, `dataLoadErrors`, and verification badges.
public struct VerificationStatusView: View {
    @Environment(AppEnvironment.self) private var env

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        List {
            Section(isRU ? "Принцип достоверности" : "Accuracy & Transparency Notice") {
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        isRU ? "Без выдуманных коэффициентов и скрытых замен" : "Zero fabricated constants or silent substitutions",
                        systemImage: "checkmark.shield.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.statusValid)

                    Text(
                        isRU
                            ? "Все расчёты выполняются локально и ссылаются на конкретные источники. При нехватке проверенных данных расчёт блокируется вместо подстановки приближений."
                            : "All calculations execute locally and cite verified sources. Missing data blocks the calculation instead of substituting heuristic defaults."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section(isRU ? "Термодинамическое ядро" : "Thermodynamic Engine") {
                LabeledContent("Backend ID", value: env.thermo.backendIdentifier)
                    .font(.caption.monospaced())
                LabeledContent(isRU ? "Режим работы" : "Backend Kind", value: backendKindLabel(env.thermoBackendKind, isRU: isRU))
                LabeledContent(isRU ? "Хладагенты v1" : "v1 Refrigerants", value: "\(Refrigerant.allCases.count) (closed set)")
            }

            Section(isRU ? "Каталог оборудования и SHA-256" : "Equipment Catalog & SHA-256") {
                LabeledContent(isRU ? "Версия" : "Version", value: env.activeCatalogPointer.catalogVersion)
                LabeledContent(isRU ? "Канал" : "Channel", value: env.activeCatalogPointer.channel.uppercased())
                LabeledContent("Schema", value: "v\(env.activeCatalogPointer.schemaVersion)")
                VStack(alignment: .leading, spacing: 2) {
                    Text("SHA-256")
                        .font(.caption.weight(.semibold))
                    Text(env.activeCatalogPointer.sha256)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                if let bundle = env.bitzerCatalogBundle {
                    LabeledContent("BITZER ECOLINE v1", value: "\(bundle.ecolineV1Compressors.count)").monospacedDigit()
                    LabeledContent("BITZER Screw v1", value: "\(bundle.screwV1Compressors.count)").monospacedDigit()
                    LabeledContent("R410A Rating Grid", value: "\(bundle.r410aRatingGrid.count) pts").monospacedDigit()
                }
                if let fluids = env.secondaryFluidCatalog {
                    LabeledContent("CoolProp INCOMP", value: "\(fluids.tables.count) fluids").monospacedDigit()
                }
            }

            Section(isRU ? "Нормативные справочники РФ" : "RF Normative Datasets") {
                normativeRow(
                    title: isRU ? "ПУЭ-7 / ГОСТ 22483-2012" : "PUE-7 / GOST 22483-2012",
                    count: env.pue7CablesDataset.map { "\($0.cables.count) cables" },
                    status: env.pue7CablesDataset?.header.verificationStatus,
                    isRU: isRU
                )
                normativeRow(
                    title: isRU ? "СП 131.13330.2020 (Климат РФ)" : "SP 131.13330.2020 (RF Climate)",
                    count: env.rfClimateDataset.map { "\($0.stations.count) stations" },
                    status: env.rfClimateDataset?.header.verificationStatus,
                    isRU: isRU
                )
                normativeRow(
                    title: isRU ? "ASHRAE Табл. 3 (Продукты)" : "ASHRAE Table 3 (Foods)",
                    count: env.foodPropertiesDataset.map { "\($0.products.count) products" },
                    status: env.foodPropertiesDataset?.header.verificationStatus,
                    isRU: isRU
                )
                normativeRow(
                    title: isRU ? "РМРС Часть XII / VII" : "RMRS Part XII / VII",
                    count: env.rmrsMarineLimitsDataset != nil ? "loaded" : nil,
                    status: env.rmrsMarineLimitsDataset?.header.verificationStatus,
                    isRU: isRU
                )
            }

            if !env.dataLoadErrors.isEmpty {
                Section(isRU ? "Ошибки загрузки ресурсов" : "Resource Load Errors") {
                    ForEach(env.dataLoadErrors, id: \.self) { err in
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusBlocked)
                    }
                }
            }
        }
        .navigationTitle(isRU ? "Достоверность данных" : "Verification & Sources")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func normativeRow(title: String, count: String?, status: String?, isRU: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(count ?? (isRU ? "не загружено" : "missing"))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(count == nil ? AppTheme.statusBlocked : .secondary)
            }
            if let status {
                Label(status, systemImage: status == "verified" ? "checkmark.circle.fill" : "doc.badge.clock")
                    .font(.caption2.monospaced())
                    .foregroundStyle(status == "verified" ? AppTheme.statusValid : AppTheme.statusWarning)
            }
        }
        .padding(.vertical, 2)
    }

    private func backendKindLabel(_ kind: CoolPropBackendKind, isRU: Bool) -> String {
        switch kind {
        case .nativeCoolPropHEOS:
            return isRU ? "Нативный CoolProp HEOS" : "Native CoolProp HEOS"
        case .tabulatedPlanB(let version):
            return isRU ? "Табличный Plan B (\(version))" : "Tabulated Plan B (\(version))"
        case .unavailable(let reason):
            return isRU ? "Недоступен: \(reason)" : "Unavailable: \(reason)"
        }
    }
}
