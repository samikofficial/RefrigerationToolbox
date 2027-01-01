import Foundation
import SwiftUI

/// Single interactive step inside an engineering field checklist.
public struct FieldChecklistStep: Identifiable, Hashable, Sendable {
    public let id: String
    public let titleRU: String
    public let titleEN: String
    public let detailRU: String
    public let detailEN: String

    public init(
        id: String,
        titleRU: String,
        titleEN: String,
        detailRU: String,
        detailEN: String
    ) {
        self.id = id
        self.titleRU = titleRU
        self.titleEN = titleEN
        self.detailRU = detailRU
        self.detailEN = detailEN
    }

    public func title(isRU: Bool) -> String {
        isRU ? titleRU : titleEN
    }

    public func detail(isRU: Bool) -> String {
        isRU ? detailRU : detailEN
    }
}

/// Complete practical field checklist for commissioning, tuning, evacuation, or retrofit work.
public struct FieldChecklist: Identifiable, Hashable, Sendable {
    public let id: String
    public let icon: String
    public let titleRU: String
    public let titleEN: String
    public let subtitleRU: String
    public let subtitleEN: String
    public let steps: [FieldChecklistStep]
    public let normativeBasis: String

    public init(
        id: String,
        icon: String,
        titleRU: String,
        titleEN: String,
        subtitleRU: String,
        subtitleEN: String,
        steps: [FieldChecklistStep],
        normativeBasis: String
    ) {
        self.id = id
        self.icon = icon
        self.titleRU = titleRU
        self.titleEN = titleEN
        self.subtitleRU = subtitleRU
        self.subtitleEN = subtitleEN
        self.steps = steps
        self.normativeBasis = normativeBasis
    }

    public func title(isRU: Bool) -> String {
        isRU ? titleRU : titleEN
    }

    public func subtitle(isRU: Bool) -> String {
        isRU ? subtitleRU : subtitleEN
    }
}

/// Built-in catalog of practical refrigeration engineering field checklists.
public enum FieldChecklistCatalog {
    public static let storageKey = "rt.checklist.completed.v1"

    public static let all: [FieldChecklist] = [
        commissioning,
        superheatTuning,
        vacuumAndCharge,
        retrofitR404A
    ]

