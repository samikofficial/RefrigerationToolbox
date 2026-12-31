import Foundation

/// Structured section inside a readable engineering handbook article.
public struct HandbookSection: Identifiable, Hashable, Sendable {
    public let id: String
    public let headingRU: String
    public let headingEN: String
    public let bodyRU: String
    public let bodyEN: String
    public let formula: String?
    public let keyTakeawayRU: String?
    public let keyTakeawayEN: String?

    public init(
        id: String,
        headingRU: String,
        headingEN: String,
        bodyRU: String,
        bodyEN: String,
        formula: String? = nil,
        keyTakeawayRU: String? = nil,
        keyTakeawayEN: String? = nil
    ) {
        self.id = id
        self.headingRU = headingRU
        self.headingEN = headingEN
        self.bodyRU = bodyRU
        self.bodyEN = bodyEN
        self.formula = formula
        self.keyTakeawayRU = keyTakeawayRU
        self.keyTakeawayEN = keyTakeawayEN
    }

    public func heading(isRU: Bool) -> String { isRU ? headingRU : headingEN }
    public func body(isRU: Bool) -> String { isRU ? bodyRU : bodyEN }
    public func keyTakeaway(isRU: Bool) -> String? { isRU ? keyTakeawayRU : keyTakeawayEN }
}

/// Complete, practical refrigeration handbook article readable offline inside the app.
public struct HandbookArticle: Identifiable, Hashable, Sendable {
    public let id: String
    public let icon: String
    public let categoryRU: String
    public let categoryEN: String
    public let titleRU: String
    public let titleEN: String
    public let subtitleRU: String
    public let subtitleEN: String
    public let readTimeMinutes: Int
    public let sections: [HandbookSection]
    public let normativeBasis: String

    public func category(isRU: Bool) -> String { isRU ? categoryRU : categoryEN }
    public func title(isRU: Bool) -> String { isRU ? titleRU : titleEN }
    public func subtitle(isRU: Bool) -> String { isRU ? subtitleRU : subtitleEN }
}

