# Архитектура системы Refrigeration Toolbox (`00-system-architecture.md`)

**Версия документа:** 1.0  
**Статус:** `DRAFT_FOR_AUDIT` (до реализации Swift-кода; подлежит независимому аудиту согласно `AGENTS.md` §2.9 и `.agents/skills/cross-review/SKILL.md`)  
**Целевая платформа:** iOS 17.0+ (iPhone, Swift 6 / SwiftUI), полностью автономное расчётное ядро с поддержкой версионированных офлайн-пакетов каталогов.  
**Нормативный профиль:** Российская Федерация (ГОСТ, СП, ТР ТС) + международные стандарты рейтинга оборудования (`EN 12900`, `AHRI 540`, `EN 378`).

---

## 1. Архитектурные принципы и привязка к `AGENTS.md`

Все проектные решения ниже жёстко подчиняются 9 инженерным инвариантам из [AGENTS.md](../AGENTS.md):

1. **Единое независимое расчётное ядро:** *Быстрый* и *Подробный* режимы в SwiftUI используют одни и те же расчётные модули `CalculationCore`; UI никогда не содержит расчётной логики.
2. **Нулевая терпимость к «голым» `Double` на границах модулей:** все физические величины между SPM-модулями передаются только через строгие value-типы модуля `CoreUnits`.
3. **Абсолютное и манометрическое давление разделены на уровне типов:** `bar(a)` и `bar(g)` несовместимы без явного `AtmosphericReference`.
4. **Температура состояния и разность температур разделены на уровне типов:** `Temperature` (`°C`, `K`) и `TemperatureDelta` (`ΔK`, `Δ°C`) — разные типы; `bubblePoint` (`Q=0`), `dewPoint` (`Q=1`) и `glide` моделируются явно.
5. **Запрет на экстраполяцию и подстановку:** полиномы `EN 12900` / `AHRI 540` не вычисляются за пределами полигона `operating_envelopes`; хладагенты не подменяются автоматически.
6. **Полная трассировка и происхождение данных:** каждый результат расчёта возвращается в обёртке `CalculationResult<Output>` с `CalculationTrace`, а каждая строка каталога в SQLite связана внешним ключом `source_id` с таблицей `data_sources` (SHA-256, версия, источник).

---

## 2. Модульная структура Swift Package Manager (SPM)

Проект организован в виде локального Swift Package (`Packages/RefrigerationCore`) с жёстко ациклическим графом зависимостей (DAG) и изолированным тонким слоем приложения `AppUI`.

```
                    ┌────────────────────────────┐
                    │           AppUI            │
                    │  (SwiftUI, ViewModels,     │
                    │   Charts, Fast/Detailed)   │
                    └───────┬──────┬──────┬──────┘
                            │      │      │
              ┌─────────────┘      │      └─────────────┐
              ▼                    ▼                    ▼
     ┌─────────────────┐  ┌────────────────┐  ┌──────────────────┐
     │  ReportEngine   │  │  ProjectStore  │  │ CalculationCore  │
     │ (PDF/JSON/CSV)  │  │ (User Projects)│  │  (M01 .. M10)    │
     └────────┬────────┘  └───────┬────────┘  └───┬──────────┬───┘
              │                   │               │          │
              │                   ▼               ▼          ▼
              │          ┌─────────────────────────────────────┐
              │          │          EquipmentDatabase          │
              │          │  (GRDB.swift, Read-Only Catalog DB) │
              │          └──────────────────┬──────────────────┘
              │                             │
              │                             │    ┌──────────────────────┐
              │                             │    │     ThermoEngine     │
              │                             │    │ (CoolPropXCFramework │
              │                             │    │  + Plan B Tables)    │
              │                             │    └──────────┬───────────┘
              ▼                             ▼               ▼
     ┌───────────────────────────────────────────────────────────────────┐
     │                             CoreUnits                             │
     │  (Strict Typed Quantities, Sendable, Zero External Dependencies)  │
     └───────────────────────────────────────────────────────────────────┘
```

### 2.1. Ответственность SPM-модулей