    public static let commissioning = FieldChecklist(
        id: "commissioning",
        icon: "checklist",
        titleRU: "Пусконаладка холодильной камеры",
        titleEN: "Cold Room Commissioning",
        subtitleRU: "Полный цикл проверок перед сдачей объекта в эксплуатацию (8 шагов).",
        subtitleEN: "End-to-end verification sequence before handing over a cold room (8 steps).",
        steps: [
            FieldChecklistStep(
                id: "comm-1",
                titleRU: "Осмотр монтажа, уклонов и теплоизоляции",
                titleEN: "Inspect piping, slopes & insulation",
                detailRU: "Проверьте уклоны линий всасывания и нагнетания, маслоподъёмные петли (сифоны) на вертикальных участках, герметичность стыков ППУ-панелей, уклон дренажа и работу ПЭН.",
                detailEN: "Verify suction/discharge pipe slopes, oil traps (risers), sealed polyurethane panel joints, drain slope, and drain heater installation."
            ),
            FieldChecklistStep(
                id: "comm-2",
                titleRU: "Опрессовка сухим азотом (OFN)",
                titleEN: "Pressure test with dry nitrogen (OFN)",
                detailRU: "Опрессуйте контуры высокого и низкого давления в пределах паспортного PS, выдержите тест с контролем температуры окружающей среды. Приведённое падение давления должно быть равно 0 бар.",
                detailEN: "Pressurize HP and LP sides within rated PS limits, hold and compensate for ambient temperature drift. Temperature-corrected pressure drop must be 0 bar."
            ),
            FieldChecklistStep(
                id: "comm-3",
                titleRU: "Глубокое вакуумирование и тест натекания",
                titleEN: "Deep evacuation & decay test",
                detailRU: "Откачайте контур до ≤ 500 µm Hg (0,67 мбар) с замером на дальнем сервисном порту. Перекройте насос и выдержите 15–30 минут без устойчивого роста давления.",
                detailEN: "Evacuate to ≤ 500 µm Hg (0.67 mbar) measured away from the pump. Isolate the pump and hold for 15–30 min with no continuous pressure rise."
            ),
            FieldChecklistStep(
                id: "comm-4",
                titleRU: "Проверка электрики, фазировки и заземления",
                titleEN: "Verify wiring, phase sequence & ground",
                detailRU: "Измерьте сопротивление изоляции, протяните клеммы, проверьте чередование фаз (особенно для спиральных и винтовых компрессоров), работу ТЭНа картера и уставки автоматов.",
                detailEN: "Check insulation resistance, torque terminals, verify phase rotation (critical for scroll/screw compressors), crankcase heater operation, and breaker settings."
            ),
            FieldChecklistStep(
                id: "comm-5",
                titleRU: "Прогрев картера и заправка по весам",
                titleEN: "Crankcase warm-up & weighed charge",
                detailRU: "Выдержите подогрев картера 4–12 ч перед первым пуском. Заправьте проектную массу по электронным весам; зеотропные смеси вводите исключительно жидкой фазой.",
                detailEN: "Energize crankcase heater for 4–12 h prior to start. Charge design mass by calibrated scale; always charge zeotropic blends as liquid."
            ),
            FieldChecklistStep(
                id: "comm-6",
                titleRU: "Настройка защит, реле и контроллера",
                titleEN: "Set safety switches & controller",
                detailRU: "Задайте уставки реле HP/LP, реле перепада масла ΔP, регулятора давления конденсации, пределов оттайки и аварийной сигнализации температуры в камере.",
                detailEN: "Configure HP/LP cutouts, oil differential switch ΔP, head-pressure control, defrost termination limits, and room temperature alarms."
            ),
            FieldChecklistStep(
                id: "comm-7",
                titleRU: "Пробный пуск и снятие рабочих параметров",
                titleEN: "Test run & baseline measurements",
                detailRU: "Зафиксируйте T₀, Tк, токи по фазам, перегрев SH, переохлаждение SC, температуру нагнетания, уровень масла в смотровом стекле и отсутствие аномальных вибраций.",
                detailEN: "Log T₀, Tc, phase currents, superheat (SH), subcooling (SC), discharge temperature, sight-glass oil level, and verify vibration/noise limits."
            ),
            FieldChecklistStep(
                id: "comm-8",
                titleRU: "Проверка цикла оттайки и сдача объекта",
                titleEN: "Verify defrost cycle & handover",
                detailRU: "Запустите принудительную оттайку, убедитесь в полном стоке талой воды и корректном закрытии соленоида (pump-down). Оформите акт ПНР и запишите фактические заправку и уставки.",
                detailEN: "Trigger manual defrost, confirm full drain evacuation and clean solenoid pump-down. Complete commissioning report with final charge mass and setpoints."
            )
        ],
        normativeBasis: "ГОСТ EN 378-2 / СП 60.13330 / Руководства производителей компрессоров"
    )

