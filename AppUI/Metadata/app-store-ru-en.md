# App Store Connect Metadata — Refrigeration Toolbox (RU / EN)

Ready-to-paste metadata for iOS App Store submission (TestFlight & Production).

---

## Russian (ru-RU)

- **Title (≤30 chars):** `Refrigeration Toolbox`
- **Subtitle (≤30 chars):** `Холодильные расчёты офлайн`
- **Promotional Text (≤170 chars):**
  `Профессиональные инженерные расчёты холодильных циклов, камер, компрессоров и трубопроводов прямо на iPhone. Работает офлайн с полной трассировкой формул и источников.`
- **Keywords (≤100 chars):**
  `холодильник,хладагент,R404A,R448A,R290,BITZER,компрессор,COP,ph-диаграмма,ГОСТ,СП,HVAC`
- **What's New (1.0.0):**
  - Десять основных инженерных разделов (на базе расчётных модулей `M01`–`M15`) с режимами «Быстрый» и «Подробный».
  - Офлайн-расчёт циклов с явным разделением `bubble`/`dew`/`midpoint` и `бар(а)`/`бар(и)`.
  - Сравнение сценариев модернизации и хладагентов (`COP`, `ΔP_el`, экономия кВт·ч и простая окупаемость).
  - Интерактивные графики `lg p–h`, рабочих конвертов компрессоров и сезонного энергопотребления.
  - Экспорт отчётов (`PDF`, `HTML`, `CSV`, канонический `JSON`) и переносимых архивов проектов (`.rtproj`).
- **Description:**
  `Refrigeration Toolbox` — нативное iOS-приложение для холодильных инженеров, проектировщиков и сервисных специалистов.

  **Ключевые возможности:**
  • **9 поддерживаемых хладагентов:** R404A, R134a, R507, R448A, R449A, R32, R410A, R290, R717 с корректным учётом температурного глайда (`bubble point`, `dew point`, `midpoint`).
  • **Строгий контроль единиц измерения:** явное разделение абсолютного `бар(а)` и манометрического `бар(и)` давления с выбором опорного атмосферного давления, а также тепловой (`кВт тепл.`), валовой (`кВт вал`) и электрической (`кВт эл.`) мощности.
  • **Проверка рабочих диапазонов:** при выходе рабочей точки за допустимый рабочий конверт компрессора экстраполяция запрещена — приложение явно показывает блокирующие причины вместо приближённых цифр.
  • **Прозрачность расчётов:** каждый результат сопровождается трассировкой входных данных, допущений быстрого режима, формул, предупреждений и ссылок на источники (каталоги производителей, ГОСТ, СП, ПУЭ-7, РМРС).
  • **Сравнение сценариев:** оценка перехода с базового хладагента (например, R404A) на альтернативы (R448A, R290) по `COP`, электрической мощности, годовому энергопотреблению, экономии и сроку окупаемости.
  • **Полностью автономное расчётное ядро:** все основные расчёты выполняются локально на iPhone без зависимости от интернета.

---

## English (en-US)

- **Title (≤30 chars):** `Refrigeration Toolbox`
- **Subtitle (≤30 chars):** `Offline Refrigeration Calc`
- **Promotional Text (≤170 chars):**
  `Professional offline engineering calculations for refrigeration cycles, cold rooms, compressors, and piping on iPhone — with full formula and source traceability.`
- **Keywords (≤100 chars):**
  `refrigeration,HVAC,refrigerant,R404A,R448A,R290,BITZER,compressor,COP,ph-diagram,cold-room`
- **What's New (1.0.0):**
  - Ten core engineering workflows (powered by `M01`–`M15`) supporting both Fast and Detailed modes.
  - Offline cycle calculations with explicit `bubble`/`dew`/`midpoint` and `bar(a)`/`bar(g)` handling.
  - Plant scenario comparison (`COP`, `ΔP_el`, annual `kWh` & cost savings, simple payback duration).
  - Interactive `lg p–h` diagram, compressor operating envelope, and seasonal energy charts.
  - Exportable reports (`PDF`, `HTML`, `CSV`, canonical `JSON`) and portable project archives (`.rtproj`).
- **Description:**
  `Refrigeration Toolbox` is a native iOS application built for refrigeration engineers, system designers, and field specialists.

  **Key Capabilities:**
  • **9 Supported Refrigerants:** R404A, R134a, R507, R448A, R449A, R32, R410A, R290, and R717 with explicit glide handling (`bubble point`, `dew point`, `midpoint`).
  • **Strict Unit & Scale Discipline:** separates absolute `bar(a)` from gauge `bar(g)` relative to an explicit atmospheric reference, and distinguishes thermal (`kW th`), shaft (`kW mech`), and electrical (`kW el`) power.
  • **Operating Envelope Enforcement:** extrapolation outside verified compressor operating envelopes is prohibited. When inputs are out of range or incomplete, the app displays explicit blockers instead of estimated numbers.
  • **Full Calculation Traceability:** every run provides inputs, Fast-mode assumptions, equations, warnings, and source citations (manufacturer catalogs and normative references).
  • **Scenario Comparison:** compare a baseline refrigerant (e.g., R404A) against alternatives (R448A, R290) by `COP`, power delta, annual energy savings, cost savings, and simple payback.
  • **Offline-First Core:** all core thermodynamic and engineering calculations run locally on iPhone with no internet dependency.

---

## App Review Notes (For Apple Review Team)

1. **No Login Required / Offline Core:**
   All core engineering calculations (thermodynamic tables derived from CoolProp, verified BITZER compressor datasets, normative RF reference tables) are bundled locally inside the app and execute completely offline on-device. No account creation or network access is required to review core functionality.
2. **Engineering Transparency & Zero-Number Blockers:**
   By design, if a user enters out-of-envelope operating parameters or triggers an invalid configuration (e.g., currency mismatch in scenario comparison or missing required inputs), the app enters a `BLOCKED` state and intentionally suppresses numeric outputs and exports rather than fabricating approximations.
3. **StoreKit 2 Free vs. Pro Boundary:**
   The app uses StoreKit 2 (`Configuration/Products.storekit` included for sandbox testing) strictly for workflow/project limits and advanced export features. Subscription tier **never** alters thermodynamic solvers, compressor operating envelopes, safety blockers, warnings, Fast-mode assumptions, or source citations.
4. **How to Test Key Flows Quickly:**
   - **Modules tab:** open *Refrigeration Cycle (`M01`)*, keep defaults (`R448A`, `-10 °C` / `40 °C`), tap Calculate, view the `lg p–h` diagram and *Sources / Trace* sheet.
   - **Projects tab:** open *Scenario Comparison*, keep defaults (`R404A` vs `R448A` vs `R290`), tap *Compare Scenarios*, inspect ranked deltas and tap *Share Comparison (JSON)*.
   - **Settings tab:** toggle RU/EN language, `bar(a)` / `bar(g)` display scale, atmospheric reference, and inspect *Verification Status* and StoreKit Pro sheet.
