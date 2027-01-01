import SwiftUI

/// Severity classification for field refrigeration fault symptoms.
public enum FaultSeverity: String, CaseIterable, Hashable, Sendable {
    case critical
    case warning

    public func label(isRU: Bool) -> String {
        switch self {
        case .critical: return isRU ? "КРИТИЧНО" : "CRITICAL"
        case .warning: return isRU ? "ВНИМАНИЕ" : "WARNING"
        }
    }

    public var tint: Color {
        switch self {
        case .critical: return AppTheme.statusBlocked
        case .warning: return AppTheme.statusWarning
        }
    }

    public var systemImage: String {
        switch self {
        case .critical: return "exclamationmark.octagon.fill"
        case .warning: return "exclamationmark.triangle.fill"
        }
    }
}

/// Pair of probable root cause and field corrective action.
public struct FaultCauseAction: Identifiable, Hashable, Sendable {
    public let id: String
    public let causeRU: String
    public let causeEN: String
    public let actionRU: String
    public let actionEN: String

    public init(
        id: String,
        causeRU: String,
        causeEN: String,
        actionRU: String,
        actionEN: String
    ) {
        self.id = id
        self.causeRU = causeRU
        self.causeEN = causeEN
        self.actionRU = actionRU
        self.actionEN = actionEN
    }
}

/// Structured field troubleshooting card for a typical refrigeration fault symptom.
public struct FaultSymptom: Identifiable, Hashable, Sendable {
    public let id: String
    public let categoryRU: String
    public let categoryEN: String
    public let titleRU: String
    public let titleEN: String
    public let gaugeSignatureRU: String
    public let gaugeSignatureEN: String
    public let severity: FaultSeverity
    public let checkFirstRU: [String]
    public let checkFirstEN: [String]
    public let causesAndFixes: [FaultCauseAction]
    public let normativeBasis: String

    public init(
        id: String,
        categoryRU: String,
        categoryEN: String,
        titleRU: String,
        titleEN: String,
        gaugeSignatureRU: String,
        gaugeSignatureEN: String,
        severity: FaultSeverity,
        checkFirstRU: [String],
        checkFirstEN: [String],
        causesAndFixes: [FaultCauseAction],
        normativeBasis: String
    ) {
        self.id = id
        self.categoryRU = categoryRU
        self.categoryEN = categoryEN
        self.titleRU = titleRU
        self.titleEN = titleEN
        self.gaugeSignatureRU = gaugeSignatureRU
        self.gaugeSignatureEN = gaugeSignatureEN
        self.severity = severity
        self.checkFirstRU = checkFirstRU
        self.checkFirstEN = checkFirstEN
        self.causesAndFixes = causesAndFixes
        self.normativeBasis = normativeBasis
    }
}

