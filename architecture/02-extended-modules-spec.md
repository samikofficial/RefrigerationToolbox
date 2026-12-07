# Спецификация расширенных инженерных модулей `M11`–`M15` (`02-extended-modules-spec.md`)

**Версия документа:** 1.0  
**Статус:** `DRAFT_FOR_AUDIT` — спецификация до написания Swift-кода (`AGENTS.md` §4, §2.9).  
**Связанные документы:** [AGENTS.md](../AGENTS.md), [00-system-architecture.md](00-system-architecture.md), [01-ten-modules-spec.md](01-ten-modules-spec.md), [03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md).  
**Источники правил BITZER:** [bitzer-hermann-notes.md](../research/rea/bitzer-hermann-notes.md), [bitzer-hermann-deep-dive.md](../research/rea/bitzer-hermann-deep-dive.md), [bitzer_operating_rules.json](../data/verified/bitzer_operating_rules.json).

---

## 0. Общие правила и соответствие исходному ТЗ из 10 модулей

Расширенные модули `M11`–`M15` закрывают 5 предметных направлений исходного ТЗ пользователя (не вошедших как отдельные решатели в первый проход `M01`–`M10`), сохраняя полную совместимость с уже реализованными `M01`–`M10` и будущей композицией `ProjectStore` ([03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md) §3.3 уже допускает `M11`–`M15`).

### Карта соответствия «10 модулей iOS-приложения ↔ 15 решателей `CalculationCore`»

| Раздел iOS UI (10 модулей ТЗ) | Решатель(и) `CalculationCore` | Роль в едином проекте и композиции |
| :--- | :--- | :--- |
| 1. Термодинамический цикл и `p-h` | `M01`, `M07` | Одноступенчатый цикл (`M01`), двухступенчатый/ECO (`M07`) |
| 2. Тепловой расчёт камеры | `M02` | Ограждения, инфильтрация, оттайка + порт нагрузки на `M01`/`M03` |
| 3. Подбор компрессоров и агрегатов | `M03` | `BITZER`/`Dorin`/`Copeland`/`Frascold`, `EN 12900` / `AHRI 540`, строгий конверт |
| 4. **Хладагенты, `P/T`, перегрев/переохлаждение и заправка** | **`M11`**, `M08` | Справочник/диагностика `P/T`, SH/SC (`M11`) + заправка EN 378 и ретрофит (`M08`) |
| 5. Теплообменники, ТРВ/ЭРВ, трубы и сосуды | `M04`, `M05`, `M06` | Испарители/конденсаторы (`M04`), ТРВ и гидравлика (`M05`), ресиверы и ТР ТС 032 (`M06`) |
| 6. Энергоэффективность и стоимость | `M09` | Бины температур наружного воздуха РФ, $\text{SCOP}$, тарифы `RUB` |
| 7. **Охлаждение и замораживание продуктов** | **`M12`** | Теплофизика продукта (до/ниже $T_{\text{cr}}$), время охлаждения/заморозки; питает `M02` |
| 8. **Электрика и автоматика** | **`M13`** | Токи, пуск (`DOL`/`PW`/`Y-Δ`/`FI`), кабели (ПУЭ-7), аппараты, уставки HP/LP и защиты |
| 9. **Судовые холодильные установки** | **`M14`** | РМРС (ч. XII), крен/дифферент, морская вода CuNi 90/10, резервирование, связь с `M02` |
| 10. **Чиллеры и промышленные ХС** | **`M15`** | Гликоли/рассолы (замерзание), теплообменники/насосы, `SEER`/`IPLV`, связь с `M07`/`M08` |
| *Сквозная сборка проекта (все разделы)* | `M10` | Агрегация `M01`–`M15`, проверка согласованности, BOM и отчёт `ReportEngine` |

> [!IMPORTANT]
> Инварианты `AGENTS.md` действуют без исключений:
> 1. **Ноль «голых» `Double`** в публичных контрактах — только типы `CoreUnits`.
> 2. **Ноль выдуманных констант** — все таблицы продуктов (`M12`), кабелей ПУЭ-7 (`M13`), углов/норм РМРС (`M14`), гликолей и весов `EN 14825`/`AHRI 550/590` (`M15`), а также LFL/ATEL/GWP (`M11`) передаются из `EquipmentDatabase` / `data/verified/` с обязательным `SourceCitation`. При отсутствии проверенных данных решатель обязан вернуть **blocker**, а не приблизительную оценку.
> 3. **Нет скрытой подмены хладагентов** (`R404A ≠ R507`, `R448A ≠ R449A`) и строгая привязка `dewPoint` (`Q=1`) для перегрева vs `bubblePoint` (`Q=0`) для переохлаждения.

---

## 1. Дополнения к `CoreUnits` (типизация границ для `M11`–`M15`)

Существующие типы `CoreUnits` (`Voltage`, `ElectricCurrent`, `Frequency`, `Area` включая `mm²`, `ThermalConductivity`, `SpecificHeatCapacity`, `DynamicViscosity`, `Density`, `Length`, `Volume`, `Mass`, `Pressure`, `PressureDelta`, `Temperature`, `TemperatureDelta`, `ElectricalPower`, `ThermalPower`, `COP`, `Percentage`) **переиспользуются** без дублирования.

Для строгого покрытия `M11`–`M15` добавляются следующие типы в `sources/CoreUnits/`:

| Новый тип `CoreUnits` | Единицы | Валидация / инварианты | Где применяется |
| :--- | :--- | :--- | :--- |
| `Angle` | `°` (`.degree`), `rad` (`.radian`) | Конечное значение; неотрицательное для допустимых пределов наклона | `M14` (статический/динамический крен и дифферент) |
| `KinematicViscosity` | `m²/s`, `mm²/s` (`.cSt`) | `> 0`, конечное | `M13`/`M15` (вязкость масел BITZER `cSt` и гликолей) |
| `PowerFactor` | безразмерный (`cos φ`) | `0 < rawValue <= 1.0` | `M13`, `M15` (1φ/3φ токи двигателей, падение напряжения) |
| `ElectricalResistivity` | `Ω·mm²/m`, `Ω·m` | `> 0` (или `LinearImpedance`: `Ω/km`) | `M13` (расчёт падения напряжения $\Delta U$ в кабелях по ПУЭ-7) |
| `ThermalDiffusivity` | `m²/s` | `> 0` (вычисляемый из $\lambda / (\rho c_p)$) | `M12` (число Био / нестационарное охлаждение по методу Планка) |

