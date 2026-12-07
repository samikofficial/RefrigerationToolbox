# Checkpoint: CalculationCore Complete (M01–M10)

- **Date:** 2026-12-07
- **Branch:** `master`
- **Test Runner:** Docker `swift:6.0` (`swift test` on Linux x86_64)
- **Result:** `Executed 44 tests, with 0 failures (0 unexpected) in 0.054 seconds`

## Completed Modules (`CalculationCore`)

### Phase 1 (`M01`–`M03`, commit `1ef7e50`)
- `M01CycleCalculator.swift` — одноступенчатый цикл (Fast & Detailed, bubble/dew, механическая vs электрическая мощность).
- `M02ColdRoomLoadCalculator.swift` — теплопритоки камеры ($Q_1$–$Q_5$, зимнее граничное условие, golden cases).
- `M03CompressorSelector.swift` — подбор компрессоров по полиномам EN 12900 / AHRI 540 и строгая проверка рабочих конвертов.

### Phase 2 (`M04`–`M07`, commit `1ef7e50`)
- `M04HeatExchangerCalculator.swift` — подбор/проверка конденсаторов и испарителей (энтальпийный баланс, загрязнение, temperature cross).
- `M05PipingAndValveCalculator.swift` — гидравлика трубопроводов (Darcy-Weisbach), скорость возврата масла, $K_v$/$C_v$ клапанов, проверка совместимости R717 с медью.
- `M06VesselsCalculator.swift` — ресиверы, отделители жидкости/масла, оценка по ТР ТС 032/2013 (`PS`, `V`, группа среды).
- `M07TwoStageBoosterCalculator.swift` — двухступенчатый цикл с промежуточным давлением, экономайзер, бустерные схемы.

### Phase 3 (`M08`–`M10`, current commit)
- `M08ChargeAndRetrofitCalculator.swift` — расчёт заправки хладагента, проверка безопасности по EN 378-1 (явная площадь пола `roomFloorArea` и `releaseHeight` для `A2L`/`A3`, блокировка `B2L`/`R717` при превышении ATEL в обитаемых помещениях), анализ ретрофита.
- `M09EnergyAndCostCalculator.swift` — годовое энергопотребление, сезонная эффективность, стоимость электроэнергии (каталожные полиномы и параметрические конверты, проверка `condenserApproachDT > 0` и минимальной температуры конденсации).
- `M10ProjectComposer.swift` — композиция сквозного проекта установки, проверка согласованности хладагентов и устаревших стадий (`isStale`), теплового баланса конденсатора (`ThermalPower`), формирование спецификации (BOM).

## Verification & Audit
- **Independent Audit (`@auditor` on `gemini-4-neon-high`):** Static audit `PASS (0 CRITICAL, 0 MAJOR remaining)` after fixing EN 378-1 `roomFloorArea`, `B2L` occupied-space limit, `M09` approach/head-pressure guards, `M10` `ThermalPower` typing, parallel unit BOM count, `M05` refrigerant consistency, and adding corresponding boundary tests (`#114`–`#119`).
- **Automated Test Breakdown (`44/44` passed):**
  - `CoreUnitsTests`: 8/8
  - `ThermoEngineTests`: 5/5
  - `EquipmentDatabaseTests`: 9/9
  - `CalculationCoreTests` (Phase 1): 8/8
  - `CalculationCorePhase2Tests` (Phase 2): 8/8
  - `CalculationCorePhase3Tests` (Phase 3): 6/6

## Next Planned Stage
- `ProjectStore` & `ReportEngine` (сохранение проектов, экспорт инженерных отчётов с формулами и источниками) или наполнение SQLite-каталога оборудования (`GRDB.swift` / `data/verified/`) + официальные Golden-эталоны производителей (`BITZER`, `Dorin`, `Copeland`, `Frascold`).