| Модуль | Разрешённые зависимости | Ответственность и запреты |
| :--- | :--- | :--- |
| **`CoreUnits`** | Только Swift Stdlib / Foundation | Типы физических величин, размерная арифметика, `Pressure` (`bar(a)`/`bar(g)`), `Temperature`/`TemperatureDelta`, `CalculationTrace`, `EngineeringDiagnostic`, `SourceCitation`. **Запрещено:** импорт UIKit/SwiftUI, БД, CoolProp. |
| **`ThermoEngine`** | `CoreUnits`, `CoolPropBridge` (`CoolProp.xcframework` через C/ObjC++ обёртку) | Закрытый `enum Refrigerant` (9 хладагентов), расчёт точек насыщения (`bubblePoint`, `dewPoint`, `glide`), свойств состояния `(P, T, h, s, rho, Q, cp, mu, k)`, изэнтропическое сжатие, проверка границ EOS, перехват C++-исключений, резервный провайдер таблиц/сплайнов (Plan B). |
| **`EquipmentDatabase`** | `CoreUnits`, `GRDB` (`GRDB.swift`) | Доступ **только на чтение** к версионированной и подписанной (SHA-256) каталожной БД SQLite (`equipment_catalog.sqlite`). Поиск компрессоров, выдача 10-коэффициентных полиномов `EN 12900` / `AHRI 540`, полигонов `operating_envelopes`, теплообменников, клапанов, климатологии РФ и метаданных `data_sources`. |
| **`CalculationCore`** | `CoreUnits`, `ThermoEngine`, `EquipmentDatabase` | Чистые (`Sendable`, детерминированные, без UI и сети) инженерные решатели модулей `M01`–`M10`, поддержка режимов `fast` и `detailed`, строгая проверка рабочих конвертов без экстраполяции, генерация `CalculationTrace`. |
| **`ProjectStore`** | `CoreUnits`, `CalculationCore`, `EquipmentDatabase`, `GRDB` | Пользовательская БД проектов (`projects.sqlite` в Application Support): сохранение независимых расчётов модулей, компоновка единого проекта холодильной установки, версионирование, фиксация снимка `catalogSHA256` на момент расчёта. |
| **`ReportEngine`** | `CoreUnits`, `CalculationCore`, `ProjectStore` | Генерация воспроизводимых инженерных отчётов (PDF via `PDFKit` / CoreGraphics, JSON, CSV BOM) с обязательным включением исходных данных, допущений Быстрого режима, формул, промежуточных состояний, предупреждений и ссылок `data_sources`. |
| **`AppUI`** | Все публичные фасады модулей выше | Экраны SwiftUI, переключение *Быстрый / Подробный* режим, p-h диаграмма и график конверта (`Swift Charts`), локализованный ввод/вывод единиц (`bar(a)` vs `bar(g)` с явной подписью). **Запрещено:** прямой импорт `CoolPropBridge`, прямой SQL к `equipment_catalog.sqlite`, любая формула расчёта в View/ViewModel. |

### 2.2. Правила границ модулей и конкурентности (Swift 6)

* Все публичные структуры входных/выходных контрактов, `CalculationTrace` и перечисления реализуют `Sendable, Equatable, Codable`.
* В публичном API между модулями **запрещены** параметры и возвращаемые типы `Double`, `Float`, `Int` для любых физических или экономических величин (допустимы только для дискретных счётчиков, например `cylinderCount: Int`, индексов и строковых идентификаторов).
* Все вычисления `CalculationCore` и `ThermoEngine` выполняются синхронно или в `actor`/`async` на фоновых исполнителях без обращения к главному потоку (`@MainActor` остаётся только в `AppUI`).

---

## 3. Строгая система физических величин (`CoreUnits`)

### 3.1. Защита от «голых» `Double`

Каждая физическая величина — неизменяемая структура (`struct`), хранящая каноническое значение в СИ внутри модуля `CoreUnits` (`internal let siValue: Double`). Внешние модули могут конструировать величину **только** с указанием единицы измерения и извлекать число **только** с явным указанием целевой единицы (для UI, сериализации или передачи в низкоуровневый C-мост внутри `ThermoEngine`).

```swift
// Концептуальный контракт CoreUnits (без реализации до утверждения архитектуры)
public protocol PhysicalQuantity: Sendable, Hashable, Codable, Comparable {
    associatedtype Unit: QuantityUnit
    init(value: Double, unit: Unit) throws // валидация finite, доменные границы (напр. T > 0 K)
    func value(in unit: Unit) -> Double
}
```

### 3.2. Реестр обязательных типов величин