* Замечание по сечению жилы кабеля: используется `Area` (в `CoreUnits` уже есть `Area.Unit.squareMillimeter = "mm²"` и умножение/деление с `Length`), с проверкой `> 0 mm²` в `M13` — новый дублирующий тип не нужен.
* **Связь с `ReportEngine`:** при добавлении этих 5 типов в `CoreUnits` перечисление `ReportValue` в [03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md) §4.2 синхронно расширяется соответствующими кейсами (`angle`, `kinematicViscosity`, `powerFactor`, `electricalResistivity`, `thermalDiffusivity`).

---

## 2. `M11` — Хладагенты, таблицы `P/T`, перегрев и переохлаждение (ТЗ №4)

### Назначение и нормативная база
1. Двунаправленный инженерный справочник-конвертер `P ↔ T` насыщения для закрытого списка из 9 хладагентов (`R404A`, `R134a`, `R507`, `R448A`, `R449A`, `R32`, `R410A`, `R290`, `R717`) с явным разделением `bar(a)` vs `bar(g)` (через `AtmosphericReference`), `bubblePoint` (`Q=0`), `dewPoint` (`Q=1`), `midpoint` и температурного глайда.
2. Полевой диагностический калькулятор **перегрева** (SH) и **переохлаждения** (SC) по измеренным на установке давлению и температуре трубопровода.
3. Отображение метаданных безопасности, совместимости материалов/масел и ГП (только из `verified` записей с `SourceCitation`).

### Источники и правила BITZER
* **`A-500-501` / `A-501` / `AT-540` ([bitzer-hermann-notes.md](../research/rea/bitzer-hermann-notes.md) §1):**
  * Перегрев всасываемого газа (`Suction Superheat`) для зеотропных смесей (`R448A`, `R449A`, `R404A`) рассчитывается **строго от `dewPoint` (`Q=1`)**: $\Delta T_{\text{sh}} = T_{\text{measured,suction}} - T_{\text{dew}}(P_{\text{abs}})$.
  * Переохлаждение жидкости (`Liquid Subcooling`) рассчитывается **строго от `bubblePoint` (`Q=0`)**: $\Delta T_{\text{sc}} = T_{\text{bubble}}(P_{\text{abs}}) - T_{\text{measured,liquid}}$.
  * Стандарты рейтинга компрессоров (`EN 12900` / `AHRI 540`) привязывают обе температуры насыщения к `dewPoint`, но при полевой проверке SC в конденсаторе/жидкостной линии привязка `bubblePoint` обязательна (иначе для `R448A` с глайдом $\approx 6\,\Delta\text{K}$ ошибка в SC достигает $\approx 6\,\Delta\text{K}$!).

### Типизированные входы (`M11Input`)
* `mode: CalculationMode`
* `refrigerant: Refrigerant` (строго 1 из 9)
* `lookupOperation: M11Operation`:
  * `.pressureFromTemperature(temperature: Temperature, reference: TemperatureReference)`
  * `.temperatureFromPressure(pressure: Pressure, atmosphericReference: AtmosphericReference?)`
  * `.fieldSuperheatAndSubcooling(suctionPressure: Pressure, suctionGasTemp: Temperature, liquidPressure: Pressure, liquidTemp: Temperature, atmosphericReference: AtmosphericReference?)`
  * `.saturationTable(startTemp: Temperature, endTemp: Temperature, step: TemperatureDelta, atmosphericReference: AtmosphericReference?)`
* `verifiedMetadata: M11VerifiedRefrigerantMetadata?` (опциональные верифицированные поля из `EquipmentDatabase`/`data/verified/`: `gwp100`, `lfl`, `atelOrPracticalLimit`, допустимые масла, `SourceCitation`).

### Режимы: Быстрый vs Подробный
| Параметр | Режим `.fast` (явные допущения в `CalculationTrace`) | Режим `.detailed` |
| :--- | :--- | :--- |
| `AtmosphericReference` при `GaugePressure` | `1.01325 bar(a)` (стандартный уровень моря) — **явно в `explicitAssumptions`** | Обязательный явный ввод `AtmosphericReference` (или высоты/давления станции РФ); при `nil` — **blocker** |
| `TemperatureReference` для `P(T)` | `.dewPoint` (`EN 12900` / BITZER) — **явно в `explicitAssumptions`** | Обязательный явный выбор пользователя (`dewPoint` / `bubblePoint` / `midpoint`) |
| Критерий допустимости SH / SC в диагностике | Базовый ориентир для предупреждений: SH `< 5 ΔK` (риск влажного хода) и SH `> 20 ΔK` (перегрев обмоток/нагнетания), SC `< 2 ΔK` (риск флеш-газа) — **явно в `explicitAssumptions` как диагностические пороги, не границы конкретного компрессора** | Сравнение с конкретным `min_suction_superheat_k` / `max_suction_gas_temp_c` из выбранного `OperatingEnvelopeRecord` (`M03`) |

### Типизированные выходы (`M11Output`)
* `refrigerant: Refrigerant`, `safetyClass: ASHRAESafetyClass`, `glideClassification: GlideClassification`, `isCopperCompatible: Bool`
* `saturationPoint: M11SaturationPoint?` (`pressureAbs: AbsolutePressure`, `pressureGauge: GaugePressure`, `bubbleTemp: Temperature`, `dewTemp: Temperature`, `midpointTemp: Temperature`, `glide: TemperatureDelta`)
* `fieldDiagnostics: M11FieldDiagnostics?`:
  * `suctionSaturation: SaturationPair`, `measuredSuctionTemp: Temperature`, `superheatVsDew: TemperatureDelta`, `superheatZoneStatus: M11DiagnosticBand` (`wetCompressionRisk` / `normal` / `excessiveSuperheat`)
  * `liquidSaturation: SaturationPair`, `measuredLiquidTemp: Temperature`, `subcoolingVsBubble: TemperatureDelta`, `subcoolingStatus: M11DiagnosticBand` (`flashGasRisk` / `normal` / `highSubcooling`)
  * `inferredWrongDewSubcooling: TemperatureDelta?` (показывается информационно только как предупреждение об ошибке чтения манометрического коллектора при использовании `dew` вместо `bubble` для смеси!)
