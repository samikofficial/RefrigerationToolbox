import Foundation

/// Structured plain-language explanation for a single refrigeration parameter.
/// Pure presentation data — never participates in calculations.
public struct ParameterHelp: Sendable, Hashable {
    public let titleRU: String
    public let titleEN: String
    public let summaryRU: String
    public let summaryEN: String
    public let typicalRangeRU: String?
    public let typicalRangeEN: String?
    public let engineeringNoteRU: String?
    public let engineeringNoteEN: String?

    public init(
        titleRU: String,
        titleEN: String,
        summaryRU: String,
        summaryEN: String,
        typicalRangeRU: String? = nil,
        typicalRangeEN: String? = nil,
        engineeringNoteRU: String? = nil,
        engineeringNoteEN: String? = nil
    ) {
        self.titleRU = titleRU
        self.titleEN = titleEN
        self.summaryRU = summaryRU
        self.summaryEN = summaryEN
        self.typicalRangeRU = typicalRangeRU
        self.typicalRangeEN = typicalRangeEN
        self.engineeringNoteRU = engineeringNoteRU
        self.engineeringNoteEN = engineeringNoteEN
    }

    public func title(isRU: Bool) -> String { isRU ? titleRU : titleEN }
    public func summary(isRU: Bool) -> String { isRU ? summaryRU : summaryEN }
    public func typicalRange(isRU: Bool) -> String? { isRU ? typicalRangeRU : typicalRangeEN }
    public func engineeringNote(isRU: Bool) -> String? { isRU ? engineeringNoteRU : engineeringNoteEN }
}

/// Centralized RU/EN help catalog explaining every engineering symbol, unit, and standard shown in the UI.
public enum EngineeringHelpCatalog {
    public static let pressureScale = ParameterHelp(
        titleRU: "Давление: бар (изб.) и бар (абс.)",
        titleEN: "Pressure: Gauge bar(g) vs Absolute bar(a)",
        summaryRU: "Обычный манометр показывает избыточное давление — бар (изб.) относительно окружающего воздуха (на открытом воздухе стрелка на 0). Абсолютное давление — бар (абс.) отсчитывается от полного вакуума: P_абс = P_изб + P_атм. Отрицательное бар (изб.) означает вакуум.",
        summaryEN: "A standard manifold gauge displays gauge pressure bar(g) relative to ambient air (0 in open air). Absolute pressure bar(a) is referenced to full vacuum: P_abs = P_gauge + P_atm. Negative bar(g) indicates vacuum.",
        typicalRangeRU: "На уровне моря P_атм ≈ 1,01325 бар (абс.). Пример: 3,29 бар (изб.) = 4,31 бар (абс.).",
        typicalRangeEN: "At sea level P_atm ≈ 1.01325 bar(a). Example: 3.29 bar(g) = 4.31 bar(a).",
        engineeringNoteRU: "Все термодинамические таблицы, полиномы и CoolProp считают строго в абсолютном давлении бар (абс.). В приложении перевод выполняется автоматически через P_атм, выбранное в «Настройках».",
        engineeringNoteEN: "All thermodynamic tables, polynomials, and CoolProp strictly compute in absolute bar(a). Conversion is handled automatically using the active P_atm from Settings."
    )