/// Curated offline Engineering Handbook (11 field-tested guides).
/// Grounded strictly in standard refrigeration physics and RF/EN norms (zero fabricated data).
public enum EngineeringHandbookContent {
    public static let articles: [HandbookArticle] = [
        // 1. Pressure bar(g) vs bar(a)
        HandbookArticle(
            id: "pressure-bar-guide",
            icon: "gauge.with.dots.needle.33percent",
            categoryRU: "Основы",
            categoryEN: "Basics",
            titleRU: "Давление: бар (изб.) и бар (абс.)",
            titleEN: "Pressure: Gauge bar(g) vs Absolute bar(a)",
            subtitleRU: "Что показывает манометр, откуда берётся минус (вакуум) и почему формулы требуют абсолютное давление",
            subtitleEN: "What manifold gauges read, what vacuum means, and why formulas require absolute pressure",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "p1",
                    headingRU: "Что показывает обычный манометр?",
                    headingEN: "What does a manifold gauge read?",
                    bodyRU: "Когда шланг отсоединён и открыт в атмосферу, стрелка манометра стоит на нуле. Это называется избыточным давлением — бар (изб.) или bar(g). Оно измеряет, на сколько давление в системе ВЫШЕ окружающего воздуха.",
                    bodyEN: "When a gauge is open to ambient air, it reads zero. This is gauge pressure — bar(g) — measuring how far pressure sits ABOVE ambient air.",
                    keyTakeawayRU: "На манометре в работе всегда бар (изб.). Значение ниже нуля (например, −0,3 бар) — это вакуум, давление ниже атмосферного.",
                    keyTakeawayEN: "Field manifold gauges read bar(g). Negative readings (e.g. −0.3 bar) mean vacuum below ambient."
                ),
                HandbookSection(
                    id: "p2",
                    headingRU: "Что такое абсолютное давление?",
                    headingEN: "What is absolute pressure?",
                    bodyRU: "Физические законы, таблицы насыщения P/T и программа CoolProp считают от полного вакуума — где давление равно 0. Такое давление называется абсолютным — бар (абс.) или bar(a). Оно всегда положительное.",
                    bodyEN: "Thermodynamic laws, P/T tables, and CoolProp reference full vacuum (zero pressure). This is absolute pressure — bar(a) — and it is always positive.",
                    formula: "P_абс = P_изб + P_атм  (на уровне моря P_атм = 1,01325 бар)"
                ),
                HandbookSection(
                    id: "p3",
                    headingRU: "Влияние высоты над уровнем моря",
                    headingEN: "Effect of altitude",
                    bodyRU: "В горах воздух реже и атмосферное давление ниже (например, на 900 м P_атм ≈ 0,91 бар). Поэтому один и тот же манометр в горах покажет другое избыточное давление для той же температуры кипения. В Refrigeration Toolbox опорное P_атм задаётся в разделе «Настройки».",
                    bodyEN: "At altitude atmospheric pressure drops (e.g. ~0.91 bar at 900 m), shifting gauge readings for the same boiling temperature. You can adjust active P_atm inside Settings."
                )
            ],
            normativeBasis: "ISO 2533 / СП 131.13330"
        ),

        // 2. Superheat & Subcooling
        HandbookArticle(
            id: "superheat-subcooling-guide",
            icon: "thermometer.medium",
            categoryRU: "Диагностика",
            categoryEN: "Diagnostics",
            titleRU: "Перегрев (SH) и Переохлаждение (SC)",
            titleEN: "Superheat (SH) & Subcooling (SC)",
            subtitleRU: "Пошаговая инструкция замера на объекте и таблица быстрой диагностики неисправностей",
            subtitleEN: "Step-by-step field measurement guide and quick troubleshooting thresholds",
            readTimeMinutes: 4,
            sections: [
                HandbookSection(
                    id: "sh1",
                    headingRU: "Как правильно измерить перегрев (SH)",
                    headingEN: "How to measure superheat (SH)",
                    bodyRU: "1. Измерьте давление на выходе испарителя (или на всасывающем клапане компрессора).\n2. По линейке P/T найдите температуру насыщенного ПАРА (dew, Q=1).\n3. Закрепите контактную термопару на чистой медной трубе рядом с баллоном ТРВ (сверху/сбоку трубы, утеплите от воздуха).\n4. Вычтите температуру росы из температуры трубы.",
                    bodyEN: "1. Read suction pressure at evaporator outlet (or compressor service valve).\n2. Convert pressure to saturated VAPOR temperature (dew, Q=1) using the P/T ruler.\n3. Clamp a clean, insulated pipe sensor beside the TXV bulb.\n4. Subtract dew temperature from pipe temperature.",
                    formula: "SH = T_трубы_всас − T_dew(P_всас)"
                ),
                HandbookSection(
                    id: "sh2",
                    headingRU: "Как читать результат перегрева",
                    headingEN: "Interpreting superheat readings",
                    bodyRU: "• Менее 3 К — ОПАСНО: жидкость может попасть в компрессор (риск гидроудара и вспенивания масла). Причины: переоткрыт ТРВ, грязный испаритель, не работает вентилятор.\n• 5–8 К на выходе испарителя — НОРМА: испаритель работает полностью, компрессор защищён.\n• Более 12 К — ВЫСОКИЙ: испаритель «голодает». Причины: мало хладагента, забит фильтр-осушитель, прикрыт ТРВ.",
                    bodyEN: "• Below 3 K — DANGER: liquid floodback / slugging risk (wide-open TXV, dirty coil, failed fan).\n• 5–8 K at evaporator outlet — NORMAL: full evaporator utilization with compressor protection.\n• Above 12 K — HIGH: starved evaporator (low charge, clogged filter-drier, restricted TXV).",
                    keyTakeawayRU: "Суммарный перегрев на всасывании компрессора (с учётом трубы) обычно составляет 10–20 К.",
                    keyTakeawayEN: "Total suction superheat at the compressor inlet (including line gain) is typically 10–20 K."
                ),
                HandbookSection(
                    id: "sc1",
                    headingRU: "Переохлаждение жидкости (SC)",
                    headingEN: "Liquid subcooling (SC)",
                    bodyRU: "Измеряется на жидкостной линии на выходе конденсатора (или перед ТРВ). Для смесей всегда отсчитывается от температуры насыщенной ЖИДКОСТИ (bubble, Q=0).\n• Менее 1 К — риск вскипания жидкости до ТРВ (пузыри газа в смотровом стекле, потеря холода).\n• 2–5 К — норма для большинства систем с ресивером.\n• Более 8 К (без отдельного переохладителя) — вероятна перезаправка системы.",
                    bodyEN: "Measured on the liquid line leaving the condenser. Always referenced to saturated LIQUID (bubble, Q=0) for blends.\n• Below 1 K — flash gas risk before TXV.\n• 2–5 K — normal for receiver-equipped systems.\n• Above 8 K (without dedicated subcooler) — possible overcharge.",
                    formula: "SC = T_bubble(P_конд) − T_трубы_жидк"
                )
            ],
            normativeBasis: "EN 378 / Полевые рекомендации BITZER и Danfoss"
        ),

        // 3. Zeotropic blends & glide
        HandbookArticle(
            id: "zeotropic-glide-guide",
            icon: "drop.triangle.fill",
            categoryRU: "Хладагенты",
            categoryEN: "Refrigerants",
            titleRU: "Смеси и глайд: R404A, R448A, R449A",
            titleEN: "Zeotropic Blends & Glide: R404A, R448A, R449A",
            subtitleRU: "Почему при одном давлении две температуры и зачем заправлять только жидкой фазой",
            subtitleEN: "Why one pressure gives two temperatures and why liquid-phase charging is mandatory",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "g1",
                    headingRU: "Откуда берётся температурный глайд?",
                    headingEN: "Where does temperature glide come from?",
                    bodyRU: "Зеотропная смесь состоит из нескольких хладагентов с разными температурами кипения. Сначала испаряется более лёгкий компонент (при температуре bubble, Q=0), а последним — более тяжёлый (при температуре dew, Q=1). Разность T_dew − T_bubble называется глайдом.",
                    bodyEN: "Zeotropic blends contain components with different boiling points. Lighter fractions boil first (bubble, Q=0) and heavier fractions last (dew, Q=1). The spread T_dew − T_bubble is temperature glide.",
                    keyTakeawayRU: "У R448A и R449A глайд достигает 4,5–5,5 К. Если перепутать dew и bubble при настройке ТРВ, можно ошибиться в перегреве почти на 5 градусов!",
                    keyTakeawayEN: "R448A and R449A have 4.5–5.5 K glide. Confusing dew and bubble shifts superheat readings by ~5 K!"
                ),
                HandbookSection(
                    id: "g2",
                    headingRU: "Почему заправка только жидкой фазой?",
                    headingEN: "Why charge liquid phase only?",
                    bodyRU: "Если заправлять смесь паром из баллона, первым выйдет более летучий компонент, и состав хладагента в системе изменится (фракционирование). Поэтому баллон со смесями всегда переворачивают вентилем вниз (или используют сифонную трубку) и подают жидкость.",
                    bodyEN: "Charging vapor from a blend cylinder pulls lighter components out first, altering refrigerant composition (fractionation). Always charge zeotropic blends in liquid phase."
                )
            ],
            normativeBasis: "EN 12900 / AHRI 540 / ASHRAE 34"
        ),

        // 4. Thermodynamic cycle & p-h
        HandbookArticle(
            id: "cycle-ph-guide",
            icon: "chart.xyaxis.line",
            categoryRU: "Термодинамика",
            categoryEN: "Thermodynamics",
            titleRU: "Цикл и диаграмма p-h простыми словами",
            titleEN: "Refrigeration Cycle & p-h Diagram",
            subtitleRU: "Четыре точки цикла, расшифровка q₀, Q_k, COP, ηᵢ, ηₑₘ и температуры нагнетания",
            subtitleEN: "The four cycle points, q₀, Q_k, COP, ηᵢ, ηₑₘ, and discharge temperature explained",
            readTimeMinutes: 4,
            sections: [
                HandbookSection(
                    id: "c1",
                    headingRU: "Четыре процесса холодильной машины",
                    headingEN: "Four processes of the vapor-compression cycle",
                    bodyRU: "1 → 2 (Сжатие в компрессоре): давление и температура пара резко растут.\n2 → 3 (Конденсация): горячий пар охлаждается, превращается в жидкость и переохлаждается.\n3 → 4 (Дросселирование в ТРВ): давление резко падает при постоянной энтальпии (h₃ = h₄), часть жидкости вскипает и охлаждает поток.\n4 → 1 (Кипение в испарителе): хладагент забирает тепло из камеры и перегревается.",
                    bodyEN: "1 → 2 (Compression): pressure and vapor temperature rise.\n2 → 3 (Condensation): vapor rejects heat, condenses, and subcools.\n3 → 4 (Expansion/TXV): pressure drops at constant enthalpy (h₃ = h₄).\n4 → 1 (Evaporation): refrigerant absorbs room heat and superheats."
                ),
                HandbookSection(
                    id: "c2",
                    headingRU: "Ключевые формулы баланса",
                    headingEN: "Core energy balance equations",
                    bodyRU: "Удельная холодопроизводительность q₀ показывает, сколько кДж холода даёт 1 кг хладагента. Массовый расход m определяет диаметр труб и размер клапанов. Температура нагнетания t₂ критична для сохранности масла (обычно желательно ≤ 110–120 °C для POE-масел).",
                    bodyEN: "Specific cooling capacity q₀ is kJ removed per kg of refrigerant. Mass flow m sizes piping and valves. Discharge temperature t₂ protects oil stability (typically target ≤ 110–120 °C for POE oils).",
                    formula: "m = Q₀ / q₀   •   Q_k = Q₀ + P_эл   •   COP = Q₀ / P_эл"
                )
            ],
            normativeBasis: "Классический парокомпрессионный цикл / ГОСТ / CoolProp"
        ),

        // 5. Cold room heat load
        HandbookArticle(
            id: "cold-room-load-guide",
            icon: "snowflake",
            categoryRU: "Проектирование",
            categoryEN: "Design",
            titleRU: "Расчёт теплопритоков камеры (СП 109 / СП 131)",
            titleEN: "Cold Room Heat Load (SP 109 / SP 131)",
            subtitleRU: "Из чего складывается нагрузка Q₁–Q₄ и зачем нужны часы работы компрессора",
            subtitleEN: "Understanding Q₁–Q₄ heat gains and compressor daily runtime",
            readTimeMinutes: 4,
            sections: [
                HandbookSection(
                    id: "r1",
                    headingRU: "Четыре слагаемых теплопритока",
                    headingEN: "Four components of heat load",
                    bodyRU: "• Q₁ — трансмиссия через стены, потолок, пол и перегородки (зависит от площади, толщины и λ сэндвич-панелей, солнечного нагрева крыши).\n• Q₂ — теплота продукта (охлаждение и/или замораживание говядины, птицы, рыбы, молочных продуктов или овощей).\n• Q₃ — инфильтрация наружного воздуха при открытии дверей и погрузочных операциях.\n• Q₄ — внутренние источники: освещение, персонал, вентиляторы воздухоохладителей, оттайка и погрузчики.",
                    bodyEN: "• Q₁ — envelope transmission through walls, roof, and floor.\n• Q₂ — product cooling/freezing load (e.g. beef, poultry, fish, dairy, produce).\n• Q₃ — warm air infiltration through doors.\n• Q₄ — internal gains: lighting, personnel, evaporator fans, defrost, forklifts."
                ),
                HandbookSection(
                    id: "r2",
                    headingRU: "Коэффициент рабочего времени и запас",
                    headingEN: "Daily runtime and safety factor",
                    bodyRU: "Холодильная машина не должна работать 24 часа без остановки — нужно время на оттайку испарителя и пиковые температуры. Обычно принимают 16–20 часов работы в сутки. Дополнительно закладывают проектный запас 10–15 %.",
                    bodyEN: "Refrigeration equipment needs headroom for defrost and peak summer days. Designers typically divide daily load by 16–20 runtime hours and add a 10–15% safety factor.",
                    formula: "Q_расч = (ΣQ_суточные / t_раб) × k_зап"
                )
            ],
            normativeBasis: "СП 109.13330 / СП 131.13330.2020"
        ),

        // 6. Compressor selection & envelope
        HandbookArticle(
            id: "compressor-envelope-guide",
            icon: "gearshape.2.fill",
            categoryRU: "Оборудование",
            categoryEN: "Equipment",
            titleRU: "Подбор компрессора и рабочий конверт",
            titleEN: "Compressor Selection & Operating Envelope",
            subtitleRU: "Чем отличается объёмная подача Vₕ от расхода газа V_suc и почему нельзя выходить за границы конверта",
            subtitleEN: "Displacement Vₕ vs suction flow V_suc and why operating envelopes matter",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "ce1",
                    headingRU: "Геометрическая подача и реальный расход",
                    headingEN: "Geometric displacement vs actual suction flow",
                    bodyRU: "Для расчёта цикла нужен объёмный расход пара на всасывании V_suc (м³/ч). Описанный объём цилиндров компрессора Vₕ всегда больше требуемого V_suc из-за потерь в мёртвом пространстве и перетечек (коэффициент подачи λ обычно 0,65–0,85).",
                    bodyEN: "The cycle demands actual suction volume flow V_suc (m³/h). Compressor swept displacement Vₕ must always exceed V_suc due to volumetric efficiency (λ typically 0.65–0.85).",
                    keyTakeawayRU: "Никогда не подбирайте компрессор только по «лошадиным силам» — всегда сверяйте Q₀, P_эл и рабочий конверт для конкретного хладагента.",
                    keyTakeawayEN: "Never size compressors by horsepower alone — always verify Q₀, P_el, and operating envelope for the exact refrigerant."
                ),
                HandbookSection(
                    id: "ce2",
                    headingRU: "Что ограничивает рабочий конверт?",
                    headingEN: "What defines operating envelope limits?",
                    bodyRU: "Верхняя граница (высокая tc) ограничена прочностью, током двигателя (MRA) и температурой нагнетания. Нижняя и левая границы (низкая t₀) — перегревом обмоток и падением плотности пара. Экстраполяция характеристик за пределы конверта производителя запрещена.",
                    bodyEN: "Upper limits (high tc) protect pressure/MRA/discharge temp; lower/left limits (low t₀) prevent motor overheating and low gas density. Extrapolation outside published envelopes is prohibited."
                )
            ],
            normativeBasis: "EN 12900 / AHRI 540 / Документация BITZER, Dorin, Frascold, Copeland"
        ),

        // 7. Piping & oil return
        HandbookArticle(
            id: "piping-oil-return-guide",
            icon: "pipe.and.drop.fill",
            categoryRU: "Монтаж",
            categoryEN: "Installation",
            titleRU: "Трубопроводы: потери ΔP и возврат масла",
            titleEN: "Piping: Pressure Drop (ΔP) & Oil Return",
            subtitleRU: "Компромисс между низким сопротивлением и скоростью подъёма масла в стояках",
            subtitleEN: "Balancing low pressure drop against minimum oil-return velocity in risers",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "pp1",
                    headingRU: "Допустимые потери давления (в эквиваленте ΔT)",
                    headingEN: "Allowable pressure drop (equivalent ΔT)",
                    bodyRU: "• Всасывающая линия: ориентир ≤ 1–2 К. Каждый лишний градус потери — это минус 3–4 % холода.\n• Нагнетание: ≤ 0,5–1 К.\n• Жидкостная линия: ≤ 0,5–1 К (главное — не допустить вскипания жидкости до ТРВ, особенно при подъёме вверх).",
                    bodyEN: "• Suction line: target ≤ 1–2 K equivalent drop.\n• Discharge line: ≤ 0.5–1 K.\n• Liquid line: ≤ 0.5–1 K (prevent flash gas on vertical rises)."
                ),
                HandbookSection(
                    id: "pp2",
                    headingRU: "Правила уклона и стояков для масла",
                    headingEN: "Slopes and vertical risers for oil return",
                    bodyRU: "Горизонтальные участки всасывания укладывают с уклоном к компрессору (не менее 5–10 мм на метр). В вертикальных подъёмных стояках при частичной нагрузке скорость газа может упасть — тогда ставят двойной стояк или маслоподъёмные петли.",
                    bodyEN: "Horizontal suction lines slope toward the compressor (≥ 5–10 mm/m). At part load, vertical risers require proper minimum velocity, oil traps, or double risers."
                )
            ],
            normativeBasis: "EN 378 / Руководство BITZER A-500 / Danfoss"
        ),

        // 8. Safety EN 378
        HandbookArticle(
            id: "safety-en378-guide",
            icon: "shield.checkered",
            categoryRU: "Безопасность",
            categoryEN: "Safety",
            titleRU: "Классы безопасности хладагентов (EN 378)",
            titleEN: "Refrigerant Safety Classes (EN 378)",
            subtitleRU: "Расшифровка A1, A2L, A3 и B2L и главные ограничения по материалам и заправке",
            subtitleEN: "Decoding A1, A2L, A3, and B2L plus key material and charge rules",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "s1",
                    headingRU: "Что означают буквы и цифры",
                    headingEN: "What letters and digits mean",
                    bodyRU: "• A1 (малотоксичные, негорючие): R134a, R404A, R448A, R449A, R410A, R507.\n• A2L (малотоксичные, слабогорючие): R32 — нужен контроль допустимой заправки и вентиляции.\n• A3 (малотоксичные, горючие): R290 (пропан) — строгие лимиты массы и искробезопасная электрика.\n• B2L (токсичные, слабогорючие): R717 (аммиак) — высокая эффективность в пром. системах, но требует спец. мер безопасности.",
                    bodyEN: "• A1 (lower toxicity, non-flammable): R134a, R404A, R448A, R449A, R410A, R507.\n• A2L (mildly flammable): R32 — room charge & ventilation limits apply.\n• A3 (flammable): R290 (propane) — strict charge limits & ATEX-safe components.\n• B2L (higher toxicity, mildly flammable): R717 (ammonia)."
                ),
                HandbookSection(
                    id: "s2",
                    headingRU: "Совместимость материалов с аммиаком (R717)",
                    headingEN: "Material compatibility with ammonia (R717)",
                    bodyRU: "Аммиак R717 вступает в реакцию с медью, латунью и бронзой — особенно при наличии следов влаги. Поэтому в аммиачных контурах применяются только сталь, чугун и совместимый алюминий.",
                    bodyEN: "R717 reacts aggressively with copper, brass, and bronze. Only steel, cast iron, and compatible aluminum are permitted in ammonia circuits."
                )
            ],
            normativeBasis: "EN 378 / ASHRAE 34 / ГОСТ EN 378"
        ),

        // 9. Electrical PUE-7 & TR TS 032
        HandbookArticle(
            id: "electrical-pue7-guide",
            icon: "bolt.shield.fill",
            categoryRU: "Электрика и нормы",
            categoryEN: "Electrical & Norms",
            titleRU: "Электрика (ПУЭ-7) и сосуды (ТР ТС 032)",
            titleEN: "Electrical (PUE-7) & Pressure Vessels (TR TS 032)",
            subtitleRU: "MRA против LRA, выбор защиты и проверка категории жидкостного ресивера по PS·V",
            subtitleEN: "MRA vs LRA, protection sizing, and receiver category via PS·V",
            readTimeMinutes: 3,
            sections: [
                HandbookSection(
                    id: "el1",
                    headingRU: "MRA и LRA при выборе кабеля и защиты",
                    headingEN: "MRA and LRA for cable and protection sizing",
                    bodyRU: "Максимальный рабочий ток MRA определяет минимальное сечение медного кабеля (по ПУЭ-7) и уставку теплового реле / автомата. Пусковой ток LRA нужен для проверки просадки напряжения и выбора характеристики расцепителя.",
                    bodyEN: "Maximum operating current (MRA) sets copper cable gauge (PUE-7) and overload relay setting. Locked rotor current (LRA) checks startup voltage dip and breaker trip curve."
                ),
                HandbookSection(
                    id: "el2",
                    headingRU: "Сосуды под давлением: правило PS·V",
                    headingEN: "Pressure vessels: the PS·V rule",
                    bodyRU: "Категория ресивера по ТР ТС 032/2013 определяется произведением расчётного избыточного давления PS (бар изб.) на внутренний объём V (л) и группой среды: Группа 1 (горючие/токсичные — например, R290, R32, R717) или Группа 2 (A1 — R134a, R404A, R448A, R449A).",
                    bodyEN: "Vessel compliance category under TR TS 032/2013 depends on design gauge pressure PS (bar(g)) × volume V (L) and fluid hazard Group 1 (flammable/toxic) vs Group 2 (A1)."
                )
            ],
            normativeBasis: "ПУЭ-7 / ТР ТС 032/2013 / BITZER KP-101-2-RUS"
        ),
        // 10. Siemens & ABB Switchgear
        HandbookArticle(
            id: "siemens-abb-switchgear-guide",
            icon: "bolt.shield",
            categoryRU: "Электрика",
            categoryEN: "Electrical",
            titleRU: "Электрика щита: Siemens и ABB (3RV/MS, 3RT/AF, дифавтоматы)",
            titleEN: "Panel Switchgear: Siemens & ABB (3RV/MS, 3RT/AF, RCBO)",
            subtitleRU: "Расшифровка 3RV1041-4JA10 → 3RV2041-4JA10, подбор контакторов AC-3 для DOL/PW/Y-Δ и правила выбора дифавтоматов 30 мА",
            subtitleEN: "Decoding 3RV1041-4JA10 → 3RV2041-4JA10, AC-3 contactor sizing for DOL/PW/Y-Δ, and 30 mA RCBO rules",
            readTimeMinutes: 4,
            sections: [
                HandbookSection(
                    id: "sw1",
                    headingRU: "Автоматы защиты двигателя: 3RV1041 → 3RV2041 и ABB MS",
                    headingEN: "Motor Starter Protectors: 3RV1041 → 3RV2041 & ABB MS",
                    bodyRU: "Старая серия Siemens 3RV1041 (например, 3RV1041-4JA10, типоразмер S3, 45–63 А, отсечка 819 А, класс расцепления 10) полностью заменена на актуальную серию 3RV2041-4JA10 с теми же уставками. В линейке ABB аналогичные задачи закрывают автоматы MS132 (0,1–32 А) и MS165 (30–80 А).",
                    bodyEN: "Legacy Siemens 3RV1041 (e.g. 3RV1041-4JA10, frame S3, 45–63 A, magnetic trip 819 A, Class 10) is succeeded by 3RV2041-4JA10 with identical overload range. ABB equivalents are MS132 (0.1–32 A) and MS165 (30–80 A).",
                    keyTakeawayRU: "Тепловая уставка на шкале автомата выставляется точно по рабочему току I_ном / MRA двигателя.",
                    keyTakeawayEN: "Set the thermal dial directly to the motor running current (FLA / MRA)."
                ),
                HandbookSection(
                    id: "sw2",
                    headingRU: "Контакторы AC-3 (Siemens 3RT20 и ABB AF)",
                    headingEN: "AC-3 Contactors (Siemens 3RT20 & ABB AF)",
                    bodyRU: "Для компрессоров и двигателей контакторы выбирают строго по категории AC-3 при 400 В. При прямом пуске (DOL) нужен 1 контактор ≥ I_раб. При пуске по схеме разделённых обмоток (Part-Winding) — 2 контактора, каждый ≥ 60 % MRA. При пуске звезда-треугольник (Y-Δ) — 3 контактора (линейный и треугольника ≥ I / √3).",
                    bodyEN: "Compressor and motor contactors must be sized for AC-3 at 400 V. DOL needs 1 contactor ≥ I_run. Part-Winding needs 2 contactors each ≥ 60% MRA. Star-Delta (Y-Δ) needs 3 contactors (main/delta ≥ I / √3).",
                    formula: "DOL: 1 × I_e ≥ I_раб   |   PW: 2 × I_e ≥ 0,6 · MRA   |   Y-Δ: 3 × I_e ≥ I_раб / √3"
                ),
                HandbookSection(
                    id: "sw3",
                    headingRU: "Дифавтоматы (RCBO 30 мА, тип A, C) и запрет на VFD",
                    headingEN: "RCBOs (30 mA, Type A, C) and VFD Type B rule",
                    bodyRU: "Дифавтоматы 30 мА типа A с характеристикой C (Siemens 5SU1 1P+N, ABB DS201 1P+N и DS203NC 3P+N) применяются для защиты линий ТЭНов оттайки, обогрева поддона/рамки, освещения и розеток во влажных зонах. Для линий с частотным преобразователем (VFD) тип A НЕПРИГОДЕН — возможная постоянная составляющая тока утечки «ослепляет» расцепитель; применяйте УЗО типа B либо фиксированное подключение согласно IEC 61800-5-1 и ПУЭ-7.",
                    bodyEN: "30 mA Type A Curve C RCBOs (Siemens 5SU1 1P+N, ABB DS201 1P+N / DS203NC 3P+N) protect defrost heaters, drain/frame heaters, lighting, and wet-zone auxiliaries. Never use Type A on VFD circuits (smooth DC fault currents can blind it); use Type B RCD or fixed wiring per IEC 61800-5-1 / PUE-7."
                )
            ],
            normativeBasis: "Siemens IC 10 / LV 10 • ABB MS/AF/DS • IEC 60947-4-1 • IEC 61800-5-1 • ПУЭ-7"
        ),
        // 11. EN 328 / EN 327 Heat Exchanger Selection (Güntner & thermofin®)
        HandbookArticle(
            id: "en328-en327-hx-selection-guide",
            icon: "wind.snow",
            categoryRU: "Теплообменники",
            categoryEN: "Heat Exchangers",
            titleRU: "Подбор ВОП и конденсаторов: EN 328, EN 327, Güntner и thermofin®",
            titleEN: "Air Cooler & Condenser Sizing: EN 328, EN 327, Güntner & thermofin®",
            subtitleRU: "Правило расчёта DT1 от входа воздуха, шаг ламелей по температуре камеры и совместимость серий с R717 (NH₃)",
            subtitleEN: "Inlet-air DT1 rule, fin spacing by room temperature, and strict R717 (NH₃) series compatibility",
            readTimeMinutes: 4,
            sections: [
                HandbookSection(
                    id: "hx1",
                    headingRU: "Стандартные режимы EN 328 (SC1–SC4) и EN 327",
                    headingEN: "EN 328 (SC1–SC4) and EN 327 standard rating points",
                    bodyRU: "В обоих стандартах перепад DT1 считается строго от температуры воздуха НА ВХОДЕ в теплообменник: для воздухоохладителя DT1 = T_возд.вх − t₀ (SC1: +10/0 °C, DT1 = 10 К; SC2: 0/−8 °C, DT1 = 8 К; SC3: −18/−25 °C, DT1 = 7 К; SC4: −25/−31 °C, DT1 = 6 К), а для конденсатора EN 327 — DT1 = t_c − T_возд.вх (стандарт +40/+25 °C, DT1 = 15 К). Использование температуры воздуха на выходе вместо входа грубо искажает требуемую номинальную мощность.",
                    bodyEN: "In both standards, DT1 is always measured relative to INLET air temperature: evaporator DT1 = T_air,in − t₀ (SC1: +10/0 °C, 10 K; SC2: 0/−8 °C, 8 K; SC3: −18/−25 °C, 7 K; SC4: −25/−31 °C, 6 K), condenser EN 327 DT1 = t_c − T_air,in (standard +40/+25 °C, 15 K). Using outlet air temperature severely distorts nominal capacity.",
                    formula: "Q_nom_eq = Q_site · (DT1_std / DT1_site) / (ρ_air / ρ₀)"
                ),
                HandbookSection(
                    id: "hx2",
                    headingRU: "Шаг ламелей и выбор способа оттайки",
                    headingEN: "Fin spacing and defrost selection",
                    bodyRU: "Для среднетемпературных камер хранения при T ≥ +2 °C обычно применяют шаг ламелей 4 мм (воздушная оттайка). В диапазоне от −10 °C до +2 °C рекомендуется шаг 6–7 мм с электрооттайкой. В морозильных камерах (T < −10 °C) нужен увеличенный шаг 7–10 мм, чтобы предотвратить быстрое перемерзание блока и сохранить расход воздуха.",
                    bodyEN: "For medium-temperature rooms (T ≥ +2 °C), 4 mm fin spacing with air defrost is typical. From −10 °C to +2 °C, use 6–7 mm with electric defrost. Below −10 °C, specify 7–10 mm to avoid rapid frost bridging and maintain airflow.",
                    keyTakeawayRU: "Слишком большой DT1 (> 12 К для ВОП) ускоряет обмерзание и усушку продукции.",
                    keyTakeawayEN: "Excessive evaporator DT1 (> 12 K) accelerates frosting and product dehydration."
                ),
                HandbookSection(
                    id: "hx3",
                    headingRU: "Совместимость серий Güntner и thermofin® с хладагентами",
                    headingEN: "Güntner & thermofin® refrigerant compatibility",
                    bodyRU: "Серии Güntner GACC RX (коммерческие кубические ВОП), GHN.2 (промышленные ВОП) и GVD (V-конденсаторы) в локальной документации рассчитаны на ГФУ-хладагенты группы L1/A1 (R134a, R404A, R507, R448A, R449A) и НЕ предназначены для аммиака R717. Для систем с R717 (NH₃) и R290 выбирайте специализированные промышленные аппараты (например, линейку thermofin® с исполнением под NH₃) — медные трубки несовместимы с аммиаком.",
                    bodyEN: "Documented Güntner GACC RX, GHN.2, and GVD series cover L1/A1 HFC refrigerants (R134a, R404A, R507, R448A, R449A) and are NOT rated for R717 (NH₃). For ammonia or R290, select dedicated industrial series (e.g., thermofin® NH₃ line) — copper coils are incompatible with ammonia."
                )
            ],
            normativeBasis: "EN 328 • EN 327 • Güntner GACC RX / GHN.2 / GVD • thermofin® ISO 9001 / AD 2000 HP0"
        )
    ]

    public static func categories(isRU: Bool) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for article in articles {
            let cat = article.category(isRU: isRU)
            if seen.insert(cat).inserted {
                result.append(cat)
            }
        }
        return result
    }
}