* `tableRows: [M11SaturationPoint]` (для табличного просмотра P/T)
* `metadataCitations: [SourceCitation]` (для `GWP` / `LFL` / `ATEL`, если приложены `verifiedMetadata`).

### Предупреждения и блокировки
* **Blocker:** `T` или `P` вне границ EOS `ThermoEngine` (тройная точка / критическая точка / сверхкритика в сублинейной таблице `P/T`); `step <= 0 ΔK` или слишком большой диапазон таблицы (`> 500` строк); отрицательный вычисленный SH (`< 0 ΔK` → двухфазная смесь / залив компрессора жидкостью — критическая авария!) или отрицательный SC (`< 0 ΔK` → парообразование в жидкостной линии); отсутствие `AtmosphericReference` при `bar(g)` в `.detailed` режиме.
* **Warning:** зеотропный глайд `> 1 ΔK` (напоминание о `dew` для SH и `bubble` для SC); SH `< 5 ΔK` (или ниже порога конверта `M03`); класс безопасности `A2L` / `A3` / `B2L`; `R717` несовместимость с медью; отсутствие `verifiedMetadata` (GWP/LFL не показываются, вместо них явная пометка).

### Требования к Golden и Boundary тестам
* **Golden Tests:** сверка точек `P/T` (`bubble`, `dew`, `glide`) с эталонными таблицами CoolProp/NIST для всех 9 хладагентов (`R404A`, `R134a`, `R507`, `R448A`, `R449A`, `R32`, `R410A`, `R290`, `R717`) при `-40 °C`, `0 °C`, `+40 °C`; ручная проверка полевого SH/SC на `R448A` (разница между `bubble` и `dew` должна точно равняться `glide`).
* **Boundary Tests:** критическое давление/температура `R410A`/`R32`; давление ниже тройной точки; отрицательный перегрев / отрицательное переохлаждение; `R448A != R449A` и `R404A != R507`; `bar(g)` в `.detailed` без `AtmosphericReference`.

---

## 3. `M12` — Охлаждение и замораживание продуктов (ТЗ №7)

### Назначение и нормативная база
Независимый расчёт теплофизической нагрузки от охлаждения и замораживания пищевых продуктов (или других твёрдых грузов) и расчётного времени тепловой обработки в камерах охлаждения, заморозки и камерах хранения, с передачей суточной/пиковой нагрузки в `M02` (`Q2`).
* **База:** методика расчёта теплопритоков при охлаждении/замораживании (РФ: ВНИХИ / «Холодильная техника» / РД), закон охлаждения и модель Планка (Plank) для времени замораживания с явной геометрической формой и коэффициентом теплоотдачи, таблица `product_thermal_properties` ([03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md) §5.3).

### Типизированные входы (`M12Input`)
* `mode: CalculationMode`
* `product: M12ProductPropertySource`:
  * Либо запись `ProductThermalRecord` из `EquipmentDatabase` (`data/verified/` с `source_id`: `c_p_above_freezing`, `c_p_below_freezing`, `latent_heat_freezing`, `freezing_temp_c`, опционально `respiration_heat_w_per_kg_or_tonne`, `recommended_storage_temp_c`, `density_kg_m3`, `thermal_conductivity_frozen_w_mk`),
  * Либо явный пользовательский ввод всех 5 теплофизических свойств (`M12CustomProductProperties` с обязательным полем `sourceNote: String`).
* `batchMass: Mass` (масса загружаемой партии, $> 0\,\text{kg}$)
* `initialProductTemp: Temperature` ($T_{\text{нач}}$)
* `targetProductTemp: Temperature` ($T_{\text{кон}}$, $\le T_{\text{нач}}$ для охлаждения/заморозки)
* `processDuration: TimeDuration` (заданное время процесса $\tau_{\text{охл/зам}}$, либо режим расчёта требуемого времени по $\alpha_{\text{конв}}$ и геометрии)
* `packaging: M12PackagingSpec?` (масса тары/упаковки `Mass`, удельная теплоёмкость тары `SpecificHeatCapacity`, термическое сопротивление упаковки `ThermalResistance?`)
* `chamberAirTemp: Temperature` и `airHeatTransferCoeff: HeatTransferCoeff?` (для оценки времени заморозки/охлаждения и проверки $\Delta T$)
* `geometry: M12ProductGeometry?` (`.slab(thickness: Length)`, `.cylinder(diameter: Length)`, `.sphere(diameter: Length)`, коэффициенты формы Планка $P, R$ выводятся строго из классической аналитической геометрии Планка).

### Режимы: Быстрый vs Подробный
| Параметр | Режим `.fast` (явные допущения в `CalculationTrace`) | Режим `.detailed` |
| :--- | :--- | :--- |
| Теплоприток от тары/упаковки | `0 kg` (тара не учитывается) — **явно в `explicitAssumptions`** | Обязательный явный `packaging` (`Mass` + `SpecificHeatCapacity` или явный признак «без тары») |
| Расчёт времени заморозки / $Bi$ | Только балансовая тепловая нагрузка $Q_2 = \Delta H_{\text{batch}} / \tau$; оценка времени не выдаётся, если нет геометрии и $\alpha$ | Обязательные `geometry`, `airHeatTransferCoeff`, `packaging.thermalResistance`, расчёт числа Био $Bi$ и времени по Планку |
| Неравномерность (пик загрузки) | Коэффициент неравномерности `1.0` (средняя за время $\tau$) — **явно в `explicitAssumptions`** | Явный коэффициент часовой неравномерности загрузки (`DimensionlessRatio >= 1.0`) |