    public static let superheatTuning = FieldChecklist(
        id: "superheat-tuning",
        icon: "thermometer.variable.and.figure",
        titleRU: "Настройка перегрева (SH) и ТРВ",
        titleEN: "Superheat (SH) & TXV Tuning",
        subtitleRU: "Пошаговая точная регулировка перегрева без залива и перегрева нагнетания (6 шагов).",
        subtitleEN: "Step-by-step TXV adjustment avoiding floodback and high discharge temp (6 steps).",
        steps: [
            FieldChecklistStep(
                id: "sh-1",
                titleRU: "Стабилизируйте тепловой режим камеры",
                titleEN: "Stabilize cold room load",
                detailRU: "Проводите настройку только при температуре в камере, близкой к рабочей уставке, и стабильном давлении конденсации. На тёплой камере показания ТРВ будут искажены.",
                detailEN: "Tune only when room temperature is near design setpoint and condensing pressure is stable. A warm pull-down room distorts TXV behavior."
            ),
            FieldChecklistStep(
                id: "sh-2",
                titleRU: "Проверьте заправку и переохлаждение (SC)",
                titleEN: "Confirm charge & subcooling (SC)",
                detailRU: "Убедитесь, что в смотровом стекле нет устойчивых пузырей газа, а переохлаждение на выходе конденсатора составляет ориентировочно 3–5 K. Не регулируйте ТРВ при недозаправке.",
                detailEN: "Check sight glass for steady bubbles and verify liquid subcooling is roughly 3–5 K. Never adjust a TXV to compensate for an undercharged circuit."
            ),
            FieldChecklistStep(
                id: "sh-3",
                titleRU: "Проверьте установку термобаллона ТРВ",
                titleEN: "Verify TXV bulb mounting & insulation",
                detailRU: "Баллон должен быть плотно прижат к чистому горизонтальному участку линии всасывания (на 3–4 или 8–9 часов для труб крупнее 22 мм) и полностью закрыт термоизоляцией.",
                detailEN: "Mount the bulb tightly on a clean horizontal suction pipe (3–4 or 8–9 o'clock position for pipes > 22 mm) and wrap completely with closed-cell insulation."
            ),
            FieldChecklistStep(
                id: "sh-4",
                titleRU: "Измерьте SH строго по точке росы (dew point)",
                titleEN: "Measure SH using dew point",
                detailRU: "Считайте перегрев как SH = T_вс − T₀(dew) по давлению у термобаллона. Для смесей с глайдом (R448A, R449A) запрещено использовать bubble point или midpoint.",
                detailEN: "Compute SH = T_suction − T₀(dew) using pressure near the bulb. For zeotropic blends (R448A, R449A), never substitute bubble point or midpoint."
            ),
            FieldChecklistStep(
                id: "sh-5",
                titleRU: "Вращайте регулировочный винт малыми шагами",
                titleEN: "Adjust stem in small increments",
                detailRU: "Поворачивайте винт не более чем на 1/4–1/2 оборота за раз (по часовой — рост перегрева, против — снижение). После каждого шага выжидайте 10–15 минут стабилизации.",
                detailEN: "Turn the stem no more than 1/4–1/2 turn per step (clockwise raises SH, counter-clockwise lowers SH). Wait 10–15 minutes to stabilize after each adjustment."
            ),
            FieldChecklistStep(
                id: "sh-6",
                titleRU: "Проверьте диапазон SH и отсутствие «охоты»",
                titleEN: "Check SH band & hunting stability",
                detailRU: "Целевой рабочий перегрев на испарителе: 5–8 K; суммарный на всасывании компрессора: ≥ 10 K и ≤ 20 K. Убедитесь в отсутствии колебаний давления и обмерзания картера.",
                detailEN: "Target evaporator SH of 5–8 K and compressor suction SH of 10–20 K. Confirm steady suction pressure without hunting and no crankcase frosting."
            )
        ],
        normativeBasis: "AHRI / EN 12900 / Инструкции по монтажу ТРВ Danfoss & Emerson"
    )