| Тип в `CoreUnits` | Каноническая единица (СИ) | Поддерживаемые единицы и доменные инварианты |
| :--- | :--- | :--- |
| **`Pressure`** | `Pa` (абсолютное внутри) | **Явный режим шкалы `PressureScale`:** `.absolute` (`Pa(a)`, `kPa(a)`, `MPa(a)`, `bar(a)`, `psi(a)`) и `.gauge(reference: AtmosphericReference)` (`bar(g)`, `kPa(g)`, `psi(g)`). Валидация: абсолютное давление `> 0 Pa(a)`. |
| **`PressureDelta`** | `Pa` (`ΔPa`) | `.pascalDelta` (`Pa`), `.kilopascalDelta` (`kPa`), `.barDelta` (`bar`), `.psiDelta` (`psi`). Представляет разность давлений и потери $\Delta P$ (допускает `0` при отсутствии потерь). |
| **`Temperature`** | `K` (абсолютная) | `.celsius` (`°C`), `.kelvin` (`K`), `.fahrenheit` (`°F`). Валидация: `> 0 K` (`> -273.15 °C`). Описывает **точку состояния**, а не разность. |
| **`TemperatureDelta`** | `ΔK` | `.kelvinDelta` (`ΔK`), `.celsiusDelta` (`Δ°C`), `.fahrenheitDelta` (`Δ°F`). Допускает `0` и отрицательные значения (если физически осмысленно в контексте), но перегрев/переохлаждение/глайд дополнительно валидируются на `>= 0 ΔK`. |
| **`Enthalpy`** | `J/kg` (удельная энтальпия) | `.joulePerKg` (`J/kg`), `.kilojoulePerKg` (`kJ/kg`), `.btuPerLb` (`BTU/lb`). |
| **`Entropy`** | `J/(kg·K)` (удельная энтропия) | `.joulePerKgK` (`J/(kg·K)`), `.kilojoulePerKgK` (`kJ/(kg·K)`). |
| **`MassFlow`** | `kg/s` | `.kgPerSecond` (`kg/s`), `.kgPerHour` (`kg/h`), `.lbPerHour` (`lb/h`). Проверка `>= 0`. |
| **`VolumeFlow`** | `m³/s` | `.cubicMetersPerSecond` (`m³/s`), `.cubicMetersPerHour` (`m³/h`), `.litersPerMinute` (`l/min`), `.cfm` (`ft³/min`). Проверка `>= 0`. |
| **`ThermalPower`** | `W` | `.watt` (`W`), `.kilowatt` (`kW`), `.megawatt` (`MW`), `.kcalPerHour` (`kcal/h`), `.tonOfRefrigeration` (`TR`). Несовместима с `ElectricalPower` и `MechanicalPower`. |
| **`MechanicalPower`** | `W` | `.watt` (`W`), `.kilowatt` (`kW`). Изоэнтропийная / индикаторная / эффективная мощность на валу компрессора; не смешивается с `ElectricalPower` без явного $\eta_{\text{эл}}$ и с `ThermalPower`. |
| **`ElectricalPower`** | `W` | `.watt` (`W`), `.kilowatt` (`kW`). Отдельный тип от `ThermalPower` и `MechanicalPower` (исключает случайное сложение $Q_0 + P_{\text{эл}}$ без явного энергетического баланса). |
| **`HeatTransferCoeff`** | `W/(m²·K)` | `.wPerM2K` (`W/(m²·K)`), `.kcalPerM2hK`. Проверка `>= 0`. |
| **`Length`** | `m` | `.millimeter` (`mm`), `.centimeter` (`cm`), `.meter` (`m`), `.inch` (`in`). Проверка `>= 0`. |
| **`Area`** | `m²` | `.squareMillimeter` (`mm²`), `.squareMeter` (`m²`). Проверка `>= 0`. |
| **`Velocity`** | `m/s` | `.metersPerSecond` (`m/s`), `.metersPerMinute` (`m/min`), `.feetPerSecond` (`ft/s`). |

Дополнительные вспомогательные типы в `CoreUnits` (для исключения «голых» `Double` в модулях `M01`–`M10`):
* Теплофизические и геометрические: `Density` (`kg/m³`), `DynamicViscosity` (`Pa·s`), `ThermalConductivity` (`W/(m·K)`), `SpecificHeatCapacity` (`J/(kg·K)`), `Mass` (`kg`), `Volume` (`m³`, `dm³`/`L`), `TimeDuration` (`s`, `h`, `year`).
* Энергетические и гидравлические: `ThermalEnergy` (`J`, `kJ`, `kWh_th`, `MWh_th`), `ElectricalEnergy` (`J`, `kJ`, `kWh`, `MWh`), `FlowCoefficient` (`Kv` в `м³/ч` при $\Delta P = 1\,\text{bar}$, `Cv`), `PressureVolumeProduct` (`Pa·m³`, `MPa·m³`, `bar(g)·L` для ТР ТС 032/2013), `AirChangeRate` (`1/h`, `1/day` для кратности воздухообмена $Q_3$).
* Электротехнические и акустические: `Frequency` (`Hz`), `Voltage` (`V`), `ElectricCurrent` (`A`), `SoundPressureLevel` (`dB(A)` — логарифмическая шкала, без линейного суммирования).
* Безразмерные и экономические: `VaporQuality` (строго `[0.0 ... 1.0]` для двухфазной области или явное состояние `PhaseRegime`: `.subcooledLiquid`, `.twoPhase(VaporQuality)`, `.saturatedLiquid`, `.saturatedVapor`, `.superheatedVapor`, `.supercritical`), `DimensionlessRatio` / `COP` (`ThermalPower / ElectricalPower -> COP_eff`, `ThermalPower / MechanicalPower -> COP_th`), `Percentage` (`0...100 %`), `CurrencyAmount` (`RUB` по умолчанию для профиля РФ, либо явная валюта `CurrencyCode`) и `EnergyCostRate` (`RUB/(kW·h)`).

### 3.3. Разделение `bar(a)` vs `bar(g)` и `°C` vs `K` vs `ΔK`

1. **`Pressure` (`bar(a)` vs `bar(g)`) и `PressureDelta`:**
   * `AtmosphericReference` моделируется явно: `.standardSeaLevel` (`101_325 Pa(a)` = `1.01325 bar(a)`), либо `.custom(AbsolutePressure)` (например, по барометрическому давлению площадки строительства из СП 131.13330).
   * Тип `AbsolutePressure` (или `Pressure` с обязательным методом `.asAbsolute(using: AtmosphericReference)`) — **единственный** тип давления, который принимает `ThermoEngine`.
   * Манометрическое давление создаётся и отображается исключительно через `Pressure.gauge(bar: ..., reference: ...)` и никогда не передаётся в `CoolProp` напрямую без явной конвертации $P_{\text{abs}} = P_{\text{gauge}} + P_{\text{atm}}$ (с проверкой $P_{\text{abs}} > 0$).
   * Определена строго размерная арифметика для давлений:
     * `AbsolutePressure + PressureDelta -> AbsolutePressure`
     * `AbsolutePressure - PressureDelta -> AbsolutePressure` (выбрасывает ошибку при результате $\le 0\,\text{Pa(a)}$)
     * `AbsolutePressure - AbsolutePressure -> PressureDelta`
     * `GaugePressure - GaugePressure -> PressureDelta` (только при одинаковом `AtmosphericReference`)
     * `GaugePressure * Volume -> PressureVolumeProduct` (для расчёта $PS \cdot V$ по ТР ТС 032/2013)
     * Оператор `AbsolutePressure + AbsolutePressure` **не существует** (ошибка компиляции).