### Типизированные выходы (`M12Output`)
* `sensibleHeatAboveFreezing: ThermalEnergy` ($m \cdot c_{p,\text{охл}} \cdot \Delta T_1$)
* `latentHeatOfFreezing: ThermalEnergy` ($m \cdot r_{\text{зам}}$, только если $T_{\text{кон}} < T_{\text{cr}} < T_{\text{нач}}$; при частичном переходе $T_{\text{кон}} = T_{\text{cr}}$ или $T_{\text{нач}} < T_{\text{cr}}$ разделяется строго по интервалам)
* `sensibleHeatBelowFreezing: ThermalEnergy` ($m \cdot c_{p,\text{зам}} \cdot \Delta T_2$)
* `packagingHeat: ThermalEnergy` ($m_{\text{тары}} \cdot c_{p,\text{тары}} \cdot (T_{\text{нач}} - T_{\text{кон}})$)
* `respirationHeatPower: ThermalPower` (для живых растительных продуктов, строго из `verified` таблицы)
* `totalProductHeatEnergy: ThermalEnergy`
* `averageCoolingThermalPower: ThermalPower` ($E_{\text{total}} / \tau$) и `peakCoolingThermalPower: ThermalPower`
* `estimatedProcessDuration: TimeDuration?` (время по модели Планка, только при наличии полной геометрии, $T_{\text{возд}} < T_{\text{cr}}$ и теплопроводности в замороженном состоянии)
* `biotNumber: DimensionlessRatio?`.

### Предупреждения и блокировки
* **Blocker:** отсутствие проверенных свойств продукта (запись из `product_thermal_properties` отсутствует, а пользовательский ввод неполон — запрещено придумывать `cp` или `latent_heat`!); `batchMass <= 0 kg` или `processDuration <= 0 s`; `targetProductTemp > initialProductTemp` (не является охлаждением/заморозкой); **`targetProductTemp < chamberAirTemp`** (нарушение второго начала термодинамики: продукт физически нельзя охладить ниже температуры воздуха в камере!); при расчёте времени заморозки `chamberAirTemp >= freezingTemp` (замораживание физически невозможно!); `airHeatTransferCoeff <= 0` при расчёте времени.
* **Warning:** использование пользовательских свойств продукта без `verified` статуса в каталоге; несовпадение рекомендуемой температуры хранения с температурой камеры; слишком высокая интенсивность испарения/усушки или отсутствие учёта теплоты дыхания при длительном хранении живых продуктов.

### Требования к Golden и Boundary тестам
* **Golden Tests:** ручной аналитический расчёт (три участка: $+20 \to -1\,^\circ\text{C}$, фазовый переход при $-1\,^\circ\text{C}$, $-1 \to -18\,^\circ\text{C}$ + тара) и проверка времени замораживания по формуле Планка для пластины/блока (`data/golden/m12/`).
* **Boundary Tests:** охлаждение без замораживания ($T_{\text{кон}} > T_{\text{cr}} \implies E_{\text{latent}} = 0$); продукт уже заморожен ($T_{\text{нач}} < T_{\text{cr}} \implies E_{\text{above}} = 0, E_{\text{latent}} = 0$); попытка заморозить при $T_{\text{возд}} \ge T_{\text{cr}}$ (blocker); отсутствие `c_p_below_freezing` при пересечении $T_{\text{cr}}$ (blocker); нулевая масса или нулевое время.

---

## 4. `M13` — Электрика и автоматика холодильной установки (ТЗ №8)

### Назначение и нормативная база
1. Электрический расчёт приводов установки: расчётные рабочие токи (`FLA`/`MRA`), пусковые токи (`LRA`) с учётом способа пуска, корректировка тока при отклонении напряжения сети.
2. Подбор сечения кабелей и проверка потери напряжения $\Delta U\%$ по **РФ ПУЭ-7 (гл. 1.3)** и **ГОСТ 31996-2012** из верифицированной таблицы `electrical_conductor_tables`.
3. Подбор коммутационных аппаратов (автоматический выключатель, пускатель/контактор AC-3) по правилам производителей (в частности BITZER `KP-101-2-RUS`, `SP-100-6-EN`, `KT-420`/`ST-420`).
4. Формирование уставок и карты автоматики безопасности: реле высокого и низкого давления (`HP`/`LP` строго от `ThermoEngine` + `PS` компрессора/сосудов), дифференциальное реле давления масла (`Delta-P II` / масляный выключатель) и контроллер защиты компрессора (`INT69`, `SE-B1`/`SE-B2`/`SE-B3`, `SE-i1`, `CM-RC-01`, `CM-SW-01`).

### Подтверждённые правила BITZER (из `data/verified/bitzer_operating_rules.json` и `research/rea/`)
* **Пересчёт пускового тока (`LRA`, примечание `4` на `Amp. 4` в `bitzer-kp-101-rus`, p.6):** допуск напряжения сети `±10%` вокруг среднего `400 В` (`230 В`); множители `0.95` при `380 В` (`220 В`) и `1.05` при `420 В` (`240 В`) относятся **строго к пусковому току заторможенного ротора (`LRA`)**! Для **рабочего тока (`FLA`/`MRA`)** при постоянной мощности на валу ток изменяется обратно пропорционально напряжению ($I \propto P / (\sqrt{3}\,U\cos\varphi)$, т.е. при `380 В` рабочий ток **растёт**), а паспортный `MRA` при пониженном напряжении никогда не занижается коэффициентом `0.95`.
* **Контакторы AC-3 для `Part-Winding` (`bitzer-kp-101-rus`, p.6; `bitzer-sp-100`, p.17):** каждый из двух контакторов схемы `PW 50/50` выбирается минимум на **`60%` от `MRA`** (`max_operating_current_a`) из-за несимметрии токов полуобмоток при пуске; контактор должен учитывать максимальный рабочий ток и мощность на `50 Hz`.
* **Внешний ЧРП (`External FI`, `KT-420`/`ST-420`, `bitzer_operating_rules.json`):**
  * Запрещено одновременное использование ЧРП и механического отключения цилиндров `CR` на поршневых (`ECOLINE`) — риск перегрева двигателя из-за нехватки массового расхода газа;
  * На винтовых `CS` с модулем `CM-SW-01` в режиме ЧРП работа золотника частичной нагрузки запрещена (после пуска золотник переходит на `100%`);
  * На `ECOLINE Tandem` с ЧРП обязательна система выравнивания уровня масла;
  * Частота ЧРП проверяется строго по допустимому диапазону конкретной серии (`HS.53–85`: `20–75 Hz`, `HSNP74/85`: `20–70 Hz`, `HS.95`: `20–60 Hz`, `CS`: `25–60 Hz`, `ECOLINE`: до `70 Hz` при наличии `min_hz` в каталоге).