    public static let temperatureReference = ParameterHelp(
        titleRU: "Опорная температура смеси",
        titleEN: "Mixture Saturation Reference",
        summaryRU: "Чистые хладагенты (R134a, R32, R290, R717) кипят и конденсируются при одной температуре. Зеотропные смеси (R404A, R448A, R449A) при одном давлении имеют две температуры: начала кипения жидкости — bubble (Q=0), и конца кипения / росы пара — dew (Q=1). Разница между ними называется температурным глайдом.",
        summaryEN: "Pure refrigerants (R134a, R32, R290, R717) boil and condense at one temperature. Zeotropic blends (R404A, R448A, R449A) have two saturation temperatures at the same pressure: liquid bubble point (Q=0) and vapor dew point (Q=1). The difference is temperature glide.",
        typicalRangeRU: "Глайд при −10 °C: R404A ≈ 0,5 К • R448A / R449A ≈ 4,5–5,5 К • R410A ≈ 0,1 К.",
        typicalRangeEN: "Glide at −10 °C: R404A ≈ 0.5 K • R448A / R449A ≈ 4.5–5.5 K • R410A ≈ 0.1 K.",
        engineeringNoteRU: "Перегрев (SH) всегда считают от температуры пара (dew, Q=1). Переохлаждение (SC) — от температуры жидкости (bubble, Q=0). Для рейтингов EN 12900 указывается точка привязки производителя.",
        engineeringNoteEN: "Superheat (SH) is always referenced to dew (Q=1). Subcooling (SC) is referenced to bubble (Q=0). Always check manufacturer reference points (EN 12900 / AHRI 540)."
    )

    public static let evaporatingTemp = ParameterHelp(
        titleRU: "Температура кипения (t₀)",
        titleEN: "Evaporating Temperature (t₀)",
        summaryRU: "Температура, при которой хладагент кипит внутри испарителя и забирает тепло из камеры или охлаждаемой среды. Обычно она на 6–10 °C ниже температуры воздуха в камере.",
        summaryEN: "Temperature at which refrigerant boils inside the evaporator to absorb heat. Typically 6–10 K below the cold room air temperature.",
        typicalRangeRU: "Охлаждение (0…+4 °C в камере): t₀ ≈ −8…−10 °C • Заморозка (−18…−22 °C): t₀ ≈ −28…−32 °C • Кондиц.: +2…+7 °C.",
        typicalRangeEN: "MT (0…+4 °C room): t₀ ≈ −8…−10 °C • LT (−18…−22 °C): t₀ ≈ −28…−32 °C • AC: +2…+7 °C.",
        engineeringNoteRU: "Снижение t₀ на 1 °C уменьшает холодопроизводительность компрессора примерно на 3–4 % и повышает риск обмерзания воздухоохладителя.",
        engineeringNoteEN: "Lowering t₀ by 1 K reduces compressor capacity by roughly 3–4% and increases frosting risk."
    )

    public static let condensingTemp = ParameterHelp(
        titleRU: "Температура конденсации (tc)",
        titleEN: "Condensing Temperature (tc)",
        summaryRU: "Температура, при которой горячий пар хладагента превращается в жидкость в конденсаторе, отдавая тепло наружному воздуху или воде. Обычно на 10–15 °C выше температуры наружного воздуха.",
        summaryEN: "Temperature at which refrigerant vapor condenses into liquid in the condenser, rejecting heat to ambient air or water. Typically 10–15 K above ambient.",
        typicalRangeRU: "Умеренный климат летом: +35…+45 °C • Жаркий климат: +45…+55 °C • Водяной конденсатор: +30…+40 °C.",
        typicalRangeEN: "Temperate summer: +35…+45 °C • Hot ambient: +45…+55 °C • Water-cooled: +30…+40 °C.",
        engineeringNoteRU: "Повышение tc на 1 °C снижает энергоэффективность (COP) на 2–3 % и повышает давление нагнетания. Грязный конденсатор — самая частая причина аварий по высокому давлению (HP).",
        engineeringNoteEN: "Raising tc by 1 K lowers COP by ~2–3% and increases discharge pressure. Fouled condensers are the #1 cause of high-pressure (HP) trips."
    )