2. **`Temperature` vs `TemperatureDelta` (`°C` vs `K` vs `ΔK`):**
   * `Temperature.celsius(-10)` и `Temperature.kelvin(263.15)` представляют одну и ту же точку состояния.
   * Определена строго размерная арифметика:
     * `Temperature + TemperatureDelta -> Temperature`
     * `Temperature - TemperatureDelta -> Temperature`
     * `Temperature - Temperature -> TemperatureDelta`
     * `TemperatureDelta ± TemperatureDelta -> TemperatureDelta`
     * Оператор `Temperature + Temperature` **не существует** (ошибка компиляции).

---

## 4. Контракт `ThermoEngine` (обёртка над `CoolProp` и Plan B)

### 4.1. Поддерживаемые хладагенты (закрытый список из 9 хладагентов)

В соответствии с `AGENTS.md` §2.4 поддерживается закрытый `enum Refrigerant`:

| Код в системе | Идентификатор CoolProp | Тип по глайду | Класс безопасности (ISO 817 / ГОСТ) | Особенности расчёта |
| :--- | :--- | :--- | :--- | :--- |
| `R404A` | `R404A` | Зеотропная смесь (малый глайд ~0.5–0.8 K) | `A1` | Pseudo-pure в CoolProp HEOS (проверка двухфазной области по плану верификации) |
| `R134a` | `R134a` | Чистое вещество | `A1` | Эталонная HEOS EOS (`glide = 0 ΔK`) |
| `R507` | `R507A` | Азеотропная смесь | `A1` | Pseudo-pure в CoolProp; явный алиас `R507` ↔ `R507A`, **без подмены на R404A** |
| `R448A` | `R448A` (или `.mix` таблица компонентов) | Зеотропная смесь (существенный глайд ~4–6 K) | `A1` | Обязательно `bubble`/`dew` разделение; при проблемах `.mix` — Plan B |
| `R449A` | `R449A` (или `.mix` таблица компонентов) | Зеотропная смесь (существенный глайд ~4–6 K) | `A1` | Обязательно `bubble`/`dew` разделение; **запрещена подмена на R448A** |
| `R32` | `R32` | Чистое вещество | `A2L` | Учёт повышенной температуры нагнетания и лимитов заправки `A2L` |
| `R410A` | `R410A` | Квазиазеотропная смесь (малый глайд ~0.1 K) | `A1` | Pseudo-pure; `bubble`/`dew` всё равно вычисляются явно |
| `R290` | `R290` | Чистое вещество (пропан) | `A3` | Обязательный контроль лимитов взрывобезопасной заправки (`A3`) |
| `R717` | `R717` | Чистое вещество (аммиак) | `B2L` | Токсичность + слабая горючесть; несовместимость с медью (флаг для `M05`/`M06`) |

> **Запрет скрытой замены:** `Refrigerant` не имеет методов «ближайший аналог». Любое сравнение (например, в модуле ретрофита `M08`) запускает независимый расчёт для каждого явно выбранного пользователем хладагента.

### 4.2. Публичный протокол `ThermoProvider` и строгий учёт `bubble` / `dew` / `glide`

```swift
public enum TemperatureReference: String, Codable, Sendable {
    case dewPoint    // Q = 1 (насыщенный пар) — стандарт EN 12900 / BITZER для R448A/R449A/R404A
    case bubblePoint // Q = 0 (насыщенная жидкость)
    case midpoint    // 0.5 * (T_bubble + T_dew) — применяется только в явных теплообменных моделях
}

public protocol ThermoProvider: Sendable {
    func metadata(for refrigerant: Refrigerant) -> RefrigerantMetadata
    func saturationProperties(
        refrigerant: Refrigerant,
        at pressure: AbsolutePressure
    ) throws -> SaturationState // содержит bubblePoint (Q=0), dewPoint (Q=1), glide (T_dew - T_bubble)

    func saturationPressures(
        refrigerant: Refrigerant,
        at temperature: Temperature,
        reference: TemperatureReference
    ) throws -> SaturationPressurePair // возвращает P_sat и сопряжённые T_bubble, T_dew, glide
    // Примечание: для reference == .midpoint (у CoolProp нет прямой входной пары по T_mid)
    // решается ограниченным численным поиском корня (Brent / бисекция на [P_triple, P_crit))
    // уравнения 0.5 * (T_bubble(P) + T_dew(P)) = T_mid с фиксированным допуском 1e-6 K.

    func state(
        refrigerant: Refrigerant,
        input: ThermoInputPair
    ) throws -> ThermoState

    func isentropicCompression(
        refrigerant: Refrigerant,
        suctionState: ThermoState,
        dischargePressure: AbsolutePressure
    ) throws -> ThermoState // s_2s = s_1 при P_discharge
}
```