* **Защита `SE-i1` (`bitzer-csh-csw`, p.10):** обязательна при $T_c > 80\,^\circ\text{C}$ для применимых моделей `CSH`.

### Типизированные входы (`M13Input`)
* `mode: CalculationMode`
* `supplySpec`: `phaseCount: M13PhaseCount` (`singlePhase` | `threePhase`), `nominalVoltage: Voltage` (напр. `230 V` или `380/400 V`), `supplyFrequency: Frequency`, `powerFactor: PowerFactor?`
* `loads: [M13ElectricalLoadItem]`:
  * идентификатор (`compressor`, `condenserFan`, `evaporatorFan`, `pump`, `defrostHeater`),
  * либо `electricalPower: ElectricalPower`, либо явные каталожные `maxOperatingCurrentMRA: ElectricCurrent?`, `lockedRotorCurrentLRA: ElectricCurrent?`, `startingMethod: M13StartingMethod` (`.directOnLine`, `.partWinding50_50`, `.partWinding60_40`, `.starDelta`, `.softStarter`, `.externalVFD(minHz: Frequency, maxHz: Frequency)`),
  * совместимость с правилами серии компрессора (наличие механического CR/золотника, модель тандема, $T_c$ из `M03`/`M01`).
* `cableSpec: M13CableSizingSpec?`: длина линии (`Length`), материал (`copper` / `aluminum`), способ прокладки, `maxAllowedVoltageDrop: Percentage`, `ambientTempForCable: Temperature`, таблица допустимых длительных токов и удельного сопротивления `electrical_conductor_tables` из `EquipmentDatabase`/`data/verified/` (с `SourceCitation`).
* `automationPressureSpec: M13AutomationPressureSpec?`: `refrigerant`, `evaporatingTemp` / `condensingTemp` (`TemperatureReference`), `compressorMaxLP: GaugePressure`, `compressorMaxHP: GaugePressure`, `vesselPS: GaugePressure?`, `oilPumpType` (`centrifugal` | `gearPumpWithDeltaPII`), `atmosphericReference`.

### Режимы: Быстрый vs Подробный
| Параметр | Режим `.fast` (явные допущения в `CalculationTrace`) | Режим `.detailed` |
| :--- | :--- | :--- |
| Коэффициент мощности `cos φ` (если ток вычисляется из `ElectricalPower`) | Не придумывается молча! Если у нагрузки задан `MRA`, используется `MRA`; если задан только `ElectricalPower` и `cos φ == nil` — при расчёте тока **blocker** (или в `.fast` явное допущение по паспорту типа двигателя только при наличии `SourceCitation` на серию) | Обязательный явный `PowerFactor` для каждой индуктивной нагрузки без паспортного `MRA` |
| Потеря напряжения $\Delta U\%$ в кабеле | Допустимый порог `5.0%` (стандартный ориентир без учёта протяжённого освещения) — **явно в `explicitAssumptions`**, но **таблица ПУЭ-7 всё равно обязательна!** | Обязательный ввод допустимого $\Delta U\%$ (пуск и установившийся режим) и температурного поправочного коэффициента из ПУЭ-7 |
| Температура окружающей среды прокладки кабеля | `25 °C` (номинальная база таблиц ПУЭ-7 в воздухе) — **явно в `explicitAssumptions`** | Обязательный явный ввод температуры среды и числа совместно проложенных кабелей |

### Типизированные выходы (`M13Output`)
* `loadEvaluations: [M13LoadElectricalResult]` (рабочий ток, расчётный пусковой ток с учётом `startingMethod`, требуемый номинал контактора AC-3 — включая правило `>= 0.60 * MRA` для `Part-Winding` — и уставка теплового/электронного реле)
* `totalRunningCurrent: ElectricCurrent`, `totalElectricalPower: ElectricalPower`, `peakInrushCurrent: ElectricCurrent`
* `cableSelections: [M13CableResult]` (подобранное сечение `Area` в `mm²`, допустимый ток по ПУЭ-7 с поправкой, расчётное падение напряжения `Voltage` и `Percentage`, `sourceId`)
* `pressureSetpoints: M13PressureSwitchSetpoints?`:
  * `hpCutoutMax: GaugePressure` (строго $\le \min(\text{compressorMaxHP}, \text{vesselPS}) \cdot k_{\text{safety}}$ с указанием `AtmosphericReference`, и выше рабочего $P_c$),
  * `lpPumpdownCutout: GaugePressure` и `lpSafetyMinimum: GaugePressure`,
  * матрица требуемых модулей защиты (`INT69` / `SE-B` / `SE-i1` / `Delta-P II` / `CM-RC-01` / `CM-SW-01`) с цитатами на документы BITZER.

### Предупреждения и блокировки
* **Blocker:** отсутствует верифицированная таблица ПУЭ-7 `electrical_conductor_tables` при запросе подбора кабеля; одновременное включение `External FI` + механического `CR` на `ECOLINE` или `External FI` + работа золотника на `CS` с `CM-SW-01` (`bitzer_operating_rules.json`); рабочий ток превышает все доступные сечения или $\Delta U\%$ выше лимита; `HP` уставка выше допустимого `PS` сосуда (`M06`) или `max_hp_bar_g` компрессора; напряжение сети отклоняется более чем на `±10%` от номинала мотора; частота ЧРП выходит за пределы серии.
* **Warning:** `Part-Winding` выбран без подтверждения `Delta-P II` / разгрузки пуска; высокий пусковой ток `DOL` относительно сети; необходимость `SE-i1` при $T_c > 80\,^\circ\text{C}$ (`CSH`); необходимость контроля уровня масла на тандеме с ЧРП.

### Требования к Golden и Boundary тестам
* **Golden Tests:** проверка расчёта 3φ тока по $P = \sqrt{3} U I \cos\varphi$, расчёта пусковых токов `DOL` vs `Y-Δ` (`1/3 LRA`), проверки `Part-Winding` контакторов (`>= 0.60 * MRA` по `bitzer-kp-101-rus` p.6), расчёта $\Delta U\%$ и проверки уставок HP/LP против `ThermoEngine` (`data/golden/m13/`).
* **Boundary Tests:** отсутствие таблицы ПУЭ-7 → blocker; `External FI + CR` на `ECOLINE` → blocker; `voltage` за пределами `±10%` → blocker; `HP cutout > max_hp_bar_g` → blocker; `cos φ = 0` или `> 1` → `UnitError`.