/// Offline field diagnostic catalog of 12 practical refrigeration fault symptoms.
/// Uses standard vapor-compression physics (LP/HP/SH/SC) without invented constants.
public struct SymptomTroubleshooterView: View {
    public static let symptoms: [FaultSymptom] = [
        // 1
        FaultSymptom(
            id: "low-lp-high-sh",
            categoryRU: "Контур и заправка",
            categoryEN: "Refrigerant Circuit",
            titleRU: "Низкое давление всасывания (LP ↓) + высокий перегрев (SH ↑)",
            titleEN: "Low Suction Pressure (LP ↓) + High Superheat (SH ↑)",
            gaugeSignatureRU: "LP ↓ • SH ↑ (> 10–12 К) • SC ↓ или норма • Возможен рост T нагн.",
            gaugeSignatureEN: "LP ↓ • SH ↑ (> 10–12 K) • SC ↓ or normal • Rising discharge T",
            severity: .warning,
            checkFirstRU: [
                "Измерить переохлаждение (SC) перед ТРВ и перегрев (SH) на выходе из испарителя с учётом точки росы (dew) для зеотропных смесей.",
                "Осмотреть смотровое стекло и проверить отсутствие инея/падения ΔT на фильтре-осушителе и соленоидном клапане.",
                "Проверить состояние теплообменника испарителя (чистота, вращение вентиляторов, обмерзание)."
            ],
            checkFirstEN: [
                "Measure subcooling (SC) ahead of the TXV and superheat (SH) at evaporator outlet using dew-point saturation for zeotropic blends.",
                "Inspect sight glass and check for frost or ΔT drop across the filter-drier and solenoid valve.",
                "Verify evaporator coil airflow (cleanliness, fan operation, frost blockage)."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "low-lp-1",
                    causeRU: "Недозаправка хладагента (утечка) — SC низкое (< 2 К), пузырьки в стекле.",
                    causeEN: "Undercharge (leak) — low SC (< 2 K) with bubbles in the sight glass.",
                    actionRU: "Локализовать и устранить утечку (течеискатель/опрессовка азотом), отвакуумировать и дозаправить строго указанным хладагентом по весам (жидкой фазой для смесей).",
                    actionEN: "Locate and repair the leak (detector/nitrogen pressure test), evacuate, and recharge by weight with the exact specified refrigerant (liquid phase for blends)."
                ),
                FaultCauseAction(
                    id: "low-lp-2",
                    causeRU: "Ограничение подачи жидкости: засорение фильтра-осушителя, сетки ТРВ или неисправность соленоида.",
                    causeEN: "Liquid restriction: clogged filter-drier, TXV inlet screen, or stuck solenoid valve.",
                    actionRU: "Заменить фильтр-осушитель, очистить сетку ТРВ, проверить напряжение и ход штока соленоидного клапана.",
                    actionEN: "Replace filter-drier, clean TXV strainer, and verify solenoid coil voltage and valve lift."
                ),
                FaultCauseAction(
                    id: "low-lp-3",
                    causeRU: "Неисправность/перезатяжка ТРВ или потеря наполнителя термобаллона.",
                    causeEN: "TXV over-throttled, misadjusted, or sensing bulb lost its charge.",
                    actionRU: "Проверить крепление и теплоизоляцию термобаллона; при потере заряда заменить силовую головку/ТРВ и настроить рабочий перегрев.",
                    actionEN: "Check sensing bulb mounting and insulation; replace power element/TXV if charge is lost and reset operating superheat."
                )
            ],
            normativeBasis: "BITZER A-501 • Danfoss Troubleshooting Guide • ASHRAE Ch. 2"
        ),
        // 2
        FaultSymptom(
            id: "high-hp",
            categoryRU: "Конденсация и нагнетание",
            categoryEN: "Discharge & Condenser",
            titleRU: "Высокое давление нагнетания (HP ↑)",
            titleEN: "High Discharge Pressure (HP ↑)",
            gaugeSignatureRU: "HP ↑ • ΔT(Tc − Tнар) повышено • Ток компрессора ↑ • Срабатывание реле HP",
            gaugeSignatureEN: "HP ↑ • Elevated ΔT(Tc − Tamb) • Compressor amps ↑ • HP cutout risk",
            severity: .critical,
            checkFirstRU: [
                "Сравнить температуру конденсации (bubble/dew по манометру HP) с температурой наружного воздуха/воды на входе в конденсатор.",
                "Проверить чистоту ламелей конденсатора, работу всех вентиляторов и направление вращения.",
                "Оценить переохлаждение (SC) на выходе из конденсатора для отличия перезаправки от неконденсирующихся примесей."
            ],
            checkFirstEN: [
                "Compare condensing saturation temperature (HP gauge, bubble/dew) with entering condenser air or water temperature.",
                "Inspect condenser fin cleanliness, all fan motors, and rotation direction.",
                "Measure subcooling (SC) at condenser outlet to distinguish overcharge from non-condensables."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "high-hp-1",
                    causeRU: "Загрязнение конденсатора, рециркуляция горячего воздуха или отказ вентиляторов/насоса.",
                    causeEN: "Fouled condenser coil, hot air recirculation, or failed fans/water pump.",
                    actionRU: "Промыть теплообменник, восстановить штатный расход воздуха/воды и устранить рециркуляцию.",
                    actionEN: "Clean condenser coil, restore design airflow/water flow, and eliminate recirculation."
                ),
                FaultCauseAction(
                    id: "high-hp-2",
                    causeRU: "Перезаправка хладагентом — аномально высокое SC (> 10–12 К) и затопление нижней части конденсатора.",
                    causeEN: "Refrigerant overcharge — abnormally high SC (> 10–12 K) flooding lower condenser passes.",
                    actionRU: "Эвакуировать избыток хладагента в станцию сбора и привести заправку и SC к проектному значению.",
                    actionEN: "Recover excess refrigerant to a recovery cylinder and restore charge/SC to design specification."
                ),
                FaultCauseAction(
                    id: "high-hp-3",
                    causeRU: "Неконденсирующиеся газы (воздух/азот) в контуре — давление выше насыщенного при стояночной температуре.",
                    causeEN: "Non-condensable gases (air/nitrogen) — standing pressure exceeds saturation at ambient temperature.",
                    actionRU: "После останова и охлаждения контура сверить давление со шкалой P–T; выполнить эвакуацию, глубокое вакуумирование и заправку.",
                    actionEN: "Stop and equalize temperature, compare standing pressure to P–T table; recover, deep-evacuate, and recharge."
                )
            ],
            normativeBasis: "BITZER A-501 • AHRI 450 • EN 378"
        ),
        // 3
        FaultSymptom(
            id: "floodback-frosting-suction",
            categoryRU: "Контур и заправка",
            categoryEN: "Refrigerant Circuit",
            titleRU: "Обмерзание линии всасывания и картера (SH < 3 К)",
            titleEN: "Suction Line & Crankcase Frosting (SH < 3 K)",
            gaugeSignatureRU: "SH ↓ (< 3 К) • LP норма или ↑ • T всас ≈ T исп • Риск гидроудара",
            gaugeSignatureEN: "SH ↓ (< 3 K) • LP normal or ↑ • T suct ≈ T evap • Slugging risk",
            severity: .critical,
            checkFirstRU: [
                "Немедленно измерить перегрев на всасывающем патрубке компрессора (для смесей — относительно dew point).",
                "Проверить обмерзание и работу вентиляторов испарителя, а также отсутствие закрытых/грязных теплообменных поверхностей.",
                "Проверить посадку термобаллона ТРВ (положение на горизонтальной трубе и целостность изоляции)."
            ],
            checkFirstEN: [
                "Immediately measure superheat at the compressor suction service valve (using dew point for blends).",
                "Check evaporator fan operation and inspect for blocked or heavily frosted coil.",
                "Inspect TXV sensing bulb placement (horizontal suction pipe, strapped tight, insulated)."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "floodback-1",
                    causeRU: "Слишком низкая уставка перегрева ТРВ, отрыв/перегрев термобаллона или заклинивание клапана в открытом положении.",
                    causeEN: "TXV superheat set too low, detached/uninsulated bulb, or valve stuck open.",
                    actionRU: "Закрепить и заизолировать термобаллон, восстановить проектный перегрев на всасывании; при неисправности заменить ТРВ.",
                    actionEN: "Re-strap and insulate sensing bulb, reset superheat to design range; replace faulty TXV."
                ),
                FaultCauseAction(
                    id: "floodback-2",
                    causeRU: "Недостаточный теплообмен на испарителе (остановка вентилятора, забитый испаритель, закрытая воздушная заслонка).",
                    causeEN: "Loss of evaporator load/airflow (failed fan, fouled/iced coil, blocked airflow).",
                    actionRU: "Обеспечить штатный расход воздуха/жидкости, выполнить оттайку и очистку ламелей, заменить неисправный вентилятор.",
                    actionEN: "Restore design airflow/fluid flow, defrost and clean the coil, replace failed fan motor."
                ),
                FaultCauseAction(
                    id: "floodback-3",
                    causeRU: "Чрезмерно большая номинальная производительность ТРВ/ЭРВ или перепуск соленоида при простое.",
                    causeEN: "Oversized TXV/EEV orifice or leaking liquid-line solenoid during off-cycle.",
                    actionRU: "Проверить соответствие типоразмера вставки ТРВ расчётной холодопроизводительности и герметичность соленоида.",
                    actionEN: "Verify TXV orifice sizing against design capacity and test solenoid shutoff tightness."
                )
            ],
            normativeBasis: "BITZER A-501 • Copeland AE4-1303 • ASHRAE Ch. 2"
        ),
        // 4
        FaultSymptom(
            id: "flash-gas-sight-glass",
            categoryRU: "Контур и заправка",
            categoryEN: "Refrigerant Circuit",
            titleRU: "Пузырьки пара в смотровом стекле перед ТРВ (SC < 1 К)",
            titleEN: "Vapor Bubbles in Sight Glass Ahead of TXV (SC < 1 K)",
            gaugeSignatureRU: "SC < 1 К • Пузырьки/пена в стекле • SH нестабильный или ↑ • Недолив испарителя",
            gaugeSignatureEN: "SC < 1 K • Flashing bubbles in sight glass • Unstable/high SH • Starved evaporator",
            severity: .warning,
            checkFirstRU: [
                "Измерить абсолютное давление и температуру жидкости прямо перед ТРВ и сравнить с температурой пузырька (bubble point).",
                "Оценить потери давления на трение и статический подъём (высоту вертикального участка жидкостной линии).",
                "Проверить, не падает ли давление конденсации ниже минимально допустимого (зимой/при резком включении вентиляторов)."
            ],
            checkFirstEN: [
                "Measure absolute pressure and liquid temperature just before the TXV and compare with bubble-point saturation.",
                "Assess friction pressure drop and static vertical lift of the liquid line.",
                "Check if condensing pressure drops too low (cold ambient or abrupt condenser fan cycling)."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "flash-1",
                    causeRU: "Недозаправка контура — не хватает жидкости для поддержания гидрозатвора в ресивере.",
                    causeEN: "Low refrigerant charge — receiver outlet loses liquid seal.",
                    actionRU: "Проверить контур на утечки, устранить дефект и дозаправить систему до устойчивого чистого стекла при расчётном SC.",
                    actionEN: "Leak-check and repair, then recharge to restore a solid liquid column and target SC."
                ),
                FaultCauseAction(
                    id: "flash-2",
                    causeRU: "Повышенные потери давления в жидкостной линии (малый диаметр, заужение, подъём) вызывают вскипание (flash gas).",
                    causeEN: "Excessive liquid-line ΔP (undersized pipe, restriction, vertical lift) causes flash gas.",
                    actionRU: "Заменить загрязнённый фильтр-осушитель, проверить диаметр трубы и при необходимости добавить теплообменник жидкость–пар для запаса SC.",
                    actionEN: "Replace clogged filter-drier, verify pipe sizing, and add subcooling capacity (e.g. SLHX) where required."
                ),
                FaultCauseAction(
                    id: "flash-3",
                    causeRU: "Слишком низкое давление конденсации в холодное время года.",
                    causeEN: "Excessively low head pressure in low ambient conditions.",
                    actionRU: "Проверить и настроить регулятор давления конденсации (частотный/фазовый регулятор вентиляторов или клапан затопления).",
                    actionEN: "Inspect and calibrate head-pressure control (fan speed control or condenser flooding valve)."
                )
            ],
            normativeBasis: "ASHRAE Refrigeration Handbook Ch. 2 • Danfoss Liquid-Line Guide"
        ),
        // 5
        FaultSymptom(
            id: "high-discharge-temp",
            categoryRU: "Конденсация и нагнетание",
            categoryEN: "Discharge & Condenser",
            titleRU: "Высокая температура нагнетания (> 115–120 °C)",
            titleEN: "High Discharge Temperature (> 115–120 °C)",
            gaugeSignatureRU: "T нагн > 115–120 °C • Степень сжатия HP/LP ↑ • SH ↑ • Риск коксования масла",
            gaugeSignatureEN: "T disch > 115–120 °C • High pressure ratio HP/LP • SH ↑ • Oil coking risk",
            severity: .critical,
            checkFirstRU: [
                "Сравнить измеренную температуру нагнетания с предельным значением по рабочему конверту конкретного компрессора и хладагента.",
                "Проверить степень сжатия (отношение абсолютных давлений P нагн / P всас) и перегрев газа на всасывающем патрубке.",
                "Осмотреть работу дополнительного охлаждения головки/впрыска жидкости/обдува (если предусмотрено конструкцией)."
            ],
            checkFirstEN: [
                "Compare measured discharge temperature against the compressor manufacturer's operating-envelope limit for the specific refrigerant.",
                "Check absolute pressure ratio (P disch / P suct) and total suction superheat at the compressor flange.",
                "Inspect auxiliary cylinder-head cooling fan or liquid/vapor injection if fitted."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "hdt-1",
                    causeRU: "Высокий перегрев на всасывании (недозаправка, длинная неизолированная линия, неисправность ТРВ).",
                    causeEN: "Excessive suction superheat (undercharge, uninsulated suction line, TXV restriction).",
                    actionRU: "Восстановить теплоизоляцию линии всасывания, устранить причину недолива и привести SH к допустимому диапазону компрессора.",
                    actionEN: "Restore suction-line insulation, fix starving evaporator, and return SH to the allowed compressor range."
                ),
                FaultCauseAction(
                    id: "hdt-2",
                    causeRU: "Повышенная степень сжатия из-за высокого HP или заниженного LP.",
                    causeEN: "Excessive compression ratio due to elevated HP or depressed LP.",
                    actionRU: "Очистить конденсатор, нормализовать воздушный поток испарителя и удержать рабочую точку внутри допустимого конверта.",
                    actionEN: "Clean condenser, restore evaporator load/airflow, and bring the operating point back inside the envelope."
                ),
                FaultCauseAction(
                    id: "hdt-3",
                    causeRU: "Износ/прогар нагнетательных клапанов или прорыв горячего газа внутри компрессора (перепуск).",
                    causeEN: "Leaking/broken discharge valve plates or internal hot-gas bypass.",
                    actionRU: "Выполнить проверку клапанной доски (тест на падение давления/вакуумирующую способность) и отремонтировать или заменить компрессор.",
                    actionEN: "Perform valve-plate / pump-down test; overhaul valve plate or replace the compressor."
                )
            ],
            normativeBasis: "BITZER A-501 • BITZER Operating Limits • EN 12900"
        ),
        // 6
        FaultSymptom(
            id: "short-cycling",
            categoryRU: "Компрессор и масло",
            categoryEN: "Compressor & Oil",
            titleRU: "Частые пуски/остановы компрессора (циклирование)",
            titleEN: "Compressor Short-Cycling",
            gaugeSignatureRU: "Пусков/час ↑ • Скачки LP/HP • Нестабильная T камеры • Износ контактора и обмоток",
            gaugeSignatureEN: "Starts/hr ↑ • Sawtooth LP/HP • Unstable room T • Contactor & winding wear",
            severity: .warning,
            checkFirstRU: [
                "Определить, по какому сигналу происходит останов: термостат/контроллер камеры, реле низкого давления (LP) или защитное реле (HP/термозащита).",
                "Сверить фактическое количество пусков в час с паспортным ограничением производителя компрессора.",
                "Проверить уставку дифференциала (гистерезиса) реле давления LP и температурного контроллера."
            ],
            checkFirstEN: [
                "Identify what terminates the cycle: room thermostat, LP pressure switch, HP switch, or motor overload.",
                "Compare observed starts per hour against the compressor manufacturer's maximum allowed value.",
                "Inspect LP switch and temperature controller cut-in / cut-out differential settings."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "cycle-1",
                    causeRU: "Слишком узкий дифференциал термостата/реле LP или некорректная задержка повторного пуска (anti-short-cycle).",
                    causeEN: "Differential set too tight on thermostat/LP switch or missing anti-short-cycle delay.",
                    actionRU: "Увеличить дифференциал до рекомендованного значения и активировать таймер минимального времени стоянки/работы.",
                    actionEN: "Widen the differential to recommended limits and enable minimum on/off anti-short-cycle timers."
                ),
                FaultCauseAction(
                    id: "cycle-2",
                    causeRU: "Неплотный обратный клапан или травящий соленоид при схеме с откачкой (pump-down).",
                    causeEN: "Leaking check valve or liquid solenoid in a pump-down control circuit.",
                    actionRU: "Проверить герметичность соленоидного и обратного клапанов при останове и заменить изношенные уплотнения/клапаны.",
                    actionEN: "Check solenoid and check-valve shutoff during off-cycle and replace leaking components."
                ),
                FaultCauseAction(
                    id: "cycle-3",
                    causeRU: "Завышенная холодопроизводительность агрегата относительно текущей тепловой нагрузки.",
                    causeEN: "Oversized compressor relative to actual part-load duty.",
                    actionRU: "Настроить ступени регулирования производительности или частотный привод (VFD) в пределах разрешённого диапазона частот.",
                    actionEN: "Configure capacity unloading or VFD modulation strictly within the approved frequency window."
                )
            ],
            normativeBasis: "BITZER A-501 • Copeland Application Guidelines"
        ),
        // 7
        FaultSymptom(
            id: "compressor-wont-start",
            categoryRU: "Компрессор и масло",
            categoryEN: "Compressor & Oil",
            titleRU: "Компрессор не запускается / выбивает тепловую защиту",
            titleEN: "Compressor Will Not Start / Trips Overload",
            gaugeSignatureRU: "I пуск ↑ (LRA) или 0 А • Реле перегрузки / термистор PTC • LP ≈ HP в простое",
            gaugeSignatureEN: "Locked-rotor amps (LRA) or 0 A • Thermal/PTC trip • Equalized LP ≈ HP",
            severity: .critical,
            checkFirstRU: [
                "Обесточить установку и проверить отсутствие срабатывания защитных цепей (реле HP, LP, контроля фаз, давления масла).",
                "Измерить линейные напряжения питания и сопротивления обмоток двигателя (между фазами и на корпус мегомметром).",
                "Убедиться, что рабочие контакты контактора не подгорели и вал компрессора не заклинен (при возможности проверки)."
            ],
            checkFirstEN: [
                "Lock out power and check safety chain trips (HP/LP switches, phase monitor, oil differential switch).",
                "Measure line-to-line supply voltages, winding resistances between phases, and insulation resistance to ground.",
                "Inspect contactor contacts for pitting and confirm compressor rotor is not mechanically seized."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "nostart-1",
                    causeRU: "Просадка/перекос фаз, обрыв фазы или неисправность пусковых компонентов/контактора.",
                    causeEN: "Low/imbalanced voltage, missing phase, or failed contactor/start relay/capacitor.",
                    actionRU: "Устранить дефект электроснабжения, проверить сечение и затяжку клемм по ПУЭ-7, заменить подгоревший контактор или пусковую группу.",
                    actionEN: "Correct power supply fault, check cable sizing/torque per PUE-7, replace pitted contactor or start components."
                ),
                FaultCauseAction(
                    id: "nostart-2",
                    causeRU: "Заклинивание механизма (недостаток смазки, гидроудар, перегрев) или межвитковое замыкание.",
                    causeEN: "Mechanical seizure (oil loss, slugging, overheating) or winding short/burnout.",
                    actionRU: "Проверить кислотность масла (при пробое обмоток); при ремонте промыть контур, установить антикислотный фильтр и заменить компрессор.",
                    actionEN: "Test oil acidity on burnout; flush system, install suction burnout drier, and replace compressor."
                ),
                FaultCauseAction(
                    id: "nostart-3",
                    causeRU: "Высокий перепад давления при попытке пуска под нагрузкой или неисправность модуля защиты (INT69/SE-B).",
                    causeEN: "Attempting hard start against high ΔP or tripped/faulty protection module (INT69/SE-B).",
                    actionRU: "Обеспечить выравнивание давлений/выдержку времени перед пуском и проверить цепь термисторов PTC согласно схеме производителя.",
                    actionEN: "Allow pressure equalization/delay before start and verify PTC thermistor chain per manufacturer wiring diagram."
                )
            ],
            normativeBasis: "ПУЭ-7 • BITZER Electrical Protection • EN 60204-1"
        ),
        // 8
        FaultSymptom(
            id: "evaporator-heavy-frost",
            categoryRU: "Испаритель и камера",
            categoryEN: "Evaporator & Room",
            titleRU: "Испаритель быстро зарастает шубой",
            titleEN: "Evaporator Frosts Up Rapidly",
            gaugeSignatureRU: "Постепенное падение LP ↓ • Рост SH или залив • Падение расхода воздуха • ΔT камеры ↑",
            gaugeSignatureEN: "Progressive LP ↓ • Airflow loss • Rising room T • Poor coil heat transfer",
            severity: .warning,
            checkFirstRU: [
                "Осмотреть характер оттайки: остаются ли нижние ряды/поддон во льду, работает ли ТЭН/горячий газ и дренажный подогрев.",
                "Проверить уплотнение дверей, работу воздушной завесы/ПВХ-завес и частоту открывания камеры (приток влаги).",
                "Сравнить температуру кипения (T0) и температуру воздуха в камере — проверить разность ΔT (типовые значения EN 328)."
            ],
            checkFirstEN: [
                "Inspect defrost quality: check for ice in lower coil rows/drain pan, defrost heater/hot-gas valve, and drain heater operation.",
                "Check door gaskets, air curtains/strip curtains, and door-opening frequency (moisture infiltration).",
                "Compare evaporating temperature (T0) with room air temperature to check design ΔT (EN 328 range)."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "frost-1",
                    causeRU: "Недостаточная длительность, частота или температура окончания оттайки; замерзший дренаж.",
                    causeEN: "Defrost frequency/duration/termination setpoint insufficient or blocked drain line.",
                    actionRU: "Скорректировать интервал и температуру завершения оттайки, очистить сифон/дренаж и проверить работу подогрева поддона.",
                    actionEN: "Adjust defrost schedule and termination temperature, clear drain trap, and verify pan/drain heater."
                ),
                FaultCauseAction(
                    id: "frost-2",
                    causeRU: "Повышенный приток влажного воздуха через неплотные двери, швы или неохлаждённый влажный продукт.",
                    causeEN: "Excessive moisture infiltration through leaking doors, penetrations, or warm wet product.",
                    actionRU: "Заменить изношенный уплотнитель двери, восстановить завесы, проверить пароизоляцию проходов труб.",
                    actionEN: "Replace worn door gaskets, restore strip/air curtains, and seal vapor-barrier penetrations."
                ),
                FaultCauseAction(
                    id: "frost-3",
                    causeRU: "Чрезмерно большой ΔT или слишком малый шаг ламелей для низкотемпературной камеры.",
                    causeEN: "Excessive coil ΔT or fin pitch too tight for a low-temperature room.",
                    actionRU: "Проверить подбор воздухоохладителя (для НТ камер обычно нужен шаг 6–10 мм и умеренный ΔT) и расход воздуха.",
                    actionEN: "Verify air-cooler selection (low-temp rooms typically require wider 6–10 mm fin spacing and moderate ΔT)."
                )
            ],
            normativeBasis: "DIN EN 328 • ASHRAE Refrigeration Handbook Ch. 24"
        ),
        // 9
        FaultSymptom(
            id: "high-lp-low-capacity",
            categoryRU: "Компрессор и масло",
            categoryEN: "Compressor & Oil",
            titleRU: "Высокое давление всасывания (LP ↑) + низкая производительность",
            titleEN: "High Suction Pressure (LP ↑) + Low Cooling Capacity",
            gaugeSignatureRU: "LP ↑ • HP норма или ↓ • I компрессора ↓ • Камера не выходит на режим",
            gaugeSignatureEN: "LP ↑ • HP normal or ↓ • Compressor amps ↓ • Room fails to pull down",
            severity: .critical,
            checkFirstRU: [
                "Измерить рабочий ток компрессора и сравнить с номинальным для данной точки (пониженный ток при высоком LP указывает на потерю подачи).",
                "Осмотреть температуру нагнетания и линию горячего газа/байпаса (при наличии регулятора производительности или клапана байпаса).",
                "Выполнить кратковременный тест на откачку (pump-down) с закрытым жидкостным вентилем для проверки герметичности клапанов."
            ],
            checkFirstEN: [
                "Measure running current and compare with rated point amps (low amps with high LP indicates loss of pumping).",
                "Check discharge temperature and inspect hot-gas bypass or capacity-unloader valves if equipped.",
                "Run a brief pump-down test with the liquid-line valve closed to check valve-plate sealing."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "hilp-1",
                    causeRU: "Прогар или поломка всасывающих/нагнетательных клапанов, пробитая прокладка клапанной доски.",
                    causeEN: "Broken/leaking suction or discharge reeds or blown valve-plate gasket.",
                    actionRU: "Демонтировать головку цилиндров, осмотреть клапанную доску и прокладки; заменить неисправный узел.",
                    actionEN: "Inspect cylinder head, valve plate, reeds, and gaskets; overhaul or replace damaged assembly."
                ),
                FaultCauseAction(
                    id: "hilp-2",
                    causeRU: "Застревание системы регулирования производительности в разгруженном положении или перепуск байпаса горячего газа.",
                    causeEN: "Capacity unloader stuck unloaded or leaking hot-gas bypass valve.",
                    actionRU: "Проверить сигнал управления, катушки/золотники разгрузчиков и перекрытие линии горячего газа.",
                    actionEN: "Verify control signal, unloader solenoid/piston operation, and hot-gas bypass valve shutoff."
                ),
                FaultCauseAction(
                    id: "hilp-3",
                    causeRU: "Резко возросшая тепловая нагрузка в камере (открытые ворота, тёплая партия продукта).",
                    causeEN: "Genuine heavy thermal load in room (open doors, warm product pull-down).",
                    actionRU: "Если ток компрессора соответствует норме, устранить избыточный приток тепла и контролировать время выхода на режим.",
                    actionEN: "If compressor amps are normal/high, eliminate extraneous heat gain and monitor pull-down time."
                )
            ],
            normativeBasis: "BITZER A-501 • EN 12900"
        ),
        // 10
        FaultSymptom(
            id: "oil-loss-crankcase",
            categoryRU: "Компрессор и масло",
            categoryEN: "Compressor & Oil",
            titleRU: "Потеря масла в картере компрессора",
            titleEN: "Low Oil Level in Compressor Crankcase",
            gaugeSignatureRU: "Смотровое стекло пустое • Срабатывание реле ΔP масла • Шум подшипников",
            gaugeSignatureEN: "Oil sight glass low/empty • Oil ΔP cutout trips • Bearing noise",
            severity: .critical,
            checkFirstRU: [
                "Сразу проверить уровень масла в картере и работу реле перепада давления масла (не отключать и не шунтировать защиту!).",
                "Осмотреть весь трубопровод и особенно вертикальные подъёмы всасывания на предмет масляных пятен (утечек) или отсутствия петель.",
                "Проверить работу маслоотделителя (если установлен), линии возврата масла и поплавкового клапана уровня."
            ],
            checkFirstEN: [
                "Check crankcase oil sight glass and oil differential safety switch immediately (never bypass protection!).",
                "Inspect entire piping run—especially vertical suction risers—for oil stains (leaks) or missing traps.",
                "Inspect oil separator, oil-return line, strainer, and oil-level regulator float valve if fitted."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "oil-1",
                    causeRU: "Низкая скорость газа в вертикальных участках линии всасывания при частичной нагрузке/неверном диаметре трубы.",
                    causeEN: "Insufficient vapor velocity in vertical suction risers during part load or oversized piping.",
                    actionRU: "Проверить скорость возврата масла (двойной стояк, петли каждые 6–8 м, правильный диаметр) и режим работы VFD.",
                    actionEN: "Verify oil-return velocity (double riser, P-traps, proper pipe sizing) and VFD minimum-speed limit."
                ),
                FaultCauseAction(
                    id: "oil-2",
                    causeRU: "Засорение возвратной линии или залипание иглы поплавкового клапана маслоотделителя.",
                    causeEN: "Blocked oil-return line/orifice or stuck float valve in the oil separator.",
                    actionRU: "Продуть и очистить фильтр/сетку возврата масла, проверить температуру на линии возврата и работоспособность поплавка.",
                    actionEN: "Clean oil-return strainer/orifice, check return-line warmth, and replace faulty float mechanism."
                ),
                FaultCauseAction(
                    id: "oil-3",
                    causeRU: "Вспенивание и выброс масла при «холодном» пуске (миграция хладагента в картер при простое).",
                    causeEN: "Oil foaming and carryover at start due to refrigerant migration during off-cycle.",
                    actionRU: "Проверить работоспособность подогревателя картера и корректность схемы откачки (pump-down) перед остановом.",
                    actionEN: "Verify crankcase heater operation and enable/verify pump-down sequence prior to off-cycle."
                )
            ],
            normativeBasis: "ASHRAE Refrigeration Handbook Ch. 2 • BITZER A-501 • BITZER Oil Guide"
        ),
        // 11
        FaultSymptom(
            id: "filter-drier-delta-t",
            categoryRU: "Контур и заправка",
            categoryEN: "Refrigerant Circuit",
            titleRU: "Падение давления на фильтре-осушителе (ΔT > 1–2 К на ощупь)",
            titleEN: "Pressure Drop Across Filter-Drier (ΔT > 1–2 K)",
            gaugeSignatureRU: "Вход тёплый / выход холодный или иней • Пузырьки после фильтра • LP ↓ / SH ↑",
            gaugeSignatureEN: "Warm inlet / cool or frosted outlet • Flashing downstream • LP ↓ / SH ↑",
            severity: .warning,
            checkFirstRU: [
                "Измерить температуру поверхности трубы сразу до и сразу после фильтра-осушителя (или ΔP на сервисных портах при наличии).",
                "Осмотреть цвет индикатора влажности в смотровом стекле (жёлтый/зелёный в зависимости от шкалы производителя).",
                "Оценить, не попадают ли продукты износа (окалина пайки, шлам) в новый фильтр после недавнего ремонта."
            ],
            checkFirstEN: [
                "Measure pipe surface temperature immediately upstream and downstream of the filter-drier (or measure ΔP if ports exist).",
                "Check the moisture-indicator color in the sight glass against the manufacturer legend.",
                "Assess whether recent brazing scale, debris, or sludge has fouled the core."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "drier-1",
                    causeRU: "Механическое засорение или насыщение влагой фильтрующего сердечника.",
                    causeEN: "Core plugged with debris/wax or saturated with moisture.",
                    actionRU: "Откачать хладагент, заменить фильтр-осушитель строго по направлению стрелки, проверить влажность/кислотность, отвакуумировать и дозаправить.",
                    actionEN: "Pump down/recover, replace filter-drier observing flow arrow, test moisture/acid, evacuate, and recharge."
                ),
                FaultCauseAction(
                    id: "drier-2",
                    causeRU: "Завышенный расход хладагента через фильтр меньшего типоразмера.",
                    causeEN: "Undersized filter-drier causing excessive liquid velocity and pressure drop.",
                    actionRU: "Подобрать корпус и сменный картридж по расчётному массовому расходу и допустимому ΔP производителя.",
                    actionEN: "Resize filter-drier shell/core according to design mass flow and manufacturer ΔP limit."
                )
            ],
            normativeBasis: "Danfoss Filter-Drier Guide • ASHRAE Ch. 2"
        ),
        // 12
        FaultSymptom(
            id: "room-not-cooling-normal-pressures",
            categoryRU: "Испаритель и камера",
            categoryEN: "Evaporator & Room",
            titleRU: "Камера не набирает температуру при нормальных давлениях",
            titleEN: "Room Fails to Reach Setpoint with Normal Pressures",
            gaugeSignatureRU: "LP ≈ норма • HP ≈ норма • SH/SC в допуске • T камеры выше уставки",
            gaugeSignatureEN: "LP ≈ normal • HP ≈ normal • SH/SC in range • Room T above setpoint",
            severity: .warning,
            checkFirstRU: [
                "Сверить показания датчика камеры с поверенным контрольным термометром (исключить дрейф датчика или неверную калибровку).",
                "Проверить реальную циркуляцию воздуха внутри камеры: не перекрыты ли поток вентиляторов штабелями, плёнкой или тарой.",
                "Сопоставить фактический теплоприток (загрузка продукта, люди, свет, двери, солнечная радиация, проходная изоляция) с проектной нагрузкой."
            ],
            checkFirstEN: [
                "Cross-check the room sensor readout against a calibrated reference thermometer to rule out sensor drift.",
                "Inspect internal air distribution: verify pallets, shrink-wrap, or cargo are not blocking evaporator throw or return.",
                "Compare actual heat load (product loading, personnel, lighting, doors, damaged insulation) against design load."
            ],
            causesAndFixes: [
                FaultCauseAction(
                    id: "room-1",
                    causeRU: "Избыточные внешние/внутренние теплопритоки (негерметичная дверь, повреждённая теплоизоляция, горячая загрузка продукта).",
                    causeEN: "Excessive heat gain (ajar/damaged door, wet/degraded insulation, warm product load).",
                    actionRU: "Выполнить тепловизионный осмотр ограждений, восстановить уплотнители и соблюдать регламент загрузки продукта.",
                    actionEN: "Perform thermal-imaging envelope check, repair seals/insulation, and enforce product loading limits."
                ),
                FaultCauseAction(
                    id: "room-2",
                    causeRU: "Неверная циркуляция воздуха (короткое замыкание потока между выдувом и всасом воздухоохладителя).",
                    causeEN: "Short-circuiting airflow between evaporator discharge and return.",
                    actionRU: "Переставить штабели с соблюдением технологических зазоров и проверить скорость/направление вращения крыльчаток.",
                    actionEN: "Re-stack cargo preserving airflow clearances and verify fan speed and blade rotation direction."
                ),
                FaultCauseAction(
                    id: "room-3",
                    causeRU: "Погрешность датчика температуры/влажности или заниженная расчётная холодопроизводительность агрегата.",
                    causeEN: "Faulty/drifted temperature sensor or under-capacity equipment for current duty.",
                    actionRU: "Перекалибровать или заменить датчик; выполнить поверочный расчёт теплопритоков камеры для проверки достаточности оборудования.",
                    actionEN: "Recalibrate or replace sensor; re-run cold-room heat-load calculation to confirm installed capacity."
                )
            ],
            normativeBasis: "СП 131.13330.2020 • ASHRAE Refrigeration Handbook Ch. 24 • ISO 12241"
        )
    ]

    @Environment(AppEnvironment.self) private var env
    @State private var searchText: String = ""
    @State private var selectedCategoryKey: String?

    public init() {}

    private var categories: [(key: String, titleRU: String, titleEN: String)] {
        var seen = Set<String>()
        var result: [(key: String, titleRU: String, titleEN: String)] = []
        for item in Self.symptoms where !seen.contains(item.categoryEN) {
            seen.insert(item.categoryEN)
            result.append((key: item.categoryEN, titleRU: item.categoryRU, titleEN: item.categoryEN))
        }
        return result
    }

    private var filteredSymptoms: [FaultSymptom] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return Self.symptoms.filter { symptom in
            if let selectedCategoryKey, symptom.categoryEN != selectedCategoryKey {
                return false
            }
            guard !query.isEmpty else { return true }
            let haystack = [
                symptom.titleRU,
                symptom.titleEN,
                symptom.gaugeSignatureRU,
                symptom.gaugeSignatureEN,
                symptom.categoryRU,
                symptom.categoryEN,
                symptom.normativeBasis
            ]
            .joined(separator: " ")
            .lowercased()
            return haystack.contains(query)
        }
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                headerBanner(isRU: isRU)
                categoryFilterBar(isRU: isRU)

                if filteredSymptoms.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text(isRU ? "Симптомы не найдены" : "No matching symptoms")
                            .font(.subheadline.weight(.semibold))
                        Text(isRU ? "Измените запрос или сбросьте фильтр категории." : "Try a different query or clear the category filter.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .engineeringCard()
                } else {
                    ForEach(filteredSymptoms) { symptom in
                        NavigationLink {
                            SymptomDetailView(symptom: symptom)
                        } label: {
                            SymptomRowCard(symptom: symptom, isRU: isRU)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppTheme.pageBackground)
        .navigationTitle(isRU ? "Диагност по симптомам" : "Symptom Troubleshooter")
        .searchable(
            text: $searchText,
            prompt: isRU ? "LP, HP, SH, SC, обмерзание, масло..." : "LP, HP, SH, SC, frost, oil..."
        )
    }

    private func headerBanner(isRU: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Label(
                    isRU ? "Полевая диагностика" : "Field Troubleshooting",
                    systemImage: "stethoscope"
                )
                .font(.headline)
                .foregroundStyle(.white)
                Spacer()
                Text("\(Self.symptoms.count)")
                    .font(AppTheme.heroMetricFont)
                    .foregroundStyle(.white)
            }
            Text(
                isRU
                    ? "12 типовых неисправностей • LP / HP / SH / SC • работает офлайн"
                    : "12 typical field faults • LP / HP / SH / SC • works offline"
            )
            .font(.caption)
            .foregroundStyle(.white.opacity(0.88))
        }
        .padding(AppTheme.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
    }

    private func categoryFilterBar(isRU: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: isRU ? "Все (\(Self.symptoms.count))" : "All (\(Self.symptoms.count))",
                    isSelected: selectedCategoryKey == nil
                ) {
                    selectedCategoryKey = nil
                }

                ForEach(categories, id: \.key) { cat in
                    filterChip(
                        title: isRU ? cat.titleRU : cat.titleEN,
                        isSelected: selectedCategoryKey == cat.key
                    ) {
                        selectedCategoryKey = (selectedCategoryKey == cat.key) ? nil : cat.key
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            AppHaptics.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(isSelected ? AppTheme.accent : AppTheme.cardBackground)
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : AppTheme.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SymptomRowCard: View {
    let symptom: FaultSymptom
    let isRU: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Text(isRU ? symptom.categoryRU : symptom.categoryEN)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Spacer()
                SeverityPill(severity: symptom.severity, isRU: isRU)
            }

            Text(isRU ? symptom.titleRU : symptom.titleEN)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)

            Text(isRU ? symptom.gaugeSignatureRU : symptom.gaugeSignatureEN)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)

            HStack {
                Text(symptom.normativeBasis)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .engineeringCard()
        .accessibilityElement(children: .combine)
    }
}