    public static let superheat = ParameterHelp(
        titleRU: "Перегрев пара (SH)",
        titleEN: "Superheat (SH)",
        summaryRU: "На сколько градусов пар на выходе из испарителя (или на всасывании компрессора) теплее температуры насыщенного пара (dew). Главная защита компрессора от попадания жидкого хладагента (гидроудара).",
        summaryEN: "How many Kelvin the vapor at the evaporator outlet (or compressor suction) is warmer than saturated vapor (dew). Primary protection against liquid slugging.",
        typicalRangeRU: "Норма на выходе испарителя: 5–8 К • На всасывании компрессора (с линией): 10–20 К.",
        typicalRangeEN: "Normal at evaporator outlet: 5–8 K • At compressor suction (with line): 10–20 K.",
        engineeringNoteRU: "SH < 3 К — опасный риск гидроудара компрессора. SH > 12 К — испаритель «недолит» (мало заправки или закрыт ТРВ), падает мощность и растёт температура нагнетания.",
        engineeringNoteEN: "SH < 3 K risks liquid slugging. SH > 12 K indicates a starved evaporator (low charge or restricted TXV), reducing capacity and raising discharge temperature."
    )

    public static let subcooling = ParameterHelp(
        titleRU: "Переохлаждение жидкости (SC)",
        titleEN: "Subcooling (SC)",
        summaryRU: "На сколько градусов жидкий хладагент на выходе из конденсатора холоднее температуры начала кипения жидкости (bubble). Гарантирует, что к ТРВ подходит сплошная жидкость без пузырьков пара.",
        summaryEN: "How many Kelvin the liquid refrigerant leaving the condenser is cooler than saturated liquid (bubble). Ensures solid liquid enters the expansion valve without flash gas.",
        typicalRangeRU: "Норма для систем с ресивером: 2–5 К • С регенеративным ТО или переохладителем: 5–12 К.",
        typicalRangeEN: "Normal with receiver: 2–5 K • With dedicated subcooler / IHX: 5–12 K.",
        engineeringNoteRU: "SC < 1 К — риск вскипания жидкости перед ТРВ (появляются пузыри, падает холод). Слишком высокий SC (> 8 К) без переохладителя часто означает перезаправку системы.",
        engineeringNoteEN: "SC < 1 K risks flash gas before the expansion valve. Very high SC (> 8 K) without a subcooler often signals refrigerant overcharge."
    )

    public static let coolingCapacity = ParameterHelp(
        titleRU: "Холодопроизводительность (Q₀)",
        titleEN: "Cooling Capacity (Q₀)",
        summaryRU: "Количество теплоты, которое установка должна забирать из камеры, продукта или чиллера за одну секунду. Измеряется в киловаттах (кВт).",
        summaryEN: "Rate of heat removal required from the cold room, product, or chilled loop, measured in kilowatts (kW).",
        typicalRangeRU: "Магазинная камера: 2–15 кВт • Пром. склад: 20–150 кВт • Централь / чиллер: 50–500+ кВт.",
        typicalRangeEN: "Retail cold room: 2–15 kW • Warehouse: 20–150 kW • Rack / chiller: 50–500+ kW.",
        engineeringNoteRU: "При переводе в тепловую нагрузку конденсатора всегда добавляется электрическая мощность компрессора: Q_k ≈ Q₀ + P_эл (для герметичных/полугерметичных).",
        engineeringNoteEN: "Condenser heat rejection adds compressor electrical input to cooling load: Q_k ≈ Q₀ + P_el (for hermetic/semi-hermetic compressors)."
    )

    public static let suctionLineSuperheat = ParameterHelp(
        titleRU: "Вредный перегрев линии всасывания",
        titleEN: "Suction Line Superheat",
        summaryRU: "Дополнительный нагрев газа на пути от испарителя к компрессору (в тёплом машинном отделении или при плохой изоляции трубы). Этот нагрев не даёт полезного холода.",
        summaryEN: "Extra vapor heating along the suction pipe between evaporator outlet and compressor inlet. Does not add useful cooling inside the room.",
        typicalRangeRU: "Хорошая изоляция (19–32 мм): 2–5 К • Слабая изоляция или длинная трасса: 8–15 К.",
        typicalRangeEN: "Well-insulated pipe: 2–5 K • Long or poorly insulated run: 8–15 K.",
        engineeringNoteRU: "Вредный перегрев снижает плотность пара (падает массовый расход и мощность) и повышает температуру нагнетания компрессора.",
        engineeringNoteEN: "Unuseful suction superheat lowers vapor density (reducing mass flow/capacity) and raises discharge temperature."
    )