---

## 5. `M14` — Судовые холодильные установки (ТЗ №9)

### Назначение и нормативная база
Специализированный инженерный расчёт и проверка соответствия для судовых холодильных установок (провизионных камер, систем кондиционирования, рефрижераторных трюмов) по правилам классификационных обществ — в первую очередь **РМРС (Российский морской регистр судоходства, Правила классификации и постройки морских судов, Часть XII «Холодильные установки»)** и морским требованиям производителей компрессоров/конденсаторов (**BITZER Marine Version** `KP-180` p.35/39, морские конденсаторы `McDEW` / `K..B` с трубками `CuNi 90/10`, одобрения `RS` / `DNV` / `LR` / `BV`).

### Принцип запрета выдуманных норм
Углы статического/динамического крена и дифферента, расчётные температуры забортной воды по районам плавания (неограниченный / тропики / ледовый класс) и требования к резервированию компрессоров/насосов зависят от конкретного класса судна и редакции Правил РМРС (или DNV/LR). **Запрещено «зашивать» универсальные углы или температуры воды как магические константы** без записи в `normative_limits` с `SourceCitation`.

### Типизированные входы (`M14Input`)
* `mode: CalculationMode`
* `classificationRuleSet: M14ClassificationProfile` (например `rmrsPartXII`, `dnv`, `lr`, `bv`)
* `verifiedMarineLimits: M14VerifiedMarineLimits?` (из `EquipmentDatabase.normative_limits` с обязательным `SourceCitation`: допустимый статический/динамический крен `maxStaticList`, `maxDynamicRoll`, статический/динамический дифферент `maxStaticTrim`, `maxDynamicPitch`, макс. расчётная температура забортной воды `maxSeawaterTemp`, мин. требуемое резервирование компрессоров/насосов)
* `vesselDesignConditions`:
  * `designSeawaterTemp: Temperature` (температура забортной воды)
  * `seawaterSalinity: DimensionlessRatio?` (солёность для поправки $\rho, c_p$ воды или ссылки на `secondary_fluid_properties`)
  * `vesselStaticList: Angle`, `vesselDynamicRoll: Angle`, `vesselStaticTrim: Angle`, `vesselDynamicPitch: Angle`
* `equipmentMarineCapability`:
  * `isMarineCertifiedCompressor: Bool`, `hasMarineOilManagement: Bool` (спецкартер / маслонасос для наклонов, `bitzer-kp-180` p.35),
  * `ratedMaxStaticList: Angle?`, `ratedMaxDynamicRoll: Angle?`, `ratedMaxStaticTrim: Angle?`, `ratedMaxDynamicPitch: Angle?`,
  * `condenserTubeMaterial: M14TubeMaterial` (`.cuNi90_10`, `.cuNi70_30`, `.titanium`, `.copper`, `.carbonSteel`),
  * `condenserFoulingFactor: ThermalResistance?`,
  * `installedCompressorCount: Int`, `requiredOperatingCompressorsForDesignLoad: Int`, `installedSeawaterPumpsCount: Int`,
  * `refrigerant: Refrigerant`, `machineryRoomVentilationVerified: Bool`
* `cargoHoldLoadLink: ThermalPower?` (опциональная связь с `M02` — требуемая холодопроизводительность судовых провизионных камер / трюмов).

### Режимы: Быстрый vs Подробный
| Параметр | Режим `.fast` (явные допущения в `CalculationTrace`) | Режим `.detailed` |
| :--- | :--- | :--- |
| Профиль загрязнения морского конденсатора `foulingFactor` | Стандартное чистое допущение пресного `WV` **запрещено для морской воды!** При отсутствии `condenserFoulingFactor` в `.fast` — **warning** о необходимости морского коэффициента загрязнения, или использование только при наличии верифицированного значения в `verifiedMarineLimits` | Обязательный явный `condenserFoulingFactor: ThermalResistance` для забортной воды |
| Расчётная температура забортной воды и углы крена | При наличии `verifiedMarineLimits` — сверка с пределами; без `verifiedMarineLimits` — **blocker** | Обязательные все 4 угла судна (`static/dynamic list & trim`), индивидуальные пределы оборудования (`ratedMax*`) и проверка кратности резервирования по РМРС |
| Сопоставление с `M02` | Проверка достаточности $N_{\text{work}}$ рабочих компрессоров без учёта одного резервного | Проверка условия $(N_{\text{installed}} - N_{\text{standby}}) \cdot Q_{0,\text{unit}} \ge Q_{\text{треб,M02}}$ при максимальной забортной воде |

### Типизированные выходы (`M14Output`)
* `inclinationCheckPassed: Bool` (сравнение по всем 4 осям: $\max(\text{судовые углы},\ \text{требуемый норматив РМРС}) \le \text{допуск оборудования}$, т.е. паспортная стойкость оборудования по крену/дифференту не ниже ни расчётных углов судна, ни минимальных требований классификационного общества)
* `seawaterCondensingCheck`: `designSeawaterTemp`, расчетный температурный напор до конденсации `minApproachToSeawater`, оценка совместимости материала трубок с морской водой
* `redundancyCompliance`: `isRedundant`, `availableStandbyCompressors: Int`, `availableStandbyPumps: Int`, `effectiveInstalledCapacityRatio: DimensionlessRatio?` (относительно `cargoHoldLoadLink`)
* `classificationComplianceStatus: M14ComplianceStatus` (`.compliant` / `.compliantWithConditions` / `.nonCompliant`)
* `requiredMarineKitChecklist: [String]` (морской картер/маслонасос, морская окраска, сертифицированный теплообменник, запорная арматура, сигнализация и вентиляция РМРС).

### Предупреждения и блокировки
* **Blocker:** отсутствие `verifiedMarineLimits` с `SourceCitation` (запрещено выдумывать требования РМРС); превышение любого из углов крена/дифферента над допустимым пределом компрессора/системы; `condenserTubeMaterial == .copper` или `.carbonSteel` на прямой проточной забортной воде (коррозионное разрушение — требуются `.cuNi90_10`, `.cuNi70_30` или `.titanium`); отсутствие резервного компрессора или резервного насоса забортной воды, если норматив требует `standby >= 1`; $Q_{0,\text{резерв-учтён}} < Q_{\text{треб,M02}}$; `isMarineCertifiedCompressor == false` или `hasMarineOilManagement == false` при ненулевых углах; использование хладагентов с запрещённым классом в невентилируемом судовом помещении.
* **Warning:** `R717` (`B2L`) / `R290` (`A3`) на судне требуют отдельного машинного отделения повышенной безопасности и полного одобрения Регистра; `R448A`/`R449A` требуют проверки доступности в портах захода и перегрева по `dewPoint`; повышенный тепловой напор при тропической температуре забортной воды.