    public static let vacuumAndCharge = FieldChecklist(
        id: "vacuum-and-charge",
        icon: "gauge.with.dots.needle.33percent",
        titleRU: "Вакуумирование и заправка смесью",
        titleEN: "Evacuation & Blend Charging",
        subtitleRU: "Безопасная откачка и заправка R404A / R448A / R449A жидкой фазой (6 шагов).",
        subtitleEN: "Safe evacuation and liquid-phase charging of R404A / R448A / R449A (6 steps).",
        steps: [
            FieldChecklistStep(
                id: "vac-1",
                titleRU: "Подготовка весов, инструмента и баллона",
                titleEN: "Verify scale, hoses & cylinder",
                detailRU: "Проверьте калибровку электронных весов, состояние прокладок шлангов, маркировку баллона с хладагентом (R404A / R448A / R449A) и отсутствие повреждений пломб.",
                detailEN: "Verify electronic scale accuracy, hose gaskets, refrigerant cylinder labeling (R404A / R448A / R449A), and intact safety seals."
            ),
            FieldChecklistStep(
                id: "vac-2",
                titleRU: "Двухстороннее вакуумирование с демонтированными золотниками",
                titleEN: "Dual-side evacuation (cores removed)",
                detailRU: "Используйте шланги большого сечения без сердечников клапанов Шредера и вакуумируйте одновременно со стороны LP и HP. Следите за чистотой и уровнем масла вакуумного насоса.",
                detailEN: "Use large-bore hoses with valve cores removed and pull simultaneously from both LP and HP ports. Confirm clean, properly filled vacuum pump oil."
            ),
            FieldChecklistStep(
                id: "vac-3",
                titleRU: "Контроль глубины ≤ 500 µm Hg и тест натекания",
                titleEN: "Reach ≤ 500 µm Hg & perform decay test",
                detailRU: "Подключите цифровой вакуумметр вдали от насоса. Достигнув ≤ 500 µm Hg (0,67 мбар), отсеките насос на 15–30 минут. Рост выше 1000 µm Hg указывает на влагу или негерметичность.",
                detailEN: "Read micron gauge away from the pump. At ≤ 500 µm Hg (0.67 mbar), isolate the pump for 15–30 min. Rising above 1000 µm Hg indicates moisture or a leak."
            ),
            FieldChecklistStep(
                id: "vac-4",
                titleRU: "Только жидкостный отбор из баллона",
                titleEN: "Withdraw liquid phase only",
                detailRU: "Для смесей R404A, R448A и R449A открывайте жидкостный вентиль или переворачивайте баллон без сифонной трубки. Заправка паром приводит к фракционированию состава.",
                detailEN: "For R404A, R448A, and R449A, draw liquid via dip-tube valve or invert a non-dip-tube cylinder. Vapor charging causes blend fractionation."
            ),
            FieldChecklistStep(
                id: "vac-5",
                titleRU: "Первичная заправка по весам в жидкостную линию",
                titleEN: "Initial weighed charge into liquid line",
                detailRU: "При выключенном компрессоре заправьте расчётную часть массы в жидкостную линию/ресивер через фильтр-осушитель. Не подавайте жидкость напрямую на всасывающий патрубок.",
                detailEN: "With the compressor off, charge the initial mass into the liquid line/receiver through the filter-drier. Never dump liquid straight into the suction port."
            ),
            FieldChecklistStep(
                id: "vac-6",
                titleRU: "Дозаправка, контроль SC и маркировка",
                titleEN: "Trim charge, check SC & label system",
                detailRU: "При работающем компрессоре при необходимости медленно дозаправьте жидкостью через дозирующее устройство, проверьте SC (3–5 K) и прикрепите бирку с типом смеси и массой.",
                detailEN: "If topping off while running, throttle liquid carefully through a charging device, confirm SC (3–5 K), and affix a permanent label with blend and exact mass."
            )
        ],
        normativeBasis: "ГОСТ EN 378 / Рекомендации производителей смесей Honeywell & Chemours"
    )

