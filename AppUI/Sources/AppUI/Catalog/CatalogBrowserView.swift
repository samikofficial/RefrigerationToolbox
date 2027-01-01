import CalculationCore
import CatalogUpdate
import CoreUnits
import EquipmentDatabase
import ReportEngine
import SwiftUI
import ThermoEngine
#if canImport(UIKit)
import UIKit
#endif

/// Catalog browser displaying verified BITZER v1 ECOLINE & Screw compressors,
/// interactive `R410A` rating lookup via `BitzerRatingGridEvaluator`, refrigerant metadata,
/// and signed catalog manifest provenance (`04-ios-appui-architecture.md` §2, §7.3).
public struct CatalogBrowserView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var searchText: String = ""
    @State private var selectedTab: CatalogSectionTab = .handbook
    @State private var selectedHandbookCategory: String? = nil
    @State private var selectedSearchCategory: EquipmentSearchCategory? = nil
    @State private var selectedManufacturerFilter: Manufacturer? = nil
    @State private var selectedSeriesFilter: String = "ALL"
    @State private var maxMRAText: String = ""
    @State private var sortOrder: CompressorSortOrder = .modelAscending
    @State private var selectedR410AModel: String = ""
    @State private var lookupToC: String = "-10.0"
    @State private var lookupTcC: String = "40.0"
    @State private var lookupResult: BitzerRatingGridEvaluationResult?
    @State private var lookupError: String?

    @State private var rulesSeries: String = "ECOLINE"
    @State private var rulesRefrigerant: CatalogRefrigerant = .r134a
    @State private var rulesFrequencyHz: String = "50.0"
    @State private var rulesMechanicalUnloading: Bool = false
    @State private var rulesOilResult: BitzerOilRecommendation?
    @State private var rulesVFDResult: BitzerVFDValidationResult?
    @State private var rulesError: String?
    @State private var switchgearBrandFilter: M13SwitchgearBrand? = nil
    @State private var switchgearKindFilter: Int = 0 // 0: All, 1: MSP, 2: Contactor, 3: RCBO
    @State private var hxRoleFilter: M04ExchangerRole? = nil
    #if canImport(UIKit)
    @State private var copiedOrderNumber: String? = nil
    @State private var copyResetTask: Task<Void, Never>? = nil
    #endif

    public enum CatalogSectionTab: String, CaseIterable, Identifiable {
        case handbook = "Handbook"
        case globalSearch = "Search"
        case bitzerCompressors = "BITZER"
        case heatExchangers = "HX"
        case switchgear = "Switchgear"
        case r410aRating = "R410A"
        case rules = "Rules"
        case refrigerants = "Ref"
        public var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            List {
                if !env.dataLoadErrors.isEmpty {
                    Section {
                        ForEach(env.dataLoadErrors, id: \.self) { err in
                            Label(err, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(AppTheme.statusBlocked)
                        }
                    }
                }

                // Section Picker (scrollable pill bar — no truncated labels)
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            catalogTabPill(isRU ? "Учебник" : "Handbook", tab: .handbook)
                            catalogTabPill(isRU ? "Поиск" : "Search", tab: .globalSearch)
                            catalogTabPill(isRU ? "Компрессоры" : "Compressors", tab: .bitzerCompressors)
                            catalogTabPill(isRU ? "Теплообменники" : "Heat Exchangers", tab: .heatExchangers)
                            catalogTabPill(isRU ? "Электрика" : "Switchgear", tab: .switchgear)
                            catalogTabPill("R410A", tab: .r410aRating)
                            catalogTabPill(isRU ? "Масло и ЧРП" : "Oil & VFD", tab: .rules)
                            catalogTabPill(isRU ? "Хладагенты" : "Refrigerants", tab: .refrigerants)
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }

                switch selectedTab {
                case .handbook:
                    handbookSection(isRU: isRU)
                case .globalSearch:
                    globalSearchSection(isRU: isRU)
                case .bitzerCompressors:
                    bitzerCompressorsSections(isRU: isRU)
                case .heatExchangers:
                    heatExchangersSection(isRU: isRU)
                case .switchgear:
                    switchgearSection(isRU: isRU)
                case .r410aRating:
                    r410aRatingSection(isRU: isRU)
                case .rules:
                    bitzerRulesSection(isRU: isRU)
                case .refrigerants:
                    refrigerantsSection(isRU: isRU)
                }
            }
            .searchable(
                text: $searchText,
                prompt: isRU ? "Поиск статьи, модели, артикула или газа" : "Search guide, model, article, or refrigerant"
            )
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isRU ? "Справочник" : "Handbook")
            .onAppear {
                if selectedR410AModel.isEmpty, let first = env.bitzerR410AEvaluator?.availableModels.first {
                    selectedR410AModel = first
                }
            }
        }
    }

    // MARK: - Readable Engineering Handbook Section

    @ViewBuilder
    private func handbookSection(isRU: Bool) -> some View {
        let categories = EngineeringHandbookContent.categories(isRU: isRU)
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = EngineeringHandbookContent.articles.filter { article in
            if let cat = selectedHandbookCategory, article.category(isRU: isRU) != cat {
                return false
            }
            guard !q.isEmpty else { return true }
            return article.title(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.subtitle(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.category(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.sections.contains { sec in
                    sec.heading(isRU: isRU).localizedCaseInsensitiveContains(q)
                        || sec.body(isRU: isRU).localizedCaseInsensitiveContains(q)
                }
        }

        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    handbookCategoryChip(isRU ? "Все" : "All", isSelected: selectedHandbookCategory == nil) {
                        selectedHandbookCategory = nil
                    }
                    ForEach(categories, id: \.self) { cat in
                        handbookCategoryChip(cat, isSelected: selectedHandbookCategory == cat) {
                            selectedHandbookCategory = (selectedHandbookCategory == cat) ? nil : cat
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
        }

        Section(isRU ? "Статьи и инструкции (\(filtered.count))" : "Guides & Articles (\(filtered.count))") {
            if filtered.isEmpty {
                Text(isRU ? "Статьи не найдены — попробуйте другой запрос." : "No matching guides found.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(filtered) { article in
                    NavigationLink {
                        HandbookArticleDetailView(article: article)
                    } label: {
                        HandbookArticleRow(article: article, isRU: isRU)
                    }
                }
            }
        }

        Section(isRU ? "Термины и стандарты" : "Terms & Standards") {
            NavigationLink {
                FieldChecklistsView()
            } label: {
                Label(
                    isRU ? "Чек-листы монтажника (4)" : "Field Checklists (4)",
                    systemImage: "checklist"
                )
            }
            NavigationLink {
                EngineeringGlossaryView()
            } label: {
                Label(
                    isRU ? "Глоссарий инженера (ГОСТ / EN)" : "Engineering Glossary (GOST / EN)",
                    systemImage: "book.closed.fill"
                )
            }
        }
    }

    private func handbookCategoryChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            AppHaptics.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? AppTheme.accentTeal : AppTheme.pageBackground)
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Unified Offline Global Search (EquipmentSearchIndex)

    @ViewBuilder
    private func globalSearchSection(isRU: Bool) -> some View {
        let categories: Set<EquipmentSearchCategory>? = selectedSearchCategory.map { [$0] }
        let hits = env.searchIndex.search(query: searchText, categories: categories, limit: 60)

        Section(
            isRU
                ? "Глобальный поиск (\(hits.count) из \(env.searchIndex.totalCount))"
                : "Global Search (\(hits.count) of \(env.searchIndex.totalCount))"
        ) {
            Picker(isRU ? "Категория" : "Category", selection: $selectedSearchCategory) {
                Text(isRU ? "Все категории" : "All Categories").tag(Optional<EquipmentSearchCategory>.none)
                ForEach(EquipmentSearchCategory.allCases, id: \.self) { cat in
                    Text("\(humanCategory(cat, isRU: isRU)) (\(env.searchIndex.count(in: cat)))").tag(Optional(cat))
                }
            }

            if hits.isEmpty {
                Text(isRU ? "Ничего не найдено по запросу." : "No matching entries found.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(hits, id: \.id) { hit in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(hit.title)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(humanCategory(hit.category, isRU: isRU))
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(AppTheme.accent.opacity(0.12))
                                .foregroundStyle(AppTheme.accent)
                                .clipShape(Capsule())
                        }
                        Text(hit.subtitle)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        HStack {
                            Text(hit.sourceId)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text(humanVerification(hit.verificationStatus, isRU: isRU))
                                .font(.caption2)
                                .foregroundStyle(hit.verificationStatus == "verified" ? AppTheme.statusValid : .secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Real BITZER v1 ECOLINE & Screw Compressors

    @ViewBuilder
    private func bitzerCompressorsSections(isRU: Bool) -> some View {
        if let queryService = env.compressorQueryService {
            Section(isRU ? "Фильтры каталога" : "Catalog Filters") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        manufacturerFilterPill(isRU ? "Все" : "All", isSelected: selectedManufacturerFilter == nil) {
                            selectedManufacturerFilter = nil
                        }
                        ForEach([Manufacturer.bitzer, .dorin, .frascold, .copeland], id: \.self) { mfg in
                            manufacturerFilterPill(mfg.rawValue, isSelected: selectedManufacturerFilter == mfg) {
                                selectedManufacturerFilter = mfg
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))

                Picker(isRU ? "Серия" : "Series", selection: $selectedSeriesFilter) {
                    Text(isRU ? "Все серии" : "All Series").tag("ALL")
                    ForEach(queryService.availableSeries, id: \.self) { series in
                        Text(series).tag(series)
                    }
                }
                NumericQuantityField(
                    label: isRU ? "Макс. ток MRA" : "Max MRA Current",
                    unit: "A",
                    text: $maxMRAText
                )
                Picker(isRU ? "Сортировка" : "Sort", selection: $sortOrder) {
                    Text(isRU ? "Модель A–Z" : "Model A–Z").tag(CompressorSortOrder.modelAscending)
                    Text(isRU ? "V (50 Гц) ↑" : "Disp. ↑").tag(CompressorSortOrder.displacementAscending)
                    Text(isRU ? "V (50 Гц) ↓" : "Disp. ↓").tag(CompressorSortOrder.displacementDescending)
                    Text("MRA ↑").tag(CompressorSortOrder.currentAscending)
                }
            }

            let parsedMaxMRA = Double(maxMRAText.replacingOccurrences(of: ",", with: ".")).flatMap {
                try? ElectricCurrent.amperes($0)
            }
            let filter = CompressorCatalogFilter(
                series: selectedSeriesFilter == "ALL" ? nil : [selectedSeriesFilter],
                manufacturers: selectedManufacturerFilter.map { [$0] },
                searchText: searchText.isEmpty ? nil : searchText,
                maxOperatingCurrent: parsedMaxMRA,
                sortBy: sortOrder
            )
            let results = queryService.query(filter)

            Section(
                isRU
                    ? "\(selectedManufacturerFilter?.rawValue ?? "Все бренды") (\(results.count) из \(queryService.records.count))"
                    : "\(selectedManufacturerFilter?.rawValue ?? "All Brands") (\(results.count) of \(queryService.records.count))"
            ) {
                ForEach(results, id: \.compressorId) { comp in
                    compressorRow(comp, isRU: isRU)
                }
            }
        } else {
            Section {
                Text(isRU ? "Каталог BITZER JSON не загружен." : "BITZER JSON catalog is not loaded.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    public static func formatCompressorShareText(_ comp: CompressorRecord, isRU: Bool) -> String {
        var lines: [String] = [
            "\(comp.manufacturer.rawValue) \(comp.model) (\(comp.series))"
        ]
        if let disp = comp.displacement50Hz {
            lines.append(
                String(
                    format: isRU ? "Объёмная произв. (50 Гц): %.1f м³/ч" : "Displacement (50 Hz): %.1f m³/h",
                    disp.value(in: .cubicMetersPerHour)
                )
            )
        }
        if let disp60 = comp.displacement60Hz {
            lines.append(
                String(
                    format: isRU ? "Объёмная произв. (60 Гц): %.1f м³/ч" : "Displacement (60 Hz): %.1f m³/h",
                    disp60.value(in: .cubicMetersPerHour)
                )
            )
        }
        if let mra = comp.maxOperatingCurrent {
            lines.append(
                String(
                    format: isRU ? "Макс. рабочий ток (MRA): %.1f А" : "Max Operating Current (MRA): %.1f A",
                    mra.value(in: .ampere)
                )
            )
        }
        if let oilType = comp.oilType?.trimmingCharacters(in: .whitespacesAndNewlines), !oilType.isEmpty {
            lines.append(isRU ? "Тип масла: \(oilType)" : "Oil Type: \(oilType)")
        }
        if let oil = comp.oilCharge {
            lines.append(
                String(
                    format: isRU ? "Заправка масла: %.2f л" : "Oil Charge: %.2f L",
                    oil.value(in: .liter)
                )
            )
        }
        if let lp = comp.maxLP {
            lines.append(
                String(
                    format: isRU ? "Макс. LP: %.0f бар(и)" : "Max LP: %.0f bar(g)",
                    lp.value(in: .bar)
                )
            )
        }
        if let hp = comp.maxHP {
            lines.append(
                String(
                    format: isRU ? "Макс. HP: %.0f бар(и)" : "Max HP: %.0f bar(g)",
                    hp.value(in: .bar)
                )
            )
        }
        if let weight = comp.weight {
            lines.append(
                String(
                    format: isRU ? "Масса: %.1f кг" : "Weight: %.1f kg",
                    weight.value(in: .kilogram)
                )
            )
        }
        lines.append(isRU ? "Источник: \(comp.sourceId)" : "Source: \(comp.sourceId)")
        lines.append("Refrigeration Toolbox")
        return lines.joined(separator: "\n")
    }

    @ViewBuilder
    private func compressorRow(_ comp: CompressorRecord, isRU: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("\(comp.model)")
                    .font(.headline)
                Text(comp.manufacturer.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(AppTheme.accentTeal.opacity(0.14))
                    .foregroundStyle(AppTheme.accentTeal)
                    .clipShape(Capsule())
                Spacer()
                Text(comp.series)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(Capsule())
                ShareLink(item: Self.formatCompressorShareText(comp, isRU: isRU)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(isRU ? "Поделиться карточкой \(comp.model)" : "Share \(comp.model) spec")
            }

            HStack(spacing: 12) {
                let lang: ReportLanguage = isRU ? .ru : .en
                if let disp = comp.displacement50Hz {
                    let vStr = EngineeringFormatting.formatNumber(disp.value(in: .cubicMetersPerHour), decimals: 1, language: lang)
                    Text(isRU ? "V=\(vStr) м³/ч" : "V=\(vStr) m³/h")
                }
                if let mra = comp.maxOperatingCurrent {
                    let mraStr = EngineeringFormatting.formatNumber(mra.value(in: .ampere), decimals: 1, language: lang)
                    Text(isRU ? "MRA=\(mraStr) А" : "MRA=\(mraStr) A")
                }
                if let oil = comp.oilCharge {
                    let oilStr = EngineeringFormatting.formatNumber(oil.value(in: .liter), decimals: 2, language: lang)
                    Text(isRU ? "Масло=\(oilStr) л" : "Oil=\(oilStr) L")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)

            if let oilType = comp.oilType {
                Text("Oil: \(oilType)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                let lang: ReportLanguage = isRU ? .ru : .en
                if let lp = comp.maxLP {
                    let lpStr = EngineeringFormatting.formatNumber(lp.value(in: .bar), decimals: 0, language: lang)
                    Text(isRU ? "LP≤\(lpStr) бар (изб.)" : "LP≤\(lpStr) bar(g)")
                }
                if let hp = comp.maxHP {
                    let hpStr = EngineeringFormatting.formatNumber(hp.value(in: .bar), decimals: 0, language: lang)
                    Text(isRU ? "HP≤\(hpStr) бар (изб.)" : "HP≤\(hpStr) bar(g)")
                }
                Spacer()
                Text("src: \(comp.sourceId)")
                    .font(.caption2.monospaced())
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Interactive R410A Rating Lookup (BitzerRatingGridEvaluator)

    @ViewBuilder
    private func r410aRatingSection(isRU: Bool) -> some View {
        Section(isRU ? "Интерактивный подбор BITZER R410A (50 Hz)" : "BITZER R410A Rating Lookup (50 Hz)") {
            if let evaluator = env.bitzerR410AEvaluator {
                Picker(isRU ? "Модель" : "Model", selection: $selectedR410AModel) {
                    ForEach(evaluator.availableModels, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                NumericQuantityField(label: isRU ? "Темп. кипения T₀" : "Evaporating Temp T₀", unit: "°C", text: $lookupToC)
                NumericQuantityField(label: isRU ? "Темп. конденсации Tc" : "Condensing Temp Tc", unit: "°C", text: $lookupTcC)

                Button {
                    runR410ALookup(evaluator: evaluator)
                } label: {
                    HStack {
                        Spacer()
                        Text(isRU ? "Рассчитать по таблице KP-101-2-RUS" : "Lookup in KP-101-2-RUS Grid")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                }

                if let err = lookupError {
                    Label(err, systemImage: "xmark.octagon.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusBlocked)
                }

                if let res = lookupResult {
                    let lang: ReportLanguage = isRU ? .ru : .en
                    let q0Str = EngineeringFormatting.formatNumber(res.coolingCapacity.value(in: .kilowatt), decimals: 3, language: lang)
                    let pelStr = EngineeringFormatting.formatNumber(res.powerInput.value(in: .kilowatt), decimals: 3, language: lang)
                    let copStr = EngineeringFormatting.formatNumber(res.cop.rawValue, decimals: 3, language: lang)
                    VStack(alignment: .leading, spacing: 6) {
                        LabeledContent("Q₀", value: isRU ? "\(q0Str) кВт" : "\(q0Str) kW")
                            .font(.headline.monospacedDigit())
                        LabeledContent("P_el", value: isRU ? "\(pelStr) кВт (эл.)" : "\(pelStr) kW (el)")
                            .monospacedDigit()
                        LabeledContent("COP", value: copStr)
                            .monospacedDigit()
                        LabeledContent(isRU ? "Метод" : "Interpolation", value: res.interpolationKind.rawValue)
                            .font(.caption)
                        Text("src: \(res.sourceId) | SHA: \(res.sourceSha256.prefix(16))...")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        ForEach(res.cornerCitations.indices, id: \.self) { idx in
                            let c = res.cornerCitations[idx]
                            let t0Str = EngineeringFormatting.formatNumber(c.evaporatingTemp.value(in: .celsius), decimals: 1, language: lang)
                            let tcStr = EngineeringFormatting.formatNumber(c.condensingTemp.value(in: .celsius), decimals: 1, language: lang)
                            Text("• (\(t0Str), \(tcStr)) °C — p.\(c.page.map(String.init) ?? "?") \(c.table ?? "")")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } else {
                Text(isRU ? "Сетка R410A (bitzer_r410a_rating_grid.json) не загружена." : "R410A rating grid is not loaded.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - BITZER Oil & VFD Rules Inspector

    @ViewBuilder
    private func bitzerRulesSection(isRU: Bool) -> some View {
        Section(isRU ? "Масло и ЧРП BITZER" : "BITZER Oil & VFD Rules") {
            if let loader = env.bitzerRulesLoader {
                Picker(isRU ? "Серия" : "Series", selection: $rulesSeries) {
                    Text("ECOLINE").tag("ECOLINE")
                    Text("ECOLINE PRO").tag("ECOLINE PRO")
                    Text("HS.53").tag("HS.53")
                    Text("CSH.6").tag("CSH.6")
                    Text("CSW").tag("CSW")
                    Text("CSVH").tag("CSVH")
                }
                Picker(isRU ? "Хладагент" : "Refrigerant", selection: $rulesRefrigerant) {
                    ForEach(CatalogRefrigerant.allCases, id: \.self) { ref in
                        Text(ref.rawValue).tag(ref)
                    }
                }
                NumericQuantityField(label: isRU ? "Частота ЧРП (FI)" : "VFD Frequency", unit: "Hz", text: $rulesFrequencyHz)
                Toggle(isRU ? "Одновременный мех. CR / CM-SW-01" : "Simultaneous mech. CR / CM-SW-01", isOn: $rulesMechanicalUnloading)

                Button(isRU ? "Проверить масло и ЧРП" : "Check Oil & VFD Rules") {
                    rulesOilResult = nil
                    rulesVFDResult = nil
                    rulesError = nil
                    guard let hz = Double(rulesFrequencyHz.replacingOccurrences(of: ",", with: ".")), hz.isFinite, hz > 0 else {
                        rulesError = isRU
                            ? "Введите корректную положительную частоту (Гц)."
                            : "Enter a valid positive frequency (Hz)."
                        return
                    }
                    do {
                        rulesVFDResult = try loader.validateVFDAndCapacityControl(
                            series: rulesSeries,
                            frequency: try Frequency.hz(hz),
                            hasMechanicalUnloading: rulesMechanicalUnloading
                        )
                        rulesOilResult = try loader.recommendOil(
                            series: rulesSeries,
                            refrigerant: rulesRefrigerant
                        )
                    } catch {
                        rulesError = EngineeringFormatting.localizedError(error, isRU: isRU)
                    }
                }

                if let err = rulesError {
                    Label(err, systemImage: "xmark.octagon.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusBlocked)
                }

                if let vfd = rulesVFDResult {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(
                            vfd.isPermitted ? (isRU ? "ЧРП разрешён" : "VFD permitted") : (isRU ? "ЧРП заблокирован" : "VFD blocked"),
                            systemImage: vfd.isPermitted ? "checkmark.circle.fill" : "xmark.octagon.fill"
                        )
                        .foregroundStyle(vfd.isPermitted ? AppTheme.statusValid : AppTheme.statusBlocked)
                        .font(.subheadline.weight(.semibold))
                        ForEach(vfd.blockers, id: \.self) { b in
                            Text("• \(b)").font(.caption2).foregroundStyle(AppTheme.statusBlocked)
                        }
                        ForEach(vfd.warnings, id: \.self) { w in
                            Text("• \(w)").font(.caption2).foregroundStyle(AppTheme.statusWarning)
                        }
                    }
                }

                if let oil = rulesOilResult {
                    VStack(alignment: .leading, spacing: 3) {
                        LabeledContent(isRU ? "Реком. масло" : "Recommended Oil", value: oil.recommendedOil)
                            .font(.subheadline.weight(.semibold))
                        if let alt = oil.alternativeOil {
                            LabeledContent(isRU ? "Альтернатива" : "Alternative", value: alt)
                                .font(.caption)
                        }
                        Text("src: \(oil.sourceId) p.\(oil.page.map(String.init) ?? "?")")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text(isRU ? "bitzer_operating_rules.json не загружен." : "bitzer_operating_rules.json is not loaded.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Supported Refrigerants

    @ViewBuilder
    private func refrigerantsSection(isRU: Bool) -> some View {
        Section(isRU ? "Поддерживаемые хладагенты" : "Supported Refrigerants") {
            ForEach(filteredRefrigerants, id: \.self) { ref in
                let isFavorite = env.isFavoriteRefrigerant(ref)
                HStack {
                    Button {
                        env.toggleFavoriteRefrigerant(ref)
                    } label: {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                            .foregroundStyle(isFavorite ? .orange : .secondary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        isRU
                            ? (isFavorite ? "Убрать \(ref.rawValue) из избранного" : "Добавить \(ref.rawValue) в избранное")
                            : (isFavorite ? "Remove \(ref.rawValue) from favorites" : "Add \(ref.rawValue) to favorites")
                    )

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
    }

    private func runR410ALookup(evaluator: BitzerRatingGridEvaluator) {
        let isRU = env.unitPreferences.isRU
        lookupResult = nil
        lookupError = nil
        guard let toVal = Double(lookupToC.replacingOccurrences(of: ",", with: ".")),
              let tcVal = Double(lookupTcC.replacingOccurrences(of: ",", with: ".")) else {
            lookupError = isRU ? "Некорректные значения температур." : "Invalid temperature values."
            return
        }
        do {
            lookupResult = try evaluator.evaluate(
                model: selectedR410AModel,
                refrigerant: .r410A,
                frequency: try Frequency.hz(50.0),
                evaporatingTemp: try Temperature.celsius(toVal),
                condensingTemp: try Temperature.celsius(tcVal)
            )
        } catch {
            lookupError = EngineeringFormatting.localizedError(error, isRU: isRU)
        }
    }

    private func filterCompressors(_ list: [CompressorRecord]) -> [CompressorRecord] {
        if searchText.isEmpty { return list }
        return list.filter {
            $0.model.localizedCaseInsensitiveContains(searchText)
                || $0.series.localizedCaseInsensitiveContains(searchText)
                || $0.sourceId.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredRefrigerants: [Refrigerant] {
        if searchText.isEmpty { return Refrigerant.allCases }
        return Refrigerant.allCases.filter {
            $0.rawValue.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func manufacturerFilterPill(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? AppTheme.accent : AppTheme.pageBackground)
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func switchgearSection(isRU: Bool) -> some View {
        let results = M13ElectricalApparatusCatalog.search(searchText, brand: switchgearBrandFilter)

        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    manufacturerFilterPill(isRU ? "Все бренды" : "All Brands", isSelected: switchgearBrandFilter == nil) {
                        switchgearBrandFilter = nil
                    }
                    manufacturerFilterPill("Siemens", isSelected: switchgearBrandFilter == .siemens) {
                        switchgearBrandFilter = .siemens
                    }
                    manufacturerFilterPill("ABB", isSelected: switchgearBrandFilter == .abb) {
                        switchgearBrandFilter = .abb
                    }
                }
                .padding(.vertical, 2)
            }
            Picker(isRU ? "Тип аппарата" : "Device Type", selection: $switchgearKindFilter) {
                Text(isRU ? "Все" : "All").tag(0)
                Text(isRU ? "Автоматы" : "MSP").tag(1)
                Text(isRU ? "Контакторы" : "Contactors").tag(2)
                Text(isRU ? "Дифавт." : "RCBO").tag(3)
            }
            .pickerStyle(.segmented)
        } header: {
            HStack {
                Text(isRU ? "Электрика щита: Siemens & ABB" : "Panel Switchgear: Siemens & ABB")
                Spacer()
                HelpInfoButton(help: EngineeringHelpCatalog.switchgearSiemensABB, isRU: isRU)
            }
        } footer: {
            Text(
                isRU
                    ? "Источники: Siemens SIRIUS IC 10 / SENTRON LV 10 • ABB MS132/MS165, AF09–AF96, DS201/DS203NC. Поиск работает по старым и новым артикулам (напр., 3rv1041, MS165-65)."
                    : "Sources: Siemens SIRIUS IC 10 / SENTRON LV 10 • ABB MS132/MS165, AF09–AF96, DS201/DS203NC. Search matches legacy and current codes (e.g. 3rv1041, MS165-65)."
            )
            .font(.caption2)
        }

        if switchgearKindFilter == 0 || switchgearKindFilter == 1 {
            Section(isRU ? "Автоматы защиты двигателя (\(results.msps.count))" : "Motor Starter Protectors (\(results.msps.count))") {
                ForEach(results.msps, id: \.orderNumber) { msp in
                    let analogs = M13ElectricalApparatusCatalog.crossReferenceMSP(for: msp)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(msp.orderNumber)
                                .font(.subheadline.monospaced().weight(.bold))
                            Text(msp.brand.rawValue)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(msp.brand == .siemens ? Color.teal.opacity(0.15) : Color.red.opacity(0.13))
                                .foregroundStyle(msp.brand == .siemens ? .teal : .red)
                                .clipShape(Capsule())
                            if let legacy = msp.legacyOrderNumber {
                                Text(isRU ? "замена \(legacy)" : "replaces \(legacy)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            #if canImport(UIKit)
                            copyOrderNumberButton(msp.orderNumber, isRU: isRU)
                            #endif
                        }
                        let lang: ReportLanguage = isRU ? .ru : .en
                        let magText = msp.magneticTripCurrent.map {
                            let magStr = EngineeringFormatting.formatNumber($0.value(in: .ampere), decimals: 0, language: lang)
                            return isRU ? " • отсечка \(magStr) А" : " • mag \(magStr) A"
                        } ?? ""
                        let ovMinStr = EngineeringFormatting.formatNumber(msp.overloadMin.value(in: .ampere), decimals: 2, language: lang)
                        let ovMaxStr = EngineeringFormatting.formatNumber(msp.overloadMax.value(in: .ampere), decimals: 2, language: lang)
                        let pMaxStr = EngineeringFormatting.formatNumber(msp.maxMotorPower400V.value(in: .kilowatt), decimals: 2, language: lang)
                        Text(
                            isRU
                                ? "\(ovMinStr)–\(ovMaxStr) А\(magText) • до \(pMaxStr) кВт (400 В)"
                                : "\(ovMinStr)–\(ovMaxStr) A\(magText) • up to \(pMaxStr) kW (400 V)"
                        )
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)

                        if !analogs.isEmpty {
                            let label = msp.brand == .siemens ? (isRU ? "Аналог ABB: " : "ABB eq.: ") : (isRU ? "Аналог Siemens: " : "Siemens eq.: ")
                            Text(label + analogs.map(\.orderNumber).joined(separator: ", "))
                                .font(.caption2.monospaced())
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }

        if switchgearKindFilter == 0 || switchgearKindFilter == 2 {
            Section(isRU ? "Контакторы AC-3 400 В (\(results.contactors.count))" : "AC-3 Contactors 400 V (\(results.contactors.count))") {
                ForEach(results.contactors, id: \.orderNumber) { cont in
                    let analog = M13ElectricalApparatusCatalog.crossReferenceContactor(for: cont)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(cont.orderNumber)
                                .font(.subheadline.monospaced().weight(.bold))
                            Text(cont.brand.rawValue)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(cont.brand == .siemens ? Color.teal.opacity(0.15) : Color.red.opacity(0.13))
                                .foregroundStyle(cont.brand == .siemens ? .teal : .red)
                                .clipShape(Capsule())
                            Spacer()
                            let lang: ReportLanguage = isRU ? .ru : .en
                            let contIStr = EngineeringFormatting.formatNumber(cont.ratedAC3Current400V.value(in: .ampere), decimals: 0, language: lang)
                            let contPStr = EngineeringFormatting.formatNumber(cont.maxMotorPower400V.value(in: .kilowatt), decimals: 1, language: lang)
                            Text(isRU ? "\(contIStr) А / \(contPStr) кВт" : "\(contIStr) A / \(contPStr) kW")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            #if canImport(UIKit)
                            copyOrderNumberButton(cont.orderNumber, isRU: isRU)
                            #endif
                        }
                        if let analog {
                            let lang: ReportLanguage = isRU ? .ru : .en
                            let analogIStr = EngineeringFormatting.formatNumber(analog.ratedAC3Current400V.value(in: .ampere), decimals: 0, language: lang)
                            let label = cont.brand == .siemens ? (isRU ? "Аналог ABB: " : "ABB eq.: ") : (isRU ? "Аналог Siemens: " : "Siemens eq.: ")
                            Text("\(label)\(analog.orderNumber) (\(analogIStr) \(isRU ? "А" : "A"))")
                                .font(.caption2.monospaced())
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }

        if switchgearKindFilter == 0 || switchgearKindFilter == 3 {
            Section(isRU ? "Дифавтоматы RCBO 30 мА, тип A, C (\(results.rcbos.count))" : "RCBOs 30 mA, Type A, C (\(results.rcbos.count))") {
                ForEach(results.rcbos, id: \.orderNumber) { rcbo in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(rcbo.typeDesignation)
                                .font(.subheadline.weight(.semibold))
                            Text(rcbo.poles)
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.secondary.opacity(0.14))
                                .clipShape(Capsule())
                            Spacer()
                            Text(rcbo.brand.rawValue)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(rcbo.brand == .siemens ? .teal : .red)
                            #if canImport(UIKit)
                            copyOrderNumberButton(rcbo.orderNumber, isRU: isRU)
                            #endif
                        }
                        Text("\(rcbo.orderNumber) • \(rcbo.residualCurrentmA) mA • \(isRU ? "тип" : "Type") \(rcbo.rcdType) • \(rcbo.curve) • \(rcbo.breakingCapacityKA) kA")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    #if canImport(UIKit)
    @ViewBuilder
    private func copyOrderNumberButton(_ orderNumber: String, isRU: Bool) -> some View {
        let isCopied = (copiedOrderNumber == orderNumber)
        Button {
            UIPasteboard.general.string = orderNumber
            AppHaptics.selection()
            copiedOrderNumber = orderNumber
            copyResetTask?.cancel()
            copyResetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled, copiedOrderNumber == orderNumber else { return }
                copiedOrderNumber = nil
            }
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isCopied ? AppTheme.statusValid : .secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isCopied
                ? (isRU ? "Скопировано \(orderNumber)" : "Copied \(orderNumber)")
                : (isRU ? "Скопировать артикул \(orderNumber)" : "Copy part number \(orderNumber)")
        )
    }
    #endif

    // MARK: - Verified Heat Exchanger Series (Güntner / thermofin®)

    @ViewBuilder
    private func heatExchangersSection(isRU: Bool) -> some View {
        let filtered = M04HeatExchangerCatalog.allSeries.filter { series in
            if let role = hxRoleFilter, series.role != role {
                return false
            }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else { return true }
            return series.manufacturer.rawValue.localizedCaseInsensitiveContains(q)
                || series.seriesCode.localizedCaseInsensitiveContains(q)
                || series.summaryRU.localizedCaseInsensitiveContains(q)
                || series.summaryEN.localizedCaseInsensitiveContains(q)
                || series.supportedRefrigerants.contains { $0.rawValue.localizedCaseInsensitiveContains(q) }
        }

        Section {
            Picker(isRU ? "Тип аппарата" : "Exchanger Type", selection: Binding(
                get: { hxRoleFilter },
                set: { hxRoleFilter = $0 }
            )) {
                Text(isRU ? "Все" : "All").tag(M04ExchangerRole?.none)
                Text(isRU ? "Испарители (ВОП)" : "Evaporators").tag(M04ExchangerRole?.some(.evaporator))
                Text(isRU ? "Конденсаторы" : "Condensers").tag(M04ExchangerRole?.some(.condenser))
            }
            .pickerStyle(.segmented)
        } header: {
            Text(isRU ? "Фильтр теплообменников (EN 328 / EN 327)" : "Heat Exchanger Filter (EN 328 / EN 327)")
        }

        Section {
            Text(
                isRU
                    ? "Показаны подтверждённые серии из локальных PDF-каталогов (sources/manifest.json). Номинальная мощность конкретной модели не выдумывается — для точного подбора используйте Güntner GPC или листы thermofin®."
                    : "Verified series metadata from local registered PDFs (sources/manifest.json). Exact model capacities are never fabricated — use Güntner GPC or thermofin® rating sheets."
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            ForEach(filtered) { series in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("\(series.manufacturer.rawValue) \(series.seriesCode)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(series.role == .evaporator ? (isRU ? "Испаритель" : "Evaporator") : (isRU ? "Конденсатор" : "Condenser"))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(series.role == .evaporator ? Color.blue.opacity(0.14) : Color.orange.opacity(0.14))
                            .foregroundStyle(series.role == .evaporator ? .blue : .orange)
                            .clipShape(Capsule())
                    }
                    Text(isRU ? series.summaryRU : series.summaryEN)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text((isRU ? "Хладагенты: " : "Refrigerants: ") + series.supportedRefrigerants.map(\.rawValue).joined(separator: ", "))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.primary)
                    if !series.defrostOptions(isRU: isRU).isEmpty {
                        Text((isRU ? "Оттайка: " : "Defrost: ") + series.defrostOptions(isRU: isRU).joined(separator: ", "))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text("\(series.sourceCitation.documentCode) • SHA: \(String((series.sourceCitation.sha256 ?? "n/a").prefix(12)))…")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 3)
            }
        } header: {
            Text(isRU ? "Серии Güntner и thermofin® (\(filtered.count))" : "Güntner & thermofin® Series (\(filtered.count))")
        }
    }

    @ViewBuilder
    private func catalogTabPill(_ title: String, tab: CatalogSectionTab) -> some View {
        let isActive = selectedTab == tab
        Button {
            AppHaptics.selection()
            selectedTab = tab
        } label: {
            Text(title)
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

    private func humanCategory(_ category: EquipmentSearchCategory, isRU: Bool) -> String {
        switch category {
        case .compressor: return isRU ? "Компрессор" : "Compressor"
        case .secondaryFluid: return isRU ? "Хладоноситель" : "Fluid"
        case .climateStation: return isRU ? "Климат РФ" : "Climate"
        case .foodProduct: return isRU ? "Продукт" : "Product"
        case .copperCable: return isRU ? "Кабель ПУЭ-7" : "Cable"
        }
    }

    private func humanVerification(_ status: String, isRU: Bool) -> String {
        switch status {
        case "verified": return isRU ? "Проверено" : "Verified"
        case "pending_pdf_verification": return isRU ? "Ожидает сверки" : "Pending check"
        default: return status
        }
    }
}