### Требования к Golden и Boundary тестам
* **Golden Tests:** контрольный кейс провизионной установки с верифицированными пределами `M14VerifiedMarineLimits`: проверка прохождения всех 4 углов крена/дифферента, наличия 1 резервного компрессора/насоса, `CuNi 90/10` конденсатора и покрытия нагрузки `M02` (`data/golden/m14/`).
* **Boundary Tests:** отсутствие `verifiedMarineLimits` (blocker); превышение динамического крена на `0.1°` (blocker); медные трубки конденсатора на морской воде (blocker); 1 компрессор без резерва при требовании резервирования (blocker); `Angle < 0` → `UnitError`.

---

## 6. `M15` — Чиллеры и промышленные холодильные системы (ТЗ №10)

### Назначение и нормативная база
1. Тепловой и гидравлический расчёт испарителей и контуров **промежуточного хладоносителя (чиллеры)** на воде, водном растворе этиленгликоля (`MEG`), пропиленгликоля (`MPG`) и промышленных рассолах на базе **верифицированных** свойств `secondary_fluid_properties` ([03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md) §5.3).
2. Расчёт расхода хладоносителя, перепада давления в теплообменнике/контуре, требуемой полезной и валовой электрической мощности циркуляционного насоса и теплопритоков от работы насоса.
3. Оценка **сезонной энергоэффективности чиллера** (`SEER` по **EN 14825**, `ESEER` / `IPLV` по **AHRI 550/590**) для многоконтурных, ступенчатых (`CSH`/`CSW`/`HS`) и инверторных систем (`CSVH`/`CSVW`, `External FI`, `ORBIT`), с явными цитируемыми весовыми коэффициентами точек нагрузки (только из `verified` источника — никогда не зашиваются без ссылки!).
4. Связь с промышленными системами на `R717` (`OS.A`, аммиачные чиллеры, `M07`) и углеводородах (`R290`, `M08` EN 378-1).

### Правила BITZER (из [bitzer-hermann-deep-dive.md](../research/rea/bitzer-hermann-deep-dive.md) и [bitzer_operating_rules.json](../data/verified/bitzer_operating_rules.json))
* **Кожухотрубные испарители DX (`SQD`, `DB-260`):**
  * Стандартное допущение Быстрого режима `DB-260`: хладоноситель `12/7 °C`, кипение `dew = 4 °C`, перегрев `5 K`, переохлаждение `5 K`, загрязнение `0.000018 m²·K/W`, макс. $\Delta P$ по кожуху хладоносителя `50 kPa`, целевой $\Delta P$ по фреону `250 kPa`;
  * Температурные пределы серии `SQD`: стандартное исполнение до `-10 °C`, низкотемпературное до `-40 °C`.
* **Регулирование производительности винтовых чиллеров (`bitzer-csh-csw`, p.11):**
  * На серии `CS` в диапазоне `100%..75-80%` нагрузки механическое золотниковое регулирование (`CR`) энергетически выгоднее, а ниже `75-80%` — выгоднее частотное регулирование (`FI`).
  * В режиме `ECO` на `HS.53–74` доступно только ступенчатое регулирование `CR 75%` (полное отключение используется только на пуске).

### Типизированные входы (`M15Input`)
* `mode: CalculationMode`
* `refrigerant: Refrigerant`, `evaporatingTemp: Temperature`, `condensingTemp: Temperature`, `tempReference: TemperatureReference?`
* `secondaryFluid`: `fluidKind` (`water` | `ethyleneGlycol` | `propyleneGlycol` | `brine`), `concentration: Percentage`, `inletTemp: Temperature`, `outletTemp: Temperature`, `verifiedFluidProperties: M15VerifiedSecondaryFluidPoint` (плотность $\rho$, теплоёмкость $c_p$, динамическая вязкость $\mu$, теплопроводность $k$, **температура кристаллизации $T_{\text{freeze}}$** и пределы валидности `[t_min, t_max]` с `SourceCitation`)
* `requiredFreezeMargin: TemperatureDelta?` (запас от минимальной температуры хладагента в испарителе/хладоносителя $T_{\text{опасн}} = \min(T_{\text{evap,bubble}}, T_{\text{out}})$ до $T_{\text{freeze}}$; при отсутствии явного `evapSaturation` используется `ThermoEngine.saturationPressures(..., reference: resolvedRef).bubbleTemp`, чтобы учесть температурный глайд зеотропных смесей `R448A`/`R449A`!)
* `coolingDuty: ThermalPower` (полезная холодопроизводительность чиллера на потребителе)
* `hydraulicLoop`: `evaporatorPressureDrop: PressureDelta`, `externalLoopPressureDrop: PressureDelta?`, `pumpEfficiency: Percentage?`, `motorEfficiency: Percentage?`, `includePumpHeatInChillerLoad: Bool`
* `seasonalEfficiencySpec: M15SeasonalRatingSpec?` (опционально: 4-точечный профиль нагрузки `100%`, `75%`, `50%`, `25%` + стандартные веса `A, B, C, D` из верифицированного `SourceCitation` и измеренные/рассчитанные через `M03` пары `(Q_i, P_el_i)` — включая вспомогательную мощность насоса/вентиляторов согласно методике!).