Правила привязки температурных параметров цикла к `bubblePoint` и `dewPoint` (согласно `research/rea/bitzer-hermann-notes.md` §1 и `AGENTS.md` §2.4):
* **Перегрев на всасывании ($\Delta T_{\text{sh}}$):** всегда считается относительно **температуры насыщенного пара (`dewPoint`, $Q=1$)** при давлении всасывания: $T_{\text{suction}} = T_{\text{dew}}(P_{\text{evap}}) + \Delta T_{\text{sh}}$.
* **Переохлаждение жидкости ($\Delta T_{\text{sc}}$):** всегда считается относительно **температуры насыщенной жидкости (`bubblePoint`, $Q=0$)** при давлении конденсации: $T_{\text{subcooled}} = T_{\text{bubble}}(P_{\text{cond}}) - \Delta T_{\text{sc}}$.
* **Привязка температур рейтинга компрессора (`EN 12900` / `AHRI 540`):** входные `SST` и `SDT` компрессора интерпретируются строго по значению поля `ref_temp_type` из таблицы `en12900_polynomials` (для BITZER / EN 12900 с зеотропами — `dewPoint`). Если расчёт цикла выполнен в `midpoint` или `bubblePoint`, `CalculationCore` обязан явно пересчитать давление насыщения и передать в полином компрессора именно приведённую температуру `ref_temp_type` модели.

### 4.3. Сборка `CoolProp.xcframework`, границы EOS и План Б

* **Нативная интеграция:** `CoolProp` компилируется в статический `CoolProp.xcframework` (`iphoneos arm64`, `iphonesimulator arm64/x86_64`) за C/ObjC++ обёрткой `CoolPropBridge` (`extern "C"`). Все C++-исключения (`CoolProp::CoolPropError`, `std::exception`) перехватываются внутри ObjC++/C++ слоя и преобразуются в структурированный код ошибки `ThermoError` (недопустимость `abort()`/`SIGABRT` в Swift).
* **Контроль области применимости EOS:** перед вызовом и после вызова `CoolProp` проверяются:
  * $T > T_{\text{triple}}$ и $P > P_{\text{triple}}$;
  * нахождение в допустимой зоне $T \le T_{\max}$, $P \le P_{\max}$ уравнения состояния;
  * для субкритических циклов — $P_{\text{cond}} < P_{\text{crit}}$ и $T_{\text{cond}} < T_{\text{crit}}$ (выход за критическую точку вызывает `.criticalPointExceeded`, блокирующий субкритический расчёт).
* **Статус верификации и План Б (`docs/coolprop-verification-plan.md`):** до прохождения всех тестов верификации на macOS/iOS модуль `ThermoEngine` помечается в отчётах флагом верификации провайдера. При выявлении ограничений в `pseudo-pure` (`R404A`, `R507A`, `R410A`) или `.mix` (`R448A`, `R449A`) `CompositeThermoProvider` прозрачно переключает проблемную область конкретного хладагента на верифицированный таблично-сплайновый бэкенд (NIST/REFPROP/данные производителя) с обязательной записью `source_id` в `CalculationTrace`.

---

## 5. Схема SQLite-базы оборудования (`EquipmentDatabase` + `GRDB.swift`)

Каталожная база (`equipment_catalog.sqlite`) поставляется как версионированный **read-only** SQLite-файл. При открытии через `GRDB.swift` (`Configuration.readonly = true`, `DatabasePool` или `DatabaseQueue`) проверяется контрольная сумма **SHA-256** всего файла и статус `data_sources`. Обновление каталога через интернет скачивает подписанный пакет во временный каталог, проверяет `SHA-256` и совместимость `schema_version`, и только затем атомарно подменяет активный каталог без затрагивания `ProjectStore` и офлайн-расчётов.

### 5.1. Ключевые таблицы (DDL)