    public static let retrofitR404A = FieldChecklist(
        id: "retrofit-r404a",
        icon: "arrow.triangle.2.circlepath",
        titleRU: "Ретрофит R404A → R448A / R449A",
        titleEN: "Retrofit R404A → R448A / R449A",
        subtitleRU: "Безопасный перевод действующей системы на хладагенты с низким ПГП (6 шагов).",
        subtitleEN: "Controlled conversion of an existing R404A plant to lower-GWP blends (6 steps).",
        steps: [
            FieldChecklistStep(
                id: "ret-1",
                titleRU: "Аудит совместимости и температурного лимита",
                titleEN: "Audit compatibility & discharge limits",
                detailRU: "Проверьте допустимые давления HP/LP, совместимость компрессора, уплотнений и масла POE с R448A/R449A. Учтите повышенную температуру нагнетания по сравнению с R404A.",
                detailEN: "Verify HP/LP ratings, compressor, elastomer, and POE oil compatibility with R448A/R449A. Account for higher expected discharge temperatures than R404A."
            ),
            FieldChecklistStep(
                id: "ret-2",
                titleRU: "Полная рекуперация и взвешивание R404A",
                titleEN: "Recover & weigh out existing R404A",
                detailRU: "Соберите весь старый хладагент в сертифицированный баллон рекуперации, зафиксируйте массу по весам и направьте на утилизацию согласно экологическим требованиям.",
                detailEN: "Recover all R404A into a certified recovery cylinder, log exact recovered mass, and dispose/recycle per applicable regulations."
            ),
            FieldChecklistStep(
                id: "ret-3",
                titleRU: "Замена фильтра-осушителя и проверка масла",
                titleEN: "Replace filter-drier & inspect oil",
                detailRU: "Обязательно установите новый фильтр-осушитель, замените изношенные золотники и прокладки, проверьте цвет и кислотность масла POE (при признаках деградации — замените масло).",
                detailEN: "Install a new filter-drier, replace worn valve cores/seals, and test POE oil acidity/condition (replace oil if degraded)."
            ),
            FieldChecklistStep(
                id: "ret-4",
                titleRU: "Ревизия ТРВ и корректировка уставок защит",
                titleEN: "Review TXV & adjust safety setpoints",
                detailRU: "Оцените совместимость термобаллона и дюзы ТРВ под R448A/R449A. При необходимости пересчитайте уставки реле давления LP/HP и контроллера с учётом глайда 4–6 K.",
                detailEN: "Confirm TXV bulb charge and orifice sizing for R448A/R449A. Recalculate LP/HP cutouts and controller setpoints considering the 4–6 K glide."
            ),
            FieldChecklistStep(
                id: "ret-5",
                titleRU: "Вакуумирование и заправка жидкой фазой",
                titleEN: "Evacuate & charge blend as liquid",
                detailRU: "Отвакуумируйте контур до ≤ 500 µm Hg с тестом натекания. Заправьте R448A/R449A строго жидкой фазой по весам (ориентир старта 90–95% массы R404A с последующим контролем SC).",
                detailEN: "Pull down to ≤ 500 µm Hg and pass decay test. Charge R448A/R449A strictly as liquid by weight (typically start at 90–95% of R404A charge, then verify SC)."
            ),
            FieldChecklistStep(
                id: "ret-6",
                titleRU: "Настройка SH по dew point и новая маркировка",
                titleEN: "Retune SH (dew point) & relabel unit",
                detailRU: "Выставьте перегрев строго по точке росы, проконтролируйте температуру нагнетания и токи компрессора. Нанесите постоянную маркировку R448A/R449A и обновите паспорт установки.",
                detailEN: "Tune superheat strictly using dew point, verify discharge temperature and motor currents remain within envelope, permanently relabel the unit, and update logbooks."
            )
        ],
        normativeBasis: "ГОСТ EN 378 / Руководства по ретрофиту BITZER, Dorin, Copeland & Chemours"
    )
}

/// Persists completed field checklist step IDs in `UserDefaults.standard`.
enum FieldChecklistStore {
    static func loadCompletedIDs() -> Set<String> {
        guard let data = UserDefaults.standard.data(forKey: FieldChecklistCatalog.storageKey),
              let ids = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return Set(ids)
    }

    static func saveCompletedIDs(_ ids: Set<String>) {
        guard let data = try? JSONEncoder().encode(Array(ids).sorted()) else { return }
        UserDefaults.standard.set(data, forKey: FieldChecklistCatalog.storageKey)
    }
}