    public static let isentropicEfficiency = ParameterHelp(
        titleRU: "Изоэнтропный КПД сжатия (ηᵢ)",
        titleEN: "Isentropic Efficiency (ηᵢ)",
        summaryRU: "Показывает, насколько близко реальное сжатие газа в компрессоре к идеальному (без трения, перетечек и теплопотерь). Чем выше ηᵢ, тем меньше нагрев нагнетания и расход энергии.",
        summaryEN: "Ratio of ideal (isentropic) compression work to actual gas compression work inside the cylinder/screws.",
        typicalRangeRU: "Поршневые: 62–78 % • Винтовые: 68–80 % • Спиральные (scroll): 65–76 %.",
        typicalRangeEN: "Reciprocating: 62–78% • Screw: 68–80% • Scroll: 65–76%.",
        engineeringNoteRU: "В «Быстром» режиме подставляется стандартное значение методики; в «Подробном» введите значение из расчёта производителя компрессора.",
        engineeringNoteEN: "Fast mode uses a standard normative estimate; Detailed mode accepts the exact value from manufacturer selection software."
    )

    public static let electromechanicalEfficiency = ParameterHelp(
        titleRU: "Электромеханический КПД (ηₑₘ)",
        titleEN: "Electromechanical Efficiency (ηₑₘ)",
        summaryRU: "Учитывает потери в электродвигателе, подшипниках и механике компрессора. Связывает работу сжатия газа с реальным потреблением из розетки/щита.",
        summaryEN: "Accounts for electric motor, bearing, and mechanical friction losses between shaft/gas work and electrical input.",
        typicalRangeRU: "Полугерметичные: 85–92 % • Крупные промышленные двигатели: 90–95 %.",
        typicalRangeEN: "Semi-hermetic: 85–92% • Large industrial motors: 90–95%.",
        engineeringNoteRU: "При ηₑₘ = 90 % из 10 кВт электроэнергии на сжатие газа идёт 9 кВт, а 1 кВт превращается в тепло двигателя (у полугерметичных — отводится в газ всасывания).",
        engineeringNoteEN: "At 90%, 9 kW drives gas compression and 1 kW becomes motor heat (absorbed by suction gas in semi-hermetic models)."
    )

    public static let cop = ParameterHelp(
        titleRU: "Холодильный коэффициент (COP)",
        titleEN: "Coefficient of Performance (COP)",
        summaryRU: "Показывает эффективность установки: сколько киловатт холода (Q₀) вы получаете на 1 кВт затраченной электроэнергии (P_эл).",
        summaryEN: "Energy efficiency ratio: kilowatts of cooling (Q₀) delivered per kilowatt of electrical input (P_el).",
        typicalRangeRU: "Заморозка (−30/+40 °C): 1,2–2,0 • Охлаждение (−10/+40 °C): 2,2–3,2 • Кондиц. (+5/+40 °C): 3,5–5,0.",
        typicalRangeEN: "LT (−30/+40 °C): 1.2–2.0 • MT (−10/+40 °C): 2.2–3.2 • AC (+5/+40 °C): 3.5–5.0.",
        engineeringNoteRU: "Формула: COP = Q₀ / P_эл. Чем меньше разница температур (tc − t₀), тем выше COP и ниже счета за электричество.",
        engineeringNoteEN: "Formula: COP = Q₀ / P_el. Smaller temperature lift (tc − t₀) produces higher COP and lower power bills."
    )