```sql
PRAGMA foreign_keys = ON;

-- 1. Реестр источников данных (обязательный инвариант AGENTS.md §2.6)
CREATE TABLE data_sources (
    source_id           TEXT PRIMARY KEY NOT NULL, -- напр. 'bitzer_web_hhk_v7.2.1.4' или 'gost_sp131_2020'
    title               TEXT NOT NULL,
    publisher           TEXT NOT NULL,             -- BITZER, Dorin, Copeland, Frascold, Минстрой РФ, NIST
    document_code       TEXT NOT NULL,             -- ГОСТ / СП / каталог / программа
    version             TEXT NOT NULL,
    published_date      TEXT,                      -- ISO-8601 (YYYY-MM-DD)
    retrieved_date      TEXT NOT NULL,             -- ISO-8601
    sha256              TEXT NOT NULL CHECK (length(sha256) = 64),
    verification_status TEXT NOT NULL CHECK (verification_status IN ('verified', 'pending_verification', 'deprecated')),
    notes               TEXT
);

-- 2. Каталог компрессоров
CREATE TABLE compressors (
    compressor_id             TEXT PRIMARY KEY NOT NULL, -- стабильный UUID или нормализованный ключ производителя
    manufacturer              TEXT NOT NULL CHECK (manufacturer IN ('BITZER', 'Dorin', 'Copeland', 'Frascold')),
    series                    TEXT NOT NULL,             -- напр. ECOLINE, H, Stream, CX
    model                     TEXT NOT NULL,
    compressor_type           TEXT NOT NULL CHECK (compressor_type IN (
                                  'reciprocating_semihermetic', 'reciprocating_open',
                                  'two_stage_reciprocating', 'screw_semihermetic',
                                  'screw_open', 'scroll'
                              )),
    motor_version             TEXT NOT NULL CHECK (motor_version IN ('M1', 'M2', 'M3', 'standard')),
    displacement_m3_h_50hz    REAL CHECK (displacement_m3_h_50hz IS NULL OR displacement_m3_h_50hz > 0),
    displacement_m3_h_60hz    REAL CHECK (displacement_m3_h_60hz IS NULL OR displacement_m3_h_60hz > 0),
    cylinder_count            INTEGER,
    bore_mm                   REAL,
    stroke_mm                 REAL,
    max_lp_bar_g              REAL,                      -- манометрическое по паспорту, явно в _bar_g
    max_hp_bar_g              REAL,
    oil_type                  TEXT,
    oil_charge_dm3            REAL,
    weight_kg                 REAL,
    nominal_voltage_v         INTEGER,
    max_operating_current_a   REAL,
    suction_connection_mm     REAL,
    discharge_connection_mm   REAL,
    capacity_control_json     TEXT,                      -- допустимые ступени / ПЧ (FI min..max Hz, VARISTEP)
    source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
    UNIQUE (manufacturer, model, motor_version)
);

-- 3. 10-коэффициентные полиномы EN 12900 / AHRI 540
-- Y = c1 + c2*To + c3*Tc + c4*To^2 + c5*To*Tc + c6*Tc^2 + c7*To^3 + c8*To^2*Tc + c9*To*Tc^2 + c10*Tc^3
-- Входные (To, Tc) приводятся к poly_temp_unit ('C' для EN 12900, 'F' для AHRI 540),
-- результат Y оборачивается в CoreUnits строго по poly_output_unit (без потери точности оригинальных коэффициентов).
CREATE TABLE en12900_polynomials (
    polynomial_id             TEXT PRIMARY KEY NOT NULL,
    compressor_id             TEXT NOT NULL REFERENCES compressors(compressor_id) ON DELETE CASCADE,
    refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                  'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                              )),
    nominal_frequency_hz      INTEGER NOT NULL CHECK (nominal_frequency_hz > 0), -- 50, 60 или дискретная частота ПЧ
    operating_mode            TEXT NOT NULL DEFAULT 'standard' CHECK (operating_mode IN (
                                  'standard', 'economizer', 'subcooler', 'part_load', 'vfd_curve'
                              )),
    rating_standard           TEXT NOT NULL CHECK (rating_standard IN ('EN12900', 'AHRI540', 'Manufacturer')),
    rating_condition_code     TEXT NOT NULL,             -- напр. 'EN12900_TSG20C_SC0K', 'SH10K_SC0K', 'AHRI540_RGT18_3C'
    ref_temp_type             TEXT NOT NULL CHECK (ref_temp_type IN ('dew_point', 'bubble_point', 'midpoint')),
    poly_temp_unit            TEXT NOT NULL CHECK (poly_temp_unit IN ('C', 'F')),
    poly_output_unit          TEXT NOT NULL CHECK (poly_output_unit IN ('W', 'kW', 'BTU_h', 'A', 'kg_h', 'lb_h')),
    rating_suction_gas_temp_c REAL,                      -- задаётся ЛИБО T_вс (напр. 20.0), ЛИБО перегрев (взаимоисключающе)
    rating_superheat_k        REAL,
    rating_subcooling_k       REAL NOT NULL,             -- напр. 0.0 для EN12900
    metric_type               TEXT NOT NULL CHECK (metric_type IN (
                                  'cooling_capacity', 'power_input', 'current', 'mass_flow'
                              )),
    c1 REAL NOT NULL, c2 REAL NOT NULL, c3 REAL NOT NULL, c4 REAL NOT NULL, c5 REAL NOT NULL,
    c6 REAL NOT NULL, c7 REAL NOT NULL, c8 REAL NOT NULL, c9 REAL NOT NULL, c10 REAL NOT NULL,
    poly_t_evap_min_c         REAL NOT NULL,             -- строгие пределы валидности полинома в °C
    poly_t_evap_max_c         REAL NOT NULL,
    poly_t_cond_min_c         REAL NOT NULL,
    poly_t_cond_max_c         REAL NOT NULL,
    source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
    CHECK (
        (rating_suction_gas_temp_c IS NOT NULL AND rating_superheat_k IS NULL)
        OR (rating_suction_gas_temp_c IS NULL AND rating_superheat_k IS NOT NULL)
    ),
    CHECK (poly_t_evap_min_c < poly_t_evap_max_c AND poly_t_cond_min_c < poly_t_cond_max_c),
    UNIQUE (
        compressor_id, refrigerant_code, nominal_frequency_hz,
        operating_mode, rating_standard, rating_condition_code, metric_type
    )
);

-- 4. Рабочие конверты компрессоров (строго индивидуальны для модели + мотора из compressors + хладагента + частоты + режима)
CREATE TABLE operating_envelopes (
    envelope_id               TEXT PRIMARY KEY NOT NULL,
    compressor_id             TEXT NOT NULL REFERENCES compressors(compressor_id) ON DELETE CASCADE,
    refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                  'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                              )),
    nominal_frequency_hz      INTEGER NOT NULL CHECK (nominal_frequency_hz > 0),
    operating_mode            TEXT NOT NULL DEFAULT 'standard' CHECK (operating_mode IN (
                                  'standard', 'economizer', 'subcooler', 'part_load', 'vfd_curve'
                              )),
    ref_temp_type             TEXT NOT NULL CHECK (ref_temp_type IN ('dew_point', 'bubble_point', 'midpoint')),
    min_suction_superheat_k   REAL NOT NULL CHECK (min_suction_superheat_k >= 0), -- базовый минимальный перегрев
    max_suction_gas_temp_c    REAL,                      -- макс. температура всасываемого газа
    max_discharge_temp_c      REAL,                      -- макс. допустимая температура нагнетания
    min_pressure_diff_bar     REAL CHECK (min_pressure_diff_bar IS NULL OR min_pressure_diff_bar >= 0),
    max_pressure_diff_bar     REAL CHECK (max_pressure_diff_bar IS NULL OR max_pressure_diff_bar > 0),
    min_pressure_ratio        REAL CHECK (min_pressure_ratio IS NULL OR min_pressure_ratio >= 1.0),
    max_pressure_ratio        REAL CHECK (max_pressure_ratio IS NULL OR max_pressure_ratio > 1.0),
    source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
    UNIQUE (compressor_id, refrigerant_code, nominal_frequency_hz, operating_mode)
);

-- 5. Зоны внутри рабочего конверта (основной контур + подзоны ограничений)
CREATE TABLE envelope_zones (
    zone_id                   TEXT PRIMARY KEY NOT NULL,
    envelope_id               TEXT NOT NULL REFERENCES operating_envelopes(envelope_id) ON DELETE CASCADE,
    zone_kind                 TEXT NOT NULL CHECK (zone_kind IN (
                                  'unrestricted',
                                  'additional_cooling_required',
                                  'minimum_superheat_required',
                                  'additional_cooling_and_min_superheat',
                                  'discharge_temp_protection',
                                  'limited_capacity_control'
                              )),
    required_cooling_method   TEXT,                      -- напр. 'additional_fan', 'water_cooled_heads', 'liquid_injection'
    min_required_superheat_k  REAL CHECK (min_required_superheat_k IS NULL OR min_required_superheat_k >= 0), -- напр. 10.0 или 20.0 K
    min_superheat_strict_gt   INTEGER NOT NULL DEFAULT 0 CHECK (min_superheat_strict_gt IN (0, 1)), -- 1 для строгого '> min_required_superheat_k'
    note                      TEXT
);

-- 6. Вершины полигонов конверта в координатах (T_evap_C, T_cond_C) с явным порядком обхода
CREATE TABLE envelope_vertices (
    zone_id                   TEXT NOT NULL REFERENCES envelope_zones(zone_id) ON DELETE CASCADE,
    vertex_order              INTEGER NOT NULL,
    t_evap_c                  REAL NOT NULL,
    t_cond_c                  REAL NOT NULL,
    PRIMARY KEY (zone_id, vertex_order)
);
```