/// Overview screen listing all practical refrigeration field checklists with live progress.
public struct FieldChecklistsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var completedIDs: Set<String> = FieldChecklistStore.loadCompletedIDs()

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let checklists = FieldChecklistCatalog.all
        let totalSteps = checklists.reduce(0) { $0 + $1.steps.count }
        let totalCompleted = checklists.reduce(0) { sum, list in
            sum + list.steps.filter { completedIDs.contains($0.id) }.count
        }

        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(
                            isRU ? "Общий прогресс" : "Overall Progress",
                            systemImage: "checkmark.seal.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                        Spacer()
                        Text(isRU ? "\(totalCompleted) из \(totalSteps)" : "\(totalCompleted) of \(totalSteps)")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: totalSteps > 0 ? Double(totalCompleted) / Double(totalSteps) : 0)
                        .tint(totalCompleted == totalSteps && totalSteps > 0 ? AppTheme.statusValid : AppTheme.accent)
                }
                .padding(.vertical, 4)
            }

            Section(isRU ? "Чек-листы монтажника (\(checklists.count))" : "Field Checklists (\(checklists.count))") {
                ForEach(checklists) { checklist in
                    let doneCount = checklist.steps.filter { completedIDs.contains($0.id) }.count
                    let stepCount = checklist.steps.count
                    let isComplete = doneCount == stepCount && stepCount > 0

                    NavigationLink {
                        FieldChecklistDetailView(
                            checklist: checklist,
                            completedIDs: $completedIDs
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill((isComplete ? AppTheme.statusValid : AppTheme.accent).opacity(0.12))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: isComplete ? "checkmark.circle.fill" : checklist.icon)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(isComplete ? AppTheme.statusValid : AppTheme.accent)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(checklist.title(isRU: isRU))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(checklist.subtitle(isRU: isRU))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }

                            HStack(spacing: 10) {
                                ProgressView(value: stepCount > 0 ? Double(doneCount) / Double(stepCount) : 0)
                                    .tint(isComplete ? AppTheme.statusValid : AppTheme.accentTeal)
                                Text(isRU ? "\(doneCount) из \(stepCount)" : "\(doneCount) of \(stepCount)")
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(isComplete ? AppTheme.statusValid : .secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle(isRU ? "Чек-листы" : "Field Checklists")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            completedIDs = FieldChecklistStore.loadCompletedIDs()
        }
    }
}

/// Interactive detail view for a single field checklist with tap-to-toggle steps and reset control.
public struct FieldChecklistDetailView: View {
    public let checklist: FieldChecklist
    @Binding private var completedIDs: Set<String>
    @Environment(AppEnvironment.self) private var env
    @State private var showResetConfirmation: Bool = false

    public init(checklist: FieldChecklist, completedIDs: Binding<Set<String>>) {
        self.checklist = checklist
        self._completedIDs = completedIDs
    }

    public static func formatShareText(
        checklist: FieldChecklist,
        completedIDs: Set<String>,
        engineerHeader: String?,
        isRU: Bool
    ) -> String {
        let stepCount = checklist.steps.count
        let doneCount = checklist.steps.filter { completedIDs.contains($0.id) }.count
        var lines: [String] = [
            checklist.title(isRU: isRU),
            isRU ? "Прогресс: \(doneCount) из \(stepCount)" : "Progress: \(doneCount) of \(stepCount)"
        ]
        if let header = engineerHeader?.trimmingCharacters(in: .whitespacesAndNewlines), !header.isEmpty {
            lines.append(isRU ? "Исполнитель: \(header)" : "Engineer: \(header)")
        }
        lines.append("")
        for (index, step) in checklist.steps.enumerated() {
            let mark = completedIDs.contains(step.id) ? "[x]" : "[ ]"
            lines.append("\(mark) \(index + 1). \(step.title(isRU: isRU))")
        }
        lines.append("")
        lines.append(isRU ? "Основа: \(checklist.normativeBasis)" : "Basis: \(checklist.normativeBasis)")
        lines.append("Refrigeration Toolbox")
        return lines.joined(separator: "\n")
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let stepCount = checklist.steps.count
        let doneCount = checklist.steps.filter { completedIDs.contains($0.id) }.count
        let isComplete = doneCount == stepCount && stepCount > 0

        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill((isComplete ? AppTheme.statusValid : AppTheme.accent).opacity(0.14))
                                .frame(width: 44, height: 44)
                            Image(systemName: isComplete ? "checkmark.circle.fill" : checklist.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(isComplete ? AppTheme.statusValid : AppTheme.accent)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(checklist.title(isRU: isRU))
                                .font(.headline)
                            Text(checklist.subtitle(isRU: isRU))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(isRU ? "Прогресс выполнения" : "Completion Progress")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(isRU ? "\(doneCount) из \(stepCount)" : "\(doneCount) of \(stepCount)")
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(isComplete ? AppTheme.statusValid : AppTheme.accent)
                        }
                        ProgressView(value: stepCount > 0 ? Double(doneCount) / Double(stepCount) : 0)
                            .tint(isComplete ? AppTheme.statusValid : AppTheme.accent)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(isRU ? "Шаги проверки" : "Checklist Steps") {
                ForEach(Array(checklist.steps.enumerated()), id: \.element.id) { index, step in
                    let isDone = completedIDs.contains(step.id)

                    Button {
                        toggleStep(step.id)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isDone ? AppTheme.statusValid : .secondary)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("\(index + 1).")
                                        .font(.caption.monospacedDigit().weight(.bold))
                                        .foregroundStyle(isDone ? AppTheme.statusValid : AppTheme.accent)
                                    Text(step.title(isRU: isRU))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(isDone ? .secondary : .primary)
                                        .strikethrough(isDone, color: .secondary)
                                }
                                Text(step.detail(isRU: isRU))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(index + 1). \(step.title(isRU: isRU))")
                    .accessibilityValue(isDone ? (isRU ? "Выполнено" : "Completed") : (isRU ? "Не выполнено" : "Pending"))
                }
            }

            Section {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(isRU ? "Нормативная основа: \(checklist.normativeBasis)" : "Basis: \(checklist.normativeBasis)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(checklist.title(isRU: isRU))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(
                    item: Self.formatShareText(
                        checklist: checklist,
                        completedIDs: completedIDs,
                        engineerHeader: env.unitPreferences.formattedReportHeader,
                        isRU: isRU
                    )
                ) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(isRU ? "Поделиться чек-листом" : "Share Checklist")

                Button(isRU ? "Сбросить" : "Reset") {
                    showResetConfirmation = true
                }
                .disabled(doneCount == 0)
            }
        }
        .confirmationDialog(
            isRU ? "Сбросить отметки чек-листа?" : "Reset checklist progress?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button(isRU ? "Сбросить (\(doneCount))" : "Reset (\(doneCount))", role: .destructive) {
                resetChecklist()
            }
            Button(isRU ? "Отмена" : "Cancel", role: .cancel) {}
        }
    }

    private func toggleStep(_ id: String) {
        if completedIDs.contains(id) {
            completedIDs.remove(id)
        } else {
            completedIDs.insert(id)
        }
        let allDone = !checklist.steps.isEmpty && checklist.steps.allSatisfy { completedIDs.contains($0.id) }
        if allDone {
            AppHaptics.notifySuccess()
        } else {
            AppHaptics.selection()
        }
        FieldChecklistStore.saveCompletedIDs(completedIDs)
    }

    private func resetChecklist() {
        for step in checklist.steps {
            completedIDs.remove(step.id)
        }
        AppHaptics.impactLight()
        FieldChecklistStore.saveCompletedIDs(completedIDs)
    }
}