    public static let mraLra = ParameterHelp(
        titleRU: "Токи MRA и LRA (ПУЭ-7)",
        titleEN: "MRA vs LRA Currents (PUE-7)",
        summaryRU: "MRA — максимальный рабочий ток компрессора в самой тяжёлой точке конверта. По нему выбирают сечение кабеля и тепловую защиту. LRA — пусковой ток заторможенного ротора в момент включения (в 4–6 раз выше рабочего).",
        summaryEN: "MRA is Maximum Operating Current used for cable and overload sizing. LRA is Locked Rotor Current drawn during startup (typically 4–6× operating current).",
        typicalRangeRU: "MRA задаёт номинал автомата/теплового реле; LRA проверяется на просадку напряжения сети.",
        typicalRangeEN: "MRA drives cable/breaker sizing; LRA is checked for voltage dip during direct-on-line start.",
        engineeringNoteRU: "По ПУЭ-7 и примечаниям BITZER KP-101-2-RUS, MRA при 380 В не снижается относительно 400 В.",
        engineeringNoteEN: "Per PUE-7 and BITZER KP-101-2-RUS footnotes, MRA is never derated downward at 380 V vs 400 V."
    )

    public static let pipingDeltaP = ParameterHelp(
        titleRU: "Потери давления (ΔP) и возврат масла",
        titleEN: "Pressure Drop (ΔP) & Oil Return",
        summaryRU: "При движении по трубам хладагент теряет давление из-за трения, поворотов и клапанов. В таблицах холодильщика потери часто выражают в падении температуры кипения (ΔT).",
        summaryEN: "Friction, elbows, and valves cause pressure drop (ΔP), often expressed as equivalent saturation temperature drop (ΔT).",
        typicalRangeRU: "Линия всасывания: ΔT ≤ 1–2 К • Нагнетание: ΔT ≤ 0,5–1 К • Жидкостная: ΔT ≤ 0,5–1 К.",
        typicalRangeEN: "Suction line: ΔT ≤ 1–2 K • Discharge: ΔT ≤ 0.5–1 K • Liquid line: ΔT ≤ 0.5–1 K.",
        engineeringNoteRU: "Слишком тонкая труба резко снижает производительность. Слишком толстый вертикальный стояк не поднимает масло обратно к компрессору — нужен контроль минимальной скорости газа.",
        engineeringNoteEN: "Undersized pipes choke capacity. Oversized vertical risers fail to return oil to the compressor."
    )

    public static let coldRoomHeatLoad = ParameterHelp(
        titleRU: "Теплопритоки камеры (Q₁–Q₄)",
        titleEN: "Cold Room Heat Load (Q₁–Q₄)",
        summaryRU: "Сумма всех источников тепла, проникающих в камеру за сутки: Q₁ — через стены, потолок и пол; Q₂ — от остывающего или замерзающего продукта; Q₃ — тёплый воздух при открытии дверей; Q₄ — свет, люди и вентиляторы.",
        summaryEN: "Total heat entering the cold room: Q₁ envelope transmission, Q₂ product cooling/freezing, Q₃ air infiltration through doors, Q₄ lighting, people, and evaporator fans.",
        typicalRangeRU: "Коэффициент рабочего времени компрессора: обычно 16–20 ч/сут (остальное — оттайка и запас).",
        typicalRangeEN: "Compressor daily runtime: typically 16–20 h/day (leaving headroom for defrost and reserve).",
        engineeringNoteRU: "Требуемая мощность оборудования считается как суточные теплопритоки, делённые на часы работы компрессора, с проектным запасом 10–15 %.",
        engineeringNoteEN: "Required equipment capacity equals daily heat load divided by runtime hours plus a 10–15% safety factor."
    )

    public static let receiverPSV = ParameterHelp(
        titleRU: "Произведение PS·V (ТР ТС 032/2013)",
        titleEN: "PS·V Product (TR TS 032/2013)",
        summaryRU: "Ключевой параметр безопасности жидкостных ресиверов и сосудов под давлением: максимальное допустимое избыточное давление PS (бар изб.) умножается на внутренний объём V (литры).",
        summaryEN: "Key safety metric for liquid receivers and pressure vessels: maximum allowable gauge pressure PS (bar(g)) multiplied by internal volume V (L).",
        typicalRangeRU: "Вместе с группой среды (1 — горючие/токсичные, 2 — безопасные) определяет категорию сосуда и требования к паспорту/экспертизе.",
        typicalRangeEN: "Combined with fluid hazard group (1 = flammable/toxic, 2 = non-hazardous), PS·V determines vessel compliance category."
    )