private struct SeverityPill: View {
    let severity: FaultSeverity
    let isRU: Bool

    var body: some View {
        Label(severity.label(isRU: isRU), systemImage: severity.systemImage)
            .font(AppTheme.metricCompactFont)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(severity.tint.opacity(0.16))
            .foregroundStyle(severity.tint)
            .clipShape(Capsule())
    }
}

/// Detailed field checklist, probable causes, corrective actions, and normative references.
public struct SymptomDetailView: View {
    public let symptom: FaultSymptom

    @Environment(AppEnvironment.self) private var env

    public init(symptom: FaultSymptom) {
        self.symptom = symptom
    }

    public static func formatShareText(symptom: FaultSymptom, isRU: Bool) -> String {
        let title = isRU ? symptom.titleRU : symptom.titleEN
        let signature = isRU ? symptom.gaugeSignatureRU : symptom.gaugeSignatureEN
        let checks = isRU ? symptom.checkFirstRU : symptom.checkFirstEN

        var lines: [String] = [
            "[\(symptom.severity.label(isRU: isRU))] \(title)",
            (isRU ? "Признаки на приборах: " : "Gauge Signature: ") + signature,
            "",
            isRU ? "Что проверить в первую очередь:" : "Check First:"
        ]
        for (idx, step) in checks.enumerated() {
            lines.append("\(idx + 1). \(step)")
        }
        lines.append("")
        lines.append(isRU ? "Вероятные причины и действия:" : "Probable Causes & Actions:")
        for (idx, item) in symptom.causesAndFixes.enumerated() {
            let cause = isRU ? item.causeRU : item.causeEN
            let action = isRU ? item.actionRU : item.actionEN
            lines.append("\(idx + 1). \(cause) → \(action)")
        }
        lines.append("")
        lines.append((isRU ? "Основа: " : "Basis: ") + symptom.normativeBasis)
        lines.append("Refrigeration Toolbox")
        return lines.joined(separator: "\n")
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let checks = isRU ? symptom.checkFirstRU : symptom.checkFirstEN

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                // Header card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(isRU ? symptom.categoryRU : symptom.categoryEN)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                        Spacer()
                        SeverityPill(severity: symptom.severity, isRU: isRU)
                    }