### 5.2. Дополнительные справочные таблицы каталога

В той же БД `equipment_catalog.sqlite` (с обязательным внешним ключом `source_id -> data_sources`) размещаются:
* `heat_exchangers`: серийные воздухоохладители и конденсаторы (геометрия, номинальная $Q_0$ при эталонной $\Delta T_1$ / `SC1`–`SC4`, шаг рёбер, расход воздуха, мощность вентиляторов, оттайка, внутренний объём).
* `valves_and_components`: ТРВ/ЭРВ, соленоидные и обратные клапаны, фильтры-осушители ($K_v$, диапазон MOP/давления, совместимые хладагенты).
* `pipe_catalog`: стандартизованные диаметры медных (EN 12735 / ASTM B280) и стальных бесшовных труб (ГОСТ 8732/8734 для $\text{NH}_3$).
* `thermal_insulation_materials` и `product_thermal_properties`: теплопроводность $\lambda$, энтальпия/теплоёмкость и температуры хранения продуктов (для `M02`).
* `rf_climate_stations`: расчётные летние/зимние температуры наружного воздуха и влажность по городам РФ (для `M02`, `M04`, `M09`, профиль СП 131.13330).

### 5.3. Строгий алгоритм проверки рабочего конверта (без экстраполяции)

1. **Правило разрешения версии мотора и режима:** каждая строка `compressors` задаёт конкретную версию мотора (`M1`, `M2`, `M3` или `standard`), а `operating_envelopes` привязана к конкретному `(compressor_id, refrigerant_code, nominal_frequency_hz, operating_mode)`. Границы одной версии мотора, хладагента, частоты или модели **никогда не переносятся** на другую. Для частотного регулирования (ПЧ) расчёт допустим только в границах `[fi_min_hz, fi_max_hz]` из `capacity_control_json`, при этом без верифицированных ПЧ-полиномов или подтверждённой производителем ПЧ-модели расчёт на промежуточной частоте блокируется (экстраполяция за пределы дискретных полиномов запрещена).
2. При подборе компрессора (`M03`) точка `(T_evap, T_cond)` сначала приводится к `envelope.ref_temp_type` (`dew_point`, `bubble_point` или `midpoint`).
3. Проверяются:
   * прямоугольные границы полинома `[poly_t_evap_min_c, poly_t_evap_max_c] × [poly_t_cond_min_c, poly_t_cond_max_c]`;
   * геометрическая принадлежность точки объединению допустимых полигонов `envelope_zones` (алгоритм Winding Number / Ray Casting с допуском границы $\varepsilon = 10^{-4}\,\text{K}$);
   * при наличии непустых ограничений в `operating_envelopes`: `min_pressure_diff_bar`, `max_pressure_diff_bar`, `min_pressure_ratio`, `max_pressure_ratio` (по абсолютным давлениям $P_c - P_0$ и $P_c / P_0$).
   Если точка **вне** хотя бы одного допустимого полигона, за пределами `poly_t_*` или нарушает пределы $\Delta P / \Pi$ — расчёт **не выполняется** (полином не вычисляется), возвращается статус `.outOfEnvelope` с точным указанием нарушенного предела.
