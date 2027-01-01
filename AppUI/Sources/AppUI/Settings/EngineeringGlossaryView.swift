import SwiftUI

/// Searchable RU/EN engineering reference glossary explaining core refrigeration standards
/// and invariants enforced by Refrigeration Toolbox (`AGENTS.md`).
public struct EngineeringGlossaryView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var searchText: String = ""

    public struct GlossaryItem: Identifiable, Hashable {
        public let id: String
        public let term: String
        public let categoryRU: String
        public let categoryEN: String
        public let explanationRU: String
        public let explanationEN: String
    }

    public static let items: [GlossaryItem] = [
        GlossaryItem(
            id: "pressure-scales",
            term: "bar(a) vs bar(g) / бар(а) и бар(и)",
            categoryRU: "Единицы измерения",
            categoryEN: "Units",
            explanationRU: "bar(a) — абсолютное давление (от вакуума, всегда > 0). bar(g) — манометрическое (относительно атмосферного P_атм, по умолчанию 1,01325 бар(а)). Все внутренние расчёты выполняются строго в абсолютном давлении bar(a).",
            explanationEN: "bar(a) is absolute pressure (relative to vacuum, always > 0). bar(g) is gauge pressure relative to active atmospheric pressure (default 1.01325 bar(a)). All internal calculations strictly use absolute pressure bar(a)."
        ),
        GlossaryItem(
            id: "bubble-dew-glide",
            term: "bubblePoint / dewPoint / midpoint / glide",
            categoryRU: "Термодинамика смесей",
            categoryEN: "Mixture Thermodynamics",
            explanationRU: "Для зеотропных смесей (R404A, R448A, R449A) температура насыщенной жидкости Q=0 (bubble) ниже температуры насыщенного пара Q=1 (dew). Разность называется температурным глайдом (ΔT). Перегрев (SH) считается от dew, переохлаждение (SC) — от bubble.",
            explanationEN: "For zeotropic blends (R404A, R448A, R449A), saturated liquid Q=0 (bubble) is cooler than saturated vapor Q=1 (dew). Their difference is temperature glide (ΔT). Superheat (SH) references dew; subcooling (SC) references bubble."
        ),
        GlossaryItem(
            id: "en12900-ahri540",
            term: "EN 12900 vs AHRI 540",
            categoryRU: "Стандарты испытаний",
            categoryEN: "Rating Standards",
            explanationRU: "Европейский (EN 12900) и североамериканский (AHRI 540) стандарты рейтинговых полиномов компрессоров. EN 12900 использует SI (°C, W, 20 °C газ на всасывании / 10 K SH), AHRI 540 — часто °F и Btu/h. Смешение стандартов без конвертации единиц запрещено.",
            explanationEN: "European (EN 12900) and North American (AHRI 540) compressor polynomial standards. EN 12900 uses SI (°C, W); AHRI 540 often uses °F and Btu/h. Mixing standards without explicit unit/reference conversion is prohibited."
        ),
        GlossaryItem(
            id: "en378-safety",
            term: "EN 378 / ASHRAE 34 (A1 / A2L / A3 / B2L)",
            categoryRU: "Безопасность",
            categoryEN: "Safety",
            explanationRU: "A1 — негорючие, малотоксичные (R134a, R404A, R448A, R449A, R410A, R507). A2L — слабогорючие (R32). A3 — горючие углеводороды (R290). B2L — токсичные/слабогорючие (R717, несовместим с медью и латунью).",
            explanationEN: "A1: non-flammable, lower toxicity (R134a, R404A, R448A, R449A, R410A, R507). A2L: mildly flammable (R32). A3: flammable (R290). B2L: higher toxicity, mildly flammable (R717 ammonia — copper/brass incompatible)."
        ),
        GlossaryItem(
            id: "tr-ts-032",
            term: "ТР ТС 032/2013 (PS·V)",
            categoryRU: "Сосуды под давлением",
            categoryEN: "Pressure Vessels",
            explanationRU: "Технический регламент Таможенного союза о безопасности оборудования, работающего под избыточным давлением. Категория ресивера определяется произведением расчётного манометрического давления PS (бар(и)) на объём V (л) и группой среды (1 или 2).",
            explanationEN: "Customs Union regulation for pressurized equipment safety. Vessel category depends on design gauge pressure PS (bar(g)) × volume V (L) and fluid hazard group (Group 1 or 2)."
        ),
        GlossaryItem(
            id: "pue7-mra-lra",
            term: "ПУЭ-7: MRA vs LRA",
            categoryRU: "Электрика",
            categoryEN: "Electrical",
            explanationRU: "MRA — максимальный рабочий ток (используется для выбора кабеля и тепловой защиты; при 380 В не снижается!). LRA — пусковой ток заторможенного ротора (при 380 В масштабируется по примечанию 4 BITZER KP-101-2-RUS).",
            explanationEN: "MRA is Maximum Operating Current (sizes cables & overloads; never derated downward at 380 V). LRA is Locked Rotor Current (voltage-scaled per BITZER KP-101-2-RUS footnote 4)."
        ),
        GlossaryItem(
            id: "rmrs-marine",
            term: "РМРС (Часть VII / XII)",
            categoryRU: "Судовые установки",
            categoryEN: "Marine Rules",
            explanationRU: "Правила Российского морского регистра судоходства: крен (статич. 15° / динамич. 22,5°), дифферент (5° / 7,5°), забортная вода (+32 °C / +35 °C тропики), обязательная коррозионная стойкость трубок (CuNi 90/10, 70/30, титан) и резервирование компрессоров/насосов.",
            explanationEN: "Russian Maritime Register of Shipping rules: roll (15° static / 22.5° dynamic), trim (5° / 7.5°), seawater (+32 °C / +35 °C tropical), mandatory seawater-resistant condenser tubes (CuNi 90/10, 70/30, titanium), and standby redundancy."
        )
    ]

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let filtered = filteredItems(isRU: isRU)

        List {
            ForEach(filtered) { item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(item.term)
                            .font(.headline)
                        Spacer()
                    }
                    Text(isRU ? item.categoryRU : item.categoryEN)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.12))
                        .clipShape(Capsule())
                    Text(isRU ? item.explanationRU : item.explanationEN)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $searchText, prompt: isRU ? "Поиск термина или стандарта" : "Search term or standard")
        .navigationTitle(isRU ? "Глоссарий инженера" : "Engineering Glossary")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func filteredItems(isRU: Bool) -> [GlossaryItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Self.items }
        return Self.items.filter { item in
            item.term.localizedCaseInsensitiveContains(q)
                || item.categoryRU.localizedCaseInsensitiveContains(q)
                || item.categoryEN.localizedCaseInsensitiveContains(q)
                || item.explanationRU.localizedCaseInsensitiveContains(q)
                || item.explanationEN.localizedCaseInsensitiveContains(q)
        }
    }
}