                    Text(isRU ? symptom.titleRU : symptom.titleEN)
                        .font(.title3.weight(.bold))

                    Text(isRU ? symptom.gaugeSignatureRU : symptom.gaugeSignatureEN)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(symptom.severity.tint.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .engineeringCard()

                // Check first
                VStack(alignment: .leading, spacing: 10) {
                    Label(
                        isRU ? "Что проверить в первую очередь" : "Check First",
                        systemImage: "checklist"
                    )
                    .font(.headline)

                    ForEach(Array(checks.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .frame(width: 20, height: 20)
                                .background(AppTheme.accent.opacity(0.15))
                                .foregroundStyle(AppTheme.accent)
                                .clipShape(Circle())
                            Text(step)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()

                // Causes and actions
                VStack(alignment: .leading, spacing: 12) {
                    Label(
                        isRU ? "Вероятные причины и действия" : "Probable Causes & Actions",
                        systemImage: "wrench.and.screwdriver"
                    )
                    .font(.headline)

                    ForEach(symptom.causesAndFixes) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(isRU ? item.causeRU : item.causeEN)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "arrow.turn.down.right")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.accentTeal)
                                    .padding(.top, 2)
                                Text(isRU ? item.actionRU : item.actionEN)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()

                // Normative basis & disclaimer
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        isRU ? "Нормативная и методическая база" : "Normative & Methodological Basis",
                        systemImage: "book.closed"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                    Text(symptom.normativeBasis)
                        .font(.caption.monospaced())
                        .foregroundStyle(.primary)

                    Text(
                        isRU
                            ? "Справочная диагностика не заменяет измерение фактических параметров, проверку рабочего конверта компрессора и требования безопасности EN 378."
                            : "Field guidance does not replace measured parameters, compressor envelope checks, or EN 378 safety requirements."
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()
            }
            .padding(AppTheme.cardPadding)
        }
        .background(AppTheme.pageBackground)
        .navigationTitle(isRU ? "Карточка неисправности" : "Fault Card")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: Self.formatShareText(symptom: symptom, isRU: isRU)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(isRU ? "Поделиться карточкой неисправности" : "Share Fault Card")
            }
        }
    }
}