### Режимы: Быстрый vs Подробный
| Параметр | Режим `.fast` (явные допущения в `CalculationTrace`) | Режим `.detailed` |
| :--- | :--- | :--- |
| Запас до точки замерзания хладоносителя | `5.0 ΔK` относительно $\min(T_{\text{evap,bubble}}, T_{\text{out}})$ (`bubblePoint` через `ThermoEngine`) — **явно в `explicitAssumptions`** | Обязательный явный ввод `requiredFreezeMargin` пользователем; проверка относительно $T_{\text{evap,bubble}}$ |
| Загрязнение испарителя `SQD` | `0.000018 m²·K/W` (`BITZER DB-260`) — **явно в `explicitAssumptions`** | Обязательный явный ввод `ThermalResistance` |
| Теплоприток насоса и КПД насоса | Если `externalLoopPressureDrop == nil`: рассчитывается только перепад по испарителю без потерь трассы (`explicitAssumptions`); при расчёте насоса без заданных КПД — **blocker** (либо явное допущение, если задано `pumpEfficiency`) | Обязательные `externalLoopPressureDrop`, `pumpEfficiency`, `motorEfficiency`, учёт `Q_pump` в полной нагрузке испарителя ($Q_{\text{evap}} = Q_{\text{user}} + Q_{\text{pump}}$) |
| Сезонный рейтинг (`SEER`/`IPLV`) | Только при явной передаче всех 4 точек и весов с `SourceCitation` | Все 4 точки, проверенные через конверт `M03` на соответствующих $T_{c,i}$ и ступенях/ПЧ + учёт вспомогательных потребителей |

### Типизированные выходы (`M15Output`)
* `secondaryFluidMassFlow: MassFlow` ($\dot{m} = Q_{\text{evap}} / (c_p \cdot \Delta T)$) и `secondaryFluidVolumeFlow: VolumeFlow` ($\dot{V} = \dot{m} / \rho$)
* `freezeSafetyMargin: TemperatureDelta` ($\min(T_{\text{evap,bubble}}, T_{\text{out}}) - T_{\text{freeze}}$)
* `totalLoopPressureDrop: PressureDelta` ($\Delta P_{\text{evap}} + \Delta P_{\text{loop}}$)
* `pumpHydraulicPower: MechanicalPower`, `pumpElectricalPower: ElectricalPower?`, `pumpHeatRejectionToLoop: ThermalPower?`
* `totalEvaporatorLoad: ThermalPower` ($Q_{\text{user}} + Q_{\text{pump}}$, если включён учёт тепла насоса)
* `seasonalEfficiency: M15SeasonalEfficiencyResult?` (`standardName`, `weightedSeasonalCOP: COP`, `partLoadPointsSummary`, `sourceCitation`)
* `industrialComplianceHints: [String]` (напр., предупреждение об аммиаке `R717` / `OS.A` и запрете меди в теплообменнике; ссылка на `M08` для предельной заправки `R290`).

### Предупреждения и блокировки
* **Blocker:** $\min(T_{\text{evap,bubble}}, T_{\text{out}}) \le T_{\text{freeze}} + \text{requiredFreezeMargin}$ или $T_{\text{evap,bubble}} \le T_{\text{freeze}}$ (критический риск замерзания и разрыва пластин/трубок испарителя, включая температурный глайд зеотропов на входе в испаритель!); `inletTemp <= outletTemp` (в режиме охлаждения); температура или концентрация гликоля за пределами верифицированной таблицы `verifiedFluidProperties` (экстраполяция запрещена!); отсутствие `verifiedFluidProperties` с `SourceCitation`; сумма весов в `seasonalEfficiencySpec` $\ne 1.0$ (допуск $10^{-4}$); превышение `evaporatorPressureDrop > 50 kPa` при активном ограничении `SQD` (или `> maxShellPressureDrop`); `R717` при медном/латунном ПТО испарителе.
* **Warning:** высокая вязкость охлаждённого гликоля (`ламинарный / переходный режим`, резкий рост $\Delta P$ насоса и снижение теплоотдачи); работа `CS` ниже `75%` без ЧРП (снижение КПД на золотнике); работа `HS.53–74` в `ECO` при несовместимой ступени `CR < 75%`.

### Требования к Golden и Boundary тестам
* **Golden Tests:**
  * Водный чиллер `12/7 °C` (50 kW): ручная проверка $\dot{m} \approx 50 / (4.186 \cdot 5) \approx 2.389\,\text{kg/s}$, $\dot{V}$, гидравлической и электрической мощности насоса, теплопритока насоса в `Q_evap`;
  * 4-точечный расчёт взвешенного `SEER` / `IPLV` на верифицированных весах (`data/golden/m15/`).
* **Boundary Tests:**
  * Чистая вода при `T_out = +2 °C`, `T_evap = -2 °C` (`T_freeze = 0 °C`) → **blocker** угрозы замерзания;
  * Попытка экстраполяции свойств этиленгликоля за пределы `[t_min, t_max]` таблицы → **blocker**;
  * Сумма весов в `seasonalEfficiencySpec` $\ne 1.0$ → **blocker**;
  * `T_in <= T_out` (нулевой или обратный перепад) → **blocker**;
  * `R717` + медный испаритель → **blocker**.

---

## 7. Зависимости от базы данных и порядок внедрения

1. **До начала реализации `M11`–`M15` в коде:**
   * Настоящая спецификация проходит независимый аудит `@auditor` (`cross-review`).
   * В `sources/` и `data/verified/` вносятся первоисточники: ПУЭ-7 (кабельные таблицы), таблицы теплофизики продуктов и гликолей, нормативы РМРС (ч. XII), верифицированные EN 378 LFL/ATEL и веса EN 14825/AHRI 550/590 (для интеграционных и Golden-тестов; сама чистота алгоритмов `M11`–`M15` проектируется так, чтобы работать с любой проверенной записью из `EquipmentDatabase` без захардкоженных чисел).
2. **Порядок разработки (после `03-storage-reports-and-catalog-spec.md` §9 и аудита):**
   * Добавить новые типы в `CoreUnits` (`Angle`, `KinematicViscosity`, `PowerFactor`, `ElectricalResistivity`, `ThermalDiffusivity`) + тесты границ, а также синхронно расширить `ReportValue` в `ReportEngine` ([03-storage-reports-and-catalog-spec.md](03-storage-reports-and-catalog-spec.md) §4.2).
   * Реализовать поочерёдно `M11`, `M12`, `M13`, `M14`, `M15` в `CalculationCore`, расширить `ModuleID` (`m11`..`m15`) и `M10ProjectComposer` / `ModuleCodecRegistry` / `ReportEngine` адаптеры.
   * Для каждого модуля — обязательные Golden и Boundary тесты в Docker `swift:6.0` и независимый аудит.