4. Если точка попадает в зону с ограничениями (`additional_cooling_required`, `minimum_superheat_required`, `additional_cooling_and_min_superheat`, `discharge_temp_protection`, `limited_capacity_control`), проверяются реальные условия пользователя:
   * требуемый метод дополнительного охлаждения (`required_cooling_method`);
   * достаточность перегрева на всасывании относительно $\max(\text{envelope.min\_suction\_superheat\_k},\ \text{zone.min\_required\_superheat\_k})$ с учётом флага `min_superheat_strict_gt` (`>` при `1`, `>=` при `0`).
   При невыполнении условий выдаётся **blocker**, при выполнении — **warning** с фиксацией требований в `CalculationTrace`.
5. Также контролируются `max_lp_bar_g` / `max_hp_bar_g` (через `Pressure.asGauge`), `max_suction_gas_temp_c` и `max_discharge_temp_c` (сравнивая расчётную температуру нагнетания).

---

## 6. Контракт трассировки расчёта (`CalculationTrace`)

Каждый публичный метод `CalculationCore` возвращает обёртку `CalculationResult<Output: Sendable & Codable>`:

```swift
public struct CalculationResult<Output: Sendable & Codable>: Sendable, Codable {
    public let output: Output?          // nil, если сработал hard blocker
    public let isValid: Bool            // true только при отсутствии blockers
    public let trace: CalculationTrace
}

public struct CalculationTrace: Sendable, Codable {
    public let traceId: UUID
    public let moduleId: ModuleID               // .m01 .. .m10
    public let calculationMode: CalculationMode // .fast | .detailed
    public let timestamp: Date
    public let coreVersion: String
    public let thermoBackend: ThermoBackendInfo // CoolProp version + fluid backend / Plan B ID
    public let catalogVersion: String?
    public let catalogSHA256: String?

    public let inputs: [TracedParameter]               // имя, значение + единица измерения
    public let explicitAssumptions: [TracedAssumption] // все допущения Fast Mode с обоснованием
    public let formulas: [FormulaReference]            // ID формулы, математическая запись, источник
    public let intermediateStates: [TracedState]       // точки цикла 1, 2s, 2, 3, 4; Q1..Q5; dP участков
    public let diagnostics: [EngineeringDiagnostic]    // info / warning / blocker
    public let sources: [SourceCitation]               // source_id, документ, раздел/страница, SHA-256
}
```

### Политика обработки ошибок и неполных данных

* **Никаких молчаливых значений по умолчанию в Detailed Mode:** если пользователь не задал обязательный параметр в *Подробном режиме*, возвращается `output = nil`, `isValid = false` и `blocker` со списком недостающих параметров (`AGENTS.md` §2.1).
* **Прозрачность Fast Mode:** стандартные инженерные допущения *Быстрого режима* применяются **только** при явном выборе `.fast`, записываются в `explicitAssumptions` и отображаются на экране результата и в PDF-отчёте (`AGENTS.md` §2.2).
* **Статус источников:** если используется таблица с `verification_status != 'verified'`, система добавляет `warning` о том, что данные ожидают независимой верификации (а в релизной сборке App Store блокирует непроверенные каталожные позиции).

---

## 7. Сквозная компоновка проекта установки (`ProjectStore`)

Модули `M01`–`M10` могут работать:
1. **Изолированно** (быстрый инженерный калькулятор на объекте).
2. **В составе единого проекта (`RefrigerationProject`):** типизированные выходные порты одного модуля передаются на вход другого через `ProjectGraph` (например: `M02.requiredCoolingCapacity` → `M03.targetCapacity` и `M04.evaporatorDuty`; `M01.massFlow` + `M03.selectedCompressor` → `M05.designMassFlow` и `M06.systemVolume`). При изменении исходных параметров (например, хладагента или $T_0$) зависимые расчёты помечаются как `stale` и пересчитываются ядром с обновлением `CalculationTrace`.