    public static let en378Safety = ParameterHelp(
        titleRU: "Классы безопасности (EN 378 / ASHRAE 34)",
        titleEN: "Safety Classes (EN 378 / ASHRAE 34)",
        summaryRU: "Буква обозначает токсичность (A — низкая, B — повышенная). Цифра обозначает горючесть (1 — негорючий, 2L — слабогорючий, 3 — сильно горючий).",
        summaryEN: "Letter denotes toxicity (A = lower, B = higher). Number denotes flammability (1 = none, 2L = mildly flammable, 3 = highly flammable).",
        typicalRangeRU: "A1: R134a, R404A, R448A, R449A, R410A, R507 • A2L: R32 • A3: R290 • B2L: R717 (аммиак).",
        typicalRangeEN: "A1: R134a, R404A, R448A, R449A, R410A, R507 • A2L: R32 • A3: R290 • B2L: R717 (ammonia).",
        engineeringNoteRU: "Для R717 (аммиак) категорически запрещены медь и латунь — только сталь и алюминий. Для A2L/A3 действуют строгие лимиты заправки по объёму помещения.",
        engineeringNoteEN: "Copper and brass are strictly prohibited with R717 (ammonia). A2L/A3 refrigerants carry strict charge limits per room volume."
    )

    public static let switchgearSiemensABB = ParameterHelp(
        titleRU: "Автоматы, контакторы и дифавтоматы (Siemens / ABB)",
        titleEN: "MSPs, Contactors & RCBOs (Siemens / ABB)",
        summaryRU: "Подбор коммутационной аппаратуры щита выполняется по расчётному рабочему току (MRA/FLA), пусковому току (LRA) и способу пуска. Автомат защиты двигателя (MSP / ГВЗД) совмещает тепловую уставку под ток мотора и электромагнитную отсечку от КЗ — в отличие от обычного автомата, его уставка точно настраивается под I_ном.",
        summaryEN: "Switchgear is selected from running current (MRA/FLA), locked-rotor current (LRA), and starting method. A Motor Starter Protector (MSP) combines an adjustable thermal overload dial with an instantaneous magnetic short-circuit release.",
        typicalRangeRU: "Siemens: 3RV20 (напр. 3RV2041-4JA10, 45–63 А — замена 3RV1041-4JA10), 3RT20 (AC-3), 5SU1 (1P+N, 30 мА, тип A, C) • ABB: MS132/MS165, AF09–AF96, DS201/DS203NC.",
        typicalRangeEN: "Siemens: 3RV20 (e.g. 3RV2041-4JA10, 45–63 A — successor to 3RV1041-4JA10), 3RT20 (AC-3), 5SU1 (1P+N, 30 mA, Type A, C) • ABB: MS132/MS165, AF09–AF96, DS201/DS203NC.",
        engineeringNoteRU: "Для пуска PW нужны 2 контактора ≥ 60 % MRA; для Y-Δ — 3 контактора (I/√3). Дифавтоматы типа A (30 мА) ставят на ТЭНы оттайки, обогрев картера/слива и свет во влажных зонах. Для линий с частотным преобразователем (VFD) тип A ЗАПРЕЩЁН — требуется УЗО типа B (из-за сглаженного постоянного тока утечки).",
        engineeringNoteEN: "PW starting requires 2 contactors ≥ 60% MRA; Y-Δ requires 3 contactors (I/√3). Type A 30 mA RCBOs protect defrost/drain/frame heaters and wet-zone lighting. On VFD/inverter circuits, Type A is prohibited — use Type B RCD (smooth DC fault currents)."
    )
}
