# Хранилище проектов, отчёты, каталог оборудования и коммерческая граница (`03-storage-reports-and-catalog-spec.md`)

**Версия документа:** 1.0
**Статус:** `DRAFT_FOR_AUDIT` — спецификация до написания кода. Код по этому документу не пишется до вердикта `@auditor` (`AGENTS.md` §4, §2.9).
**Базовые документы:** [AGENTS.md](../AGENTS.md), [00-system-architecture.md](00-system-architecture.md), [01-ten-modules-spec.md](01-ten-modules-spec.md).
**Состояние кода на момент написания:** `master` @ `261f9a2` — реализованы `CoreUnits`, `ThermoEngine`, `EquipmentDatabase` (модели, DDL-строка `EquipmentDatabaseSchema.ddl`, `schemaVersion = 1`, без GRDB), `CalculationCore` `M01`–`M10`. Таргетов `ProjectStore`, `ReportEngine`, GRDB-адаптеров, OTA и StoreKit **ещё нет**.

> [!IMPORTANT]
> Документ разделяет **решения** (обязательны после аудита), **проверки‑спайки** `V-xx` (факты о платформе, которые нужно подтвердить в Docker `swift:6.0` / на устройстве до опоры на них) и **открытые вопросы** `Q-xx` (требуют решения координатора/владельца). Ничто из помеченного `V-xx` не считается подтверждённым фактом.

---

## 0. Сводка решений и отклонения от `00-system-architecture.md`

| ID | Решение | Отклонение от 00 | Обоснование |
| :--- | :--- | :--- | :--- |
| `ADR-03-01` | Персистентность разделена на «чистый» таргет (модели, протоколы, SQL-миграции, движок устаревания) и GRDB-адаптер (`ProjectStore` + `ProjectStoreGRDB`, `EquipmentDatabase` + `EquipmentDatabaseGRDB`). | В 00 §2.1 GRDB — прямая зависимость `ProjectStore`/`EquipmentDatabase`. | Логика устаревания, миграции payload и валидация отчётов тестируются в Linux без GRDB; поддержка GRDB в Linux не подтверждена (`V-01`). |
| `ADR-03-02` | `ReportEngine` **не зависит** от `ProjectStore`; он принимает готовый `ReportSourceBundle`. | В 00 §2.1 `ReportEngine → ProjectStore`. | Отчёт — чистая функция данных; убирает цикл UI↔хранилище, упрощает Golden-тесты. |
| `ADR-03-03` | Происхождение расчёта (`coreVersion`, `appVersion`, `catalogSHA256`, `thermoBackend`) фиксируется в конверте `CalculationProvenance` на уровне `ProjectStore`, а не внутри `CalculationTrace`. | В 00 §6 эти поля описаны в `CalculationTrace`; в реализованном коде (`CalculationTrace.swift`) их нет. | `CalculationCore` остаётся чистым и не знает версий приложения/каталога; снимок версии фиксирует слой, который реально знает активный каталог. |
| `ADR-03-04` | Новый крошечный таргет `CanonicalCoding` (только Foundation): канонический JSON и SHA-256 дайджесты. | Нет в 00. | Нужна побайтовая детерминированность JSON на iOS и Linux (`V-03`); `JSONEncoder` разных реализаций Foundation не обязан форматировать `Double` одинаково. |
| `ADR-03-05` | Новые таргеты `CatalogUpdate` (OTA) и `Entitlements` (StoreKit 2, только Apple). | Нет в 00. | Изоляция сетевого кода и монетизации от расчётного ядра; запрет зависимости `CalculationCore → Entitlements` проверяется графом SPM и CI-линтом. |

---

## 1. Целевой граф SPM-таргетов

```mermaid
flowchart TD
    AppUI["AppUI (SwiftUI, @MainActor)"]
    Ent["Entitlements (StoreKit 2, Apple-only)"]
    RPDF["ReportEnginePDF (PDFKit/CoreGraphics, Apple-only)"]
    RE["ReportEngine (document, JSON, CSV, HTML, SVG, text)"]
    PSG["ProjectStoreGRDB (adapter)"]
    PS["ProjectStore (models, protocols, SQL migrations, staleness)"]
    CU["CatalogUpdate (manifest, signature, staging, atomic swap)"]
    EDG["EquipmentDatabaseGRDB (read-only adapter)"]
    CC["CalculationCore (M01..M10, later M11..M15)"]
    ED["EquipmentDatabase (records, DDL, CatalogReader protocol)"]
    TE["ThermoEngine"]
    CCod["CanonicalCoding (canonical JSON, SHA-256)"]
    Units["CoreUnits"]

    AppUI --> Ent
    AppUI --> RPDF
    AppUI --> PSG
    AppUI --> CU
    AppUI --> EDG
    RPDF --> RE
    RE --> CC
    RE --> CCod
    PSG --> PS
    PS --> CC
    PS --> CCod
    CU --> ED
    CU --> CCod
    EDG --> ED
    CC --> ED
    CC --> TE
    CC --> CCod
    ED --> Units
    TE --> Units
    CCod --> Units
```

| Таргет | Зависимости | Внешние пакеты | Платформы тестов |
| :--- | :--- | :--- | :--- |
| `CanonicalCoding` | `CoreUnits`, Foundation | `swift-crypto` (`Crypto`) на Linux / `CryptoKit` на Apple (`V-02`) | Linux + macOS |
| `ProjectStore` | `CoreUnits`, `CalculationCore`, `CanonicalCoding` | — | Linux + macOS |
| `ProjectStoreGRDB` | `ProjectStore` | `GRDB.swift` | macOS/iOS обязательно; Linux — по итогам `V-01` |
| `EquipmentDatabaseGRDB` | `EquipmentDatabase` | `GRDB.swift` | как выше |
| `ReportEngine` | `CoreUnits`, `CalculationCore`, `CanonicalCoding` | — | Linux + macOS |
| `ReportEnginePDF` | `ReportEngine` | `PDFKit`, `CoreText` (`#if canImport(PDFKit)`) | iOS Simulator |
| `CatalogUpdate` | `EquipmentDatabase`, `CanonicalCoding` | `Crypto`/`CryptoKit` | Linux + macOS (без сети: файловые фикстуры) |
| `Entitlements` | — (только StoreKit) | `StoreKit` | iOS Simulator + StoreKit Configuration file |

**Жёсткие правила графа (проверяются CI-скриптом `scripts/check_imports.py`, который предстоит написать):**
1. `CoreUnits`, `ThermoEngine`, `EquipmentDatabase`, `CalculationCore` не импортируют `GRDB`, `StoreKit`, `UIKit`, `SwiftUI`, `PDFKit`, `Entitlements`, `CatalogUpdate`, `ProjectStore*`, `ReportEngine*`.
2. `ReportEngine` не импортирует `ProjectStore*`, `Entitlements`.
3. Никакой таргет, кроме `AppUI`, не импортирует `Entitlements`.

---

## 2. `CanonicalCoding` — детерминированная сериализация

### 2.1. Требования
* Ключи объектов отсортированы по Unicode code points (UTF-8 байтам) на всех уровнях.
* Без пробелов (компактная форма для хешей); отдельный «pretty» режим — только для человека, **не** для хешей.
* `Double`: только конечные значения; вывод через `Double.description` стандартной библиотеки Swift (кратчайшее представление, обратимое при парсинге). `-0.0` нормализуется в `0.0`. `NaN`/`±inf` — ошибка `CanonicalEncodingError.nonFiniteNumber` (они и так запрещены `UnitValidation`).
* Строки: UTF-8, нормализация NFC, экранирование только обязательных символов JSON (`"`, `\`, U+0000–U+001F); `/` не экранируется.
* `Date` в канонический JSON **не попадает напрямую**: только строка ISO-8601 UTC с миллисекундами (`yyyy-MM-dd'T'HH:mm:ss.SSS'Z'`), формируемая явным форматтером с `Locale(identifier: "en_US_POSIX")`.

### 2.2. API (эскиз, не код к слиянию)
```swift
public enum CanonicalJSON {
    public static func encode<T: Encodable>(_ value: T) throws -> Data
    public static func sha256Hex(of data: Data) -> String          // 64 lowercase hex
    public static func digest<T: Encodable>(_ value: T, excludingPaths: Set<CanonicalPath>) throws -> String
}
public struct CanonicalPath: Hashable, Sendable { public let components: [String] }
```
Реализация: `Encodable` → промежуточное дерево `CanonicalValue` (собственный `Encoder`, а не `JSONEncoder`) → детерминированный writer.

### 2.3. Дайджест результата расчёта
`CalculationTrace` в текущем коде содержит `traceId: UUID` и `timestamp: Date`, генерируемые внутри ядра (`TraceBuilder.build`). Поэтому:
* `resultDigest = CanonicalJSON.digest(result, excludingPaths: [["trace","traceId"], ["trace","timestamp"]])`.
* Список исключаемых путей фиксирован константой `ResultDigestPolicy.v1` и сам входит в отчёт (прозрачность).
* Технический долг `TD-03-01`: в будущем внедрить в `CalculationCore` инъекцию `traceId`/часов, чтобы исключения стали не нужны.

### 2.4. Связь с `M10ProjectComposer`
`M10ProjectOutput.reportPayloadJSON` сейчас формируется `JSONEncoder` (`.prettyPrinted, .sortedKeys`). Это допустимо для текущих тестов, но **не** считается каноническим артефактом. `TD-03-02`: после появления `CanonicalCoding` перевести `M10` на `CanonicalJSON`, а Golden-сравнение отчётов выполнять только через `ReportEngine`.

---

## 3. `ProjectStore` — пользовательская БД проектов

### 3.1. Назначение и инварианты
1. Хранит **независимые** расчёты модулей (без проекта) и **проекты установки** (связанные расчёты).
2. Каждый сохранённый расчёт неизменяем (append-only). Пересчёт создаёт новую запись и переводит предыдущую в историю.
3. Для каждого расчёта фиксируются: канонический вход, канонический результат, их SHA-256, режим, версии ядра/приложения/термодинамического бэкенда, версия и SHA-256 активного каталога.
4. Устаревание (`stale`) — **вычисляемое** свойство на основе журнала происхождения (lineage), а не флаг, который можно забыть обновить.
5. Никаких молчаливых преобразований старых данных: если payload старой версии нельзя однозначно декодировать, расчёт показывается как «архивный, только чтение, требуется пересчёт».

### 3.2. Расположение и защита файла
* `Application Support/ProjectStore/projects.sqlite` (WAL), включён в резервную копию iCloud/iTunes (данные пользователя).
* Класс защиты файла: `FileProtectionType.completeUntilFirstUserAuthentication` (фоновые операции возможны после первой разблокировки).
* `PRAGMA foreign_keys = ON`, `PRAGMA application_id = 0x52545053` (ASCII `RTPS`), версия схемы — через `DatabaseMigrator` (таблица `grdb_migrations`) и дублирующий `PRAGMA user_version` для диагностики.

### 3.3. Схема (DDL, версия миграции `v1_initial`)

```sql
PRAGMA foreign_keys = ON;

-- 1. Проекты установки
CREATE TABLE projects (
    project_id          TEXT PRIMARY KEY NOT NULL,          -- UUID, lowercase
    name                TEXT NOT NULL CHECK (length(trim(name)) > 0),
    site_name           TEXT,
    customer_name       TEXT,
    notes               TEXT,
    normative_profile   TEXT NOT NULL DEFAULT 'RU' CHECK (normative_profile IN ('RU')),
    created_at          TEXT NOT NULL,                      -- ISO-8601 UTC
    updated_at          TEXT NOT NULL,
    is_archived         INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
    revision            INTEGER NOT NULL DEFAULT 1 CHECK (revision >= 1)  -- оптимистическая блокировка
);

-- 2. Слоты модулей в проекте (место модуля в графе; расчёты в слоте сменяют друг друга)
CREATE TABLE project_slots (
    slot_id             TEXT PRIMARY KEY NOT NULL,
    project_id          TEXT NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
    module_id           TEXT NOT NULL CHECK (module_id IN (
                            'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10',
                            'M11','M12','M13','M14','M15'
                        )),
    instance_label      TEXT NOT NULL DEFAULT 'default'
                        CHECK (length(trim(instance_label)) > 0),  -- напр. M04: 'evaporator' / 'condenser'
    created_at          TEXT NOT NULL,
    UNIQUE (project_id, module_id, instance_label),
    UNIQUE (project_id, slot_id)                            -- для составных FK в slot_links
);

-- 3. Неизменяемые записи расчётов (append-only)
CREATE TABLE calculation_runs (
    run_id                  TEXT PRIMARY KEY NOT NULL,
    slot_id                 TEXT REFERENCES project_slots(slot_id) ON DELETE CASCADE, -- NULL = независимый расчёт
    module_id               TEXT NOT NULL CHECK (module_id IN (
                                'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10',
                                'M11','M12','M13','M14','M15'
                            )),
    mode                    TEXT NOT NULL CHECK (mode IN ('fast', 'detailed')),
    status                  TEXT NOT NULL CHECK (status IN ('valid', 'warning', 'blocked')),
    input_payload_version   INTEGER NOT NULL CHECK (input_payload_version >= 1),
    output_payload_version  INTEGER NOT NULL CHECK (output_payload_version >= 1),
    input_json              BLOB NOT NULL,                  -- CanonicalJSON(ModuleInput)
    input_sha256            TEXT NOT NULL CHECK (length(input_sha256) = 64),
    result_json             BLOB NOT NULL,                  -- CanonicalJSON(CalculationResult<Output>)
    result_digest           TEXT NOT NULL CHECK (length(result_digest) = 64), -- ResultDigestPolicy.v1
    result_digest_policy    TEXT NOT NULL DEFAULT 'v1',
    core_version            TEXT NOT NULL,                  -- semver CalculationCore
    app_version             TEXT NOT NULL,                  -- CFBundleShortVersionString
    app_build               TEXT NOT NULL,                  -- CFBundleVersion
    thermo_backend          TEXT NOT NULL,                  -- ThermoProvider.backendIdentifier
    catalog_version         TEXT,                           -- NULL, если модуль не читал каталог
    catalog_sha256          TEXT CHECK (catalog_sha256 IS NULL OR length(catalog_sha256) = 64),
    computed_at             TEXT NOT NULL,
    superseded_by_run_id    TEXT REFERENCES calculation_runs(run_id) ON DELETE SET NULL,
    is_current              INTEGER NOT NULL DEFAULT 1 CHECK (is_current IN (0, 1)),
    CHECK ((catalog_version IS NULL) = (catalog_sha256 IS NULL))
);
CREATE UNIQUE INDEX ux_runs_one_current_per_slot
    ON calculation_runs(slot_id) WHERE is_current = 1 AND slot_id IS NOT NULL;
CREATE INDEX ix_runs_module ON calculation_runs(module_id, computed_at);

-- 4. Связи графа проекта (между слотами одного проекта, типизированные порты)
CREATE TABLE slot_links (
    project_id          TEXT NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
    upstream_slot_id    TEXT NOT NULL,
    upstream_port       TEXT NOT NULL,                      -- ProjectPort.rawValue
    downstream_slot_id  TEXT NOT NULL,
    downstream_port     TEXT NOT NULL,
    created_at          TEXT NOT NULL,
    PRIMARY KEY (downstream_slot_id, downstream_port),     -- у входного порта ровно один источник
    CHECK (upstream_slot_id <> downstream_slot_id),
    FOREIGN KEY (project_id, upstream_slot_id)
        REFERENCES project_slots(project_id, slot_id) ON DELETE CASCADE,
    FOREIGN KEY (project_id, downstream_slot_id)
        REFERENCES project_slots(project_id, slot_id) ON DELETE CASCADE
);

-- 5. Журнал происхождения: какие именно значения верхних расчётов потребил расчёт
CREATE TABLE run_lineage (
    run_id                  TEXT NOT NULL REFERENCES calculation_runs(run_id) ON DELETE CASCADE,
    downstream_port         TEXT NOT NULL,
    upstream_run_id         TEXT NOT NULL REFERENCES calculation_runs(run_id) ON DELETE CASCADE,
    upstream_port           TEXT NOT NULL,
    upstream_result_digest  TEXT NOT NULL CHECK (length(upstream_result_digest) = 64),
    port_value_json         BLOB NOT NULL,                  -- CanonicalJSON(типизированного значения CoreUnits)
    PRIMARY KEY (run_id, downstream_port)
);

-- 6. Снимки каталогов, которые когда-либо использовались в расчётах (для цитирования после замены каталога)
CREATE TABLE catalog_snapshots (
    catalog_sha256      TEXT PRIMARY KEY NOT NULL CHECK (length(catalog_sha256) = 64),
    catalog_version     TEXT NOT NULL,
    schema_version      INTEGER NOT NULL,
    channel             TEXT NOT NULL CHECK (channel IN ('bundled', 'release', 'beta', 'dev')),
    manifest_json       BLOB NOT NULL,                      -- подписанный манифест (см. §5.4) как есть
    first_used_at       TEXT NOT NULL
);

-- 7. Журнал экспортированных отчётов
CREATE TABLE report_exports (
    export_id           TEXT PRIMARY KEY NOT NULL,
    project_id          TEXT REFERENCES projects(project_id) ON DELETE SET NULL,
    report_kind         TEXT NOT NULL CHECK (report_kind IN ('draft', 'final')),
    format              TEXT NOT NULL CHECK (format IN ('json', 'csv', 'html', 'pdf', 'txt')),
    language            TEXT NOT NULL CHECK (language IN ('ru', 'en')),
    document_sha256     TEXT NOT NULL CHECK (length(document_sha256) = 64), -- канонический EngineeringReportDocument
    run_ids_json        BLOB NOT NULL,                      -- отсортированный массив run_id
    created_at          TEXT NOT NULL
);

-- 8. Пользовательские данные оборудования (вне read-only каталога), этап B
CREATE TABLE user_equipment_records (
    record_id           TEXT PRIMARY KEY NOT NULL,
    equipment_kind      TEXT NOT NULL CHECK (equipment_kind IN ('compressor_polynomial', 'heat_exchanger', 'valve')),
    payload_json        BLOB NOT NULL,
    user_source_note    TEXT NOT NULL CHECK (length(trim(user_source_note)) > 0), -- обязательная ссылка на источник
    created_at          TEXT NOT NULL
);
```

**Комментарии к схеме:**
* `module_id` допускает `M11`–`M15` заранее: схема не мешает будущему `02-extended-modules-spec.md`, но Swift-кодек (§3.5) примет эти значения только после добавления модулей в `ModuleID`. До этого такие строки читаются как `ModuleIdentifier.unknown(raw)` — показываются, не пересчитываются, не попадают в финальный отчёт.
* `M04` в одном проекте может встречаться дважды (`instance_label` = `evaporator` / `condenser`) — это соответствует `M10Input.m04Evaporator` / `m04Condenser`.
* Ацикличность `slot_links` проверяется в транзакции репозитория рекурсивным CTE до вставки (SQLite `CHECK` не может это выразить); при обнаружении цикла — ошибка `ProjectGraphError.cycleDetected(path:)`. Составные внешние ключи `(project_id, upstream_slot_id)` / `(project_id, downstream_slot_id)` гарантируют на уровне БД, что связи не пересекают границы проектов.
* Удаление проекта (`deleteProject(id:)`) выполняется в одной транзакции: при `ON DELETE SET NULL` на `calculation_runs.superseded_by_run_id` и `ON DELETE CASCADE` на `run_lineage.upstream_run_id` каскад не блокируется ограничениями `RESTRICT`; дополнительно перед удалением `projects` репозиторий в детерминированном порядке очищает `slot_links` → `run_lineage` → `calculation_runs` (сначала обнуляя `superseded_by_run_id`) → `project_slots` → `projects`.
* `user_equipment_records` — этап B: запись допустима только с непустой ссылкой пользователя на источник; в расчётах и отчётах такие данные помечаются `verification_status = user_supplied` и **предупреждением**. Они разрешены для предварительных оценок и черновых отчётов (`.draft`), но **не допускаются** в финальный подписанный отчёт (`.final`, см. §3.9 п. 4). Read-only каталог никогда не модифицируется.

### 3.4. Типизированные порты проекта (`ProjectPort`)

Порты — закрытый Swift-`enum`; значение порта — только тип `CoreUnits`/`ThermoEngine`/`CalculationCore`, никогда не голый `Double`.

| Порт (`rawValue`) | Источник | Тип значения | Потребители |
| :--- | :--- | :--- | :--- |
| `m02.requiredEquipmentCapacity` | `M02ColdRoomOutput.requiredEquipmentCapacity` | `ThermalPower` | `M01.targetCoolingCapacity`, `M03.requiredCapacity`, `M04` (duty) |
| `m01.refrigerant` | `M01CycleOutput.refrigerant` | `Refrigerant` | `M03`, `M04`, `M05`, `M06`, `M08` |
| `m01.evapSaturation` / `m01.condSaturation` | `M01CycleOutput` | `SaturationPair` | `M04`, `M05`, `M06` |
| `m01.massFlow` | `M01CycleOutput.massFlow` | `MassFlow` | `M05`, `M06` |
| `m01.statePoints` | состояния 1, 2s, 2, 3, 4 | `ThermodynamicState` (по ключу точки) | `M04`, `M05` |
| `m01.condenserHeatRejection` | `M01CycleOutput.condenserHeatRejection` | `ThermalPower` | `M04` (condenser) |
| `m03.selectedCandidate` | `M03AcceptedCandidate` (по индексу выбора) | `M03AcceptedCandidate` | `M09`, `M10` |
| `m04.requiredArea` | `M04HeatExchangerOutput.requiredArea` | `Area` | `M10` |
| `m05.lines` / `m05.valve` | `M05ExpansionAndPipingOutput` | `[M05LineResult]` / `M05ValveResult` | `M08`, `M10` |
| `m06.requiredReceiverVolume` | `M06VesselsOutput.requiredReceiverVolume` | `Volume` | `M08`, `M10` |
| `m08.totalCharge` | `M08ChargeOutput.totalCharge` | `Mass` | `M10` |
| `m09.annualElectricalEnergy` | `M09Output.annualElectricalEnergy` | `ElectricalEnergy` | `M10` |

Правила:
1. Порт связывается только с совместимым по типу входом; совместимость задаётся статической таблицей `ProjectPortCompatibility` (тестируется исчерпывающе).
2. Значение порта, переданное вниз, сохраняется в `run_lineage.port_value_json` — отчёт всегда показывает, **какое именно** значение было взято из верхнего модуля.
3. Ручное переопределение пользователем значения, пришедшего из порта, разрешено только как явное действие: связь удаляется (`slot_links`), и в `CalculationTrace` нижнего модуля это видно как обычный пользовательский ввод.

### 3.5. Кодеки payload и версионирование входов/выходов

```swift
public struct ModulePayloadCodec: Sendable {
    public let moduleId: ModuleID
    public let currentInputVersion: Int
    public let currentOutputVersion: Int
    // Декодирует сохранённый payload в текущий тип или возвращает .legacyReadOnly
    public let decodeInput: @Sendable (_ version: Int, _ data: Data) throws -> DecodedPayload
    public let decodeResult: @Sendable (_ version: Int, _ data: Data) throws -> DecodedPayload
}

public enum DecodedPayload: Sendable {
    case current(any Sendable)
    case legacyReadOnly(reason: String)   // показать, но не использовать в связях и финальном отчёте
}
```
* Реестр `ModuleCodecRegistry` содержит по одному кодеку на модуль `M01`–`M10`; версия payload увеличивается при **любом** изменении Codable-формы входа/выхода модуля.
* Миграция `vN → vN+1` допустима только если она однозначна и не подставляет значений (например, переименование поля). Если новая версия требует нового обязательного параметра, старый расчёт становится `legacyReadOnly` — никаких значений «по умолчанию» (`AGENTS.md` §2.1).
* Тесты: для каждой версии payload хранится фикстура `Tests/ProjectStoreTests/Fixtures/payloads/<module>/v<N>_input.json`, `..._result.json`.

### 3.6. Устаревание (`staleness`) — вычисляемое правило

Для текущего расчёта `R` в слоте `S` причины устаревания:

| Причина (`StalenessReason`) | Условие | `blocksDraft` | `blocksFinal` |
| :--- | :--- | :--- | :--- |
| `.upstreamChanged(port:, upstreamSlot:)` | для строки `run_lineage` текущий расчёт верхнего слота имеет `result_digest ≠ upstream_result_digest` | да | да |
| `.upstreamMissing(port:)` | связь в `slot_links` есть, но у верхнего слота нет текущего расчёта | да | да |
| `.linkNotConsumed(port:)` | связь в `slot_links` добавлена после расчёта `R` (нет строки `run_lineage`) | да | да |
| `.upstreamStale(slot:)` | верхний слот сам устарел (транзитивно, рекурсивный CTE) | да | да |
| `.catalogChanged(from:, to:)` | `R.catalog_sha256 ≠` SHA активного каталога | нет (предупреждение) | да |
| `.coreVersionChanged(from:, to:)` | major/minor `core_version` расчёта отличается от текущего ядра | да | да |
| `.legacyPayload` | кодек вернул `legacyReadOnly` | да | да |

* Результат — `SlotStatus { slotId, currentRunId?, reasons: [StalenessReason] }`:
  * `isStaleForDraft = reasons.contains(where: \.blocksDraft)` (не блокирует черновую композицию `M10` при `.catalogChanged`, добавляя предупреждение в `ReportEngine`);
  * `isStaleForFinal = reasons.contains(where: \.blocksFinal)` (`true` при любой причине, включая `.catalogChanged`).
* `M10StageEnvelope.isStale` при сборке проекта вычисляется только здесь: `(reportKind == .final) ? status.isStaleForFinal : status.isStaleForDraft` — так устраняется рассинхронизация флагов.
* Пересчёт никогда не запускается молча: UI показывает список устаревших слотов и предлагает «Пересчитать цепочку» (в топологическом порядке графа).

### 3.7. Протоколы репозиториев (`Sendable`, async)

```swift
public protocol ProjectRepository: Sendable {
    func createProject(_ draft: ProjectDraft) async throws -> ProjectRecord
    func project(id: ProjectID) async throws -> ProjectRecord?
    func listProjects(includeArchived: Bool) async throws -> [ProjectSummary]
    func updateMetadata(id: ProjectID, expectedRevision: Int, patch: ProjectMetadataPatch) async throws -> ProjectRecord
    func setArchived(id: ProjectID, archived: Bool) async throws
    func deleteProject(id: ProjectID) async throws
}

public protocol CalculationRunRepository: Sendable {
    func saveStandalone(_ run: NewCalculationRun) async throws -> CalculationRunRecord
    func saveInSlot(_ run: NewCalculationRun, slot: SlotID, lineage: [LineageEntry]) async throws -> CalculationRunRecord
    func currentRun(slot: SlotID) async throws -> CalculationRunRecord?
    func history(slot: SlotID) async throws -> [CalculationRunRecord]
    func standaloneRuns(module: ModuleID?, limit: Int) async throws -> [CalculationRunSummary]
}

public protocol ProjectGraphRepository: Sendable {
    func addSlot(project: ProjectID, module: ModuleID, instanceLabel: String) async throws -> SlotRecord
    func link(_ link: SlotLinkDraft) async throws          // проверка типов портов и ацикличности
    func unlink(downstream: SlotID, port: ProjectPort) async throws
    func slotStatuses(project: ProjectID, activeCatalogSHA256: String?, coreVersion: SemanticVersion) async throws -> [SlotStatus]
}

public protocol CatalogSnapshotRepository: Sendable {
    func recordSnapshotIfNeeded(_ manifest: SignedCatalogManifest) async throws
    func snapshot(sha256: String) async throws -> CatalogSnapshotRecord?
}

public protocol ReportExportRepository: Sendable {
    func recordExport(_ export: ReportExportDraft) async throws -> ReportExportRecord
    func exports(project: ProjectID) async throws -> [ReportExportRecord]
}
```
* `NewCalculationRun` несёт `moduleId`, `CalculationMode`, канонические `inputJSON`/`resultJSON` (кодируются вызывающим через `ModuleCodecRegistry`), `CalculationProvenance` и статус. Дайджесты вычисляет репозиторий сам — вызывающий не может передать несогласованный хеш.
* Время — через инъекцию `ProjectClock` (`Sendable` протокол), идентификаторы — через `IdentifierGenerator`; в тестах — детерминированные реализации.
* Реализация: `actor GRDBProjectStore` (таргет `ProjectStoreGRDB`) на `DatabasePool`; все записи — в одной транзакции (`saveInSlot` = снять `is_current` с предыдущего + вставить новый + lineage + `projects.updated_at/revision`).
* Для Linux-тестов логики без GRDB — `InMemoryProjectStore` (actor) в тестовом таргете, реализующий те же протоколы; обязательный общий набор контрактных тестов `ProjectRepositoryContractTests` запускается против обеих реализаций там, где GRDB доступен.

```swift
public struct CalculationProvenance: Sendable, Hashable, Codable {
    public let coreVersion: SemanticVersion
    public let appVersion: String
    public let appBuild: String
    public let thermoBackend: String
    public let catalog: CatalogIdentity?       // version + sha256; nil, если каталог не читался
}
```

### 3.8. Миграции схемы
* `DatabaseMigrator` с именованными миграциями `v1_initial`, `v2_…` — только добавление; опубликованные миграции не редактируются.
* `eraseDatabaseOnSchemaChange` разрешён только в `DEBUG`.
* БД новее, чем поддерживает приложение (неизвестные миграции в `grdb_migrations`) → открытие **только для чтения** + сообщение «обновите приложение»; запись запрещена.
* Перед применением миграций в релизе — копия файла `projects.sqlite.bak-<schema>` (через SQLite Online Backup API GRDB), удаляется после успешной проверки `PRAGMA integrity_check`.
* Тесты миграций: фикстуры БД каждой выпущенной версии схемы (`Fixtures/projects_v1.sqlite`, …) прогоняются до текущей версии с проверкой целостности и декодирования всех payload.

### 3.9. Финальный (подписываемый инженером) проект — условия
Сборка финального отчёта проекта разрешена только если одновременно:
1. Нет устаревших слотов (§3.6) и нет расчётов со статусом `blocked`.
2. Все расчёты проекта ссылаются на **один** `catalog_sha256` (или не используют каталог).
3. `M10ProjectComposer.compose` вернул `isValid == true` (в том числе проверки `M10_REFRIGERANT_MISMATCH`, `M10_STALE_MODULE_STAGE`, `M10_UPSTREAM_STAGE_BLOCKED`).
4. Все использованные данные оборудования имеют `verification_status = 'verified'` (для каналов `release`/`bundled` это гарантировано ETL, §5.2); строки `pending_verification` и пользовательские `user_equipment_records` (`user_supplied`) в `.final` отчёт не допускаются — такой проект может быть собран только как `.draft`.

---

## 4. `ReportEngine` — детерминированный инженерный отчёт

### 4.1. Поток данных
```mermaid
flowchart LR
    PS["ProjectStore: runs + lineage + catalog snapshot"] --> B["ReportSourceBundle"]
    M10["M10ProjectComposer output"] --> B
    B --> V["ReportValidator (completeness invariants)"]
    V --> D["EngineeringReportDocument (canonical)"]
    D --> J["Canonical JSON exporter"]
    D --> C["CSV BOM exporter"]
    D --> H["HTML + inline SVG exporter"]
    D --> T["Plain text exporter"]
    D --> P["PDF renderer (Apple-only)"]
```
`ReportSourceBundle` собирается в `AppUI`/фасаде из данных `ProjectStore` — сам `ReportEngine` о хранилище не знает (`ADR-03-02`).

### 4.2. Модель документа
```swift
public struct EngineeringReportDocument: Sendable, Hashable, Codable {
    public let documentFormatVersion: Int                 // 1
    public let reportKind: ReportKind                     // .draft | .final
    public let language: ReportLanguage                   // .ru | .en
    public let header: ReportHeader
    public let sections: [ReportSection]                  // фиксированный порядок: M02, M01, M03, M04, M05, M06, M07, M08, M09, M10
    public let assumptionsRegister: [ReportAssumptionEntry]
    public let diagnosticsRegister: [ReportDiagnosticEntry]
    public let sourcesRegister: [ReportSourceEntry]
    public let billOfMaterials: [M10BOMItem]
    public let integrity: ReportIntegrity
}

public struct ReportHeader: Sendable, Hashable, Codable {
    public let projectId: String?
    public let projectName: String
    public let generatedAt: ReportTimestamp               // передаётся вызывающим (инъекция часов), не Date() внутри
    public let appVersion: String
    public let coreVersion: String
    public let thermoBackends: [String]                   // уникальные, отсортированные
    public let catalog: ReportCatalogIdentity?            // version, sha256, channel, manifest key id
    public let calculationModes: [ModuleID: CalculationMode]
}

public struct ReportSection: Sendable, Hashable, Codable {
    public let sectionId: String                          // стабильный ключ, напр. "M01" или "M04.condenser"
    public let moduleId: ModuleID?
    public let runId: String?
    public let runResultDigest: String?
    public let titleKey: LocalizationKey
    public let blocks: [ReportBlock]
}

public enum ReportBlock: Sendable, Hashable, Codable {
    case inputs([ReportValueRow])                         // TracedInput + типизированные значения портов
    case assumptions([ReportAssumptionRef])               // ссылки в assumptionsRegister
    case formulaSteps([TraceStep])                        // formulaId, equation, result, sourceRef
    case statePoints([ReportStatePoint])                  // P (bar(a) И bar(g) с явной подписью), T, h, s, ρ, Q
    case results([ReportValueRow])
    case diagnostics([ReportDiagnosticRef])
    case lineage([ReportLineageRow])                      // какой порт, из какого run_id, какое значение
    case chart(ReportChart)                               // p-h, конверт компрессора, бины M09 — данные, не картинка
    case missingSection(moduleId: ModuleID, reason: MissingSectionReason)
}

public enum ReportValue: Sendable, Hashable, Codable {   // никаких голых Double; полный паритет с CoreUnits
    case pressure(Pressure)
    case pressureDelta(PressureDelta)
    case temperature(Temperature)
    case temperatureDelta(TemperatureDelta)
    case enthalpy(Enthalpy)
    case entropy(Entropy)
    case density(Density)
    case dynamicViscosity(DynamicViscosity)
    case thermalConductivity(ThermalConductivity)
    case specificHeatCapacity(SpecificHeatCapacity)
    case thermalResistance(ThermalResistance)
    case vaporQuality(VaporQuality)
    case massFlow(MassFlow)
    case volumeFlow(VolumeFlow)
    case thermalPower(ThermalPower)
    case mechanicalPower(MechanicalPower)
    case electricalPower(ElectricalPower)
    case thermalEnergy(ThermalEnergy)
    case electricalEnergy(ElectricalEnergy)
    case heatTransferCoeff(HeatTransferCoeff)
    case flowCoefficient(FlowCoefficient)
    case airChangeRate(AirChangeRate)
    case mass(Mass)
    case volume(Volume)
    case area(Area)
    case length(Length)
    case velocity(Velocity)
    case timeDuration(TimeDuration)
    case pressureVolumeProduct(PressureVolumeProduct)
    case soundPressureLevel(SoundPressureLevel)
    case frequency(Frequency)
    case voltage(Voltage)
    case electricCurrent(ElectricCurrent)
    case cop(COP)
    case ratio(DimensionlessRatio)
    case percentage(Percentage)
    case currency(CurrencyAmount)
    case energyCostRate(EnergyCostRate)
    case text(String)                                     // только для нечисловых значений (хладагент, модель)
}
```
* Источник «правды» для чисел — типы `CoreUnits`; перевод в отображаемые единицы выполняет только экспортёр по `DisplayUnitPolicy` (профиль РФ по умолчанию: `bar(a)` **и** `bar(g)` для давлений состояния, `°C` для температур, `K` для разностей, `кВт` для мощностей, `кг` для массы).
* `ReportStatePoint` всегда содержит оба давления (абсолютное и манометрическое) с явными подписями `бар(а)`/`бар(и)` (ru) и `bar(a)`/`bar(g)` (en), а также `AtmosphericReference`, использованный для пересчёта.
* Существующие строки `TracedInput.valueDisplay` / `TraceStep.resultDisplay` переносятся в отчёт **как есть** (они уже содержат единицы). Типизированные таблицы результатов формируются из `Output`-структур модулей через адаптеры `M0xReportAdapter` (по одному на модуль, Golden-тестируются).

### 4.3. Инварианты полноты (`ReportValidator`)
Генерация документа **отказывает** (`ReportValidationError`), если нарушено любое правило:

| ID | Правило |
| :--- | :--- |
| `RV-01` | Множество допущений (`CalculationAssumption`) всех включённых расчётов == множеству `assumptionsRegister` (с привязкой к модулю). Ни одно допущение Быстрого режима не может быть потеряно. |
| `RV-02` | Все `warnings` и `blockers` всех включённых расчётов присутствуют в `diagnosticsRegister`. |
| `RV-03` | Каждый `sourceId`/`sourceRef`, встречающийся в трассах и BOM, есть в `sourcesRegister`; для записей каталога — с `sha256`, `version`, `verification_status` из снимка каталога. |
| `RV-04` | Отсутствующий модуль отображается только блоком `.missingSection` — без вымышленных значений и позиций BOM. |
| `RV-05` | `reportKind == .final` допускается только при выполнении §3.9; иначе документ создаётся как `.draft` с водяным знаком «ЧЕРНОВИК — не для согласования». |
| `RV-06` | Каждая секция содержит `runId` и `runResultDigest`; `integrity.runResultDigests` совпадает с записями `ProjectStore`. |
| `RV-07` | Документ не зависит от уровня подписки: валидатор не принимает параметров `Entitlements` (см. §6). |

`ReportIntegrity { documentSHA256, runResultDigests: [String: String], resultDigestPolicy: "v1" }`, где `documentSHA256 = CanonicalJSON.sha256(document без поля integrity)`.

### 4.4. Экспортёры

| Экспортёр | Таргет | Детерминизм | Тестируется в Linux |
| :--- | :--- | :--- | :--- |
| `CanonicalJSONReportExporter` | `ReportEngine` | побайтовый (через `CanonicalCoding`) | да, Golden-файлы `Tests/ReportEngineTests/Golden/*.json` |
| `CSVBOMExporter` | `ReportEngine` | побайтовый; диалекты `.rfc4180` (`,`, точка, UTF-8) и `.excelRU` (`;`, десятичная запятая, UTF-8 с BOM) — диалект выбирается явно | да |
| `HTMLReportExporter` | `ReportEngine` | побайтовый; самодостаточный HTML, встроенный CSS, без JavaScript и внешних ресурсов; графики — встроенный SVG, генерируемый чистым Swift | да |
| `PlainTextReportExporter` | `ReportEngine` | побайтовый; для diff и ревью | да |
| `PDFReportRenderer` | `ReportEnginePDF` | **не** побайтовый (PDF содержит внутренние ID/потоки); метаданные `Title`, `Creator`, `CreationDate = header.generatedAt` фиксируются | нет; проверка на iOS Simulator извлечением текста через `PDFKit` и сравнением с `PlainTextReportExporter` |

* Числа в человекочитаемых форматах (HTML/PDF/TXT/CSV `.excelRU`) форматируются собственным `ReportNumberFormatter` с явной точностью по типу величины и явной локалью (`ru`: десятичная запятая); **не** через системную локаль устройства.
* HTML/SVG экранируются (`&`, `<`, `>`, `"`, `'`); весь пользовательский текст (названия проектов, заметки) проходит экранирование.
* Шрифт PDF — системный с кириллицей; на iOS гарантированно доступен, в HTML — стек `-apple-system, "Segoe UI", Roboto, Arial, sans-serif`.

### 4.5. Golden и Boundary тесты `ReportEngine`
* **Golden:** фиксированный `ReportSourceBundle` (сквозной проект `M02 → M01 → M04 → M05 → M06 → M08 → M09 → M10`, собранный на стабе термодинамики из существующих тестов) → побайтовое совпадение JSON/CSV/HTML/TXT в Docker `swift:6.0` и на macOS (`RE-T01`).
* **Boundary:** потеря одного допущения → `RV-01` (`RE-T02`); источник без записи в реестре → `RV-03`; попытка `.final` при устаревшем слоте → `.draft` (`RE-T03`); HTML-инъекция в имени проекта экранируется (`RE-T04`); отчёт без модулей → ошибка «нет данных», а не пустой «успешный» документ (`RE-T05`).

---

## 5. Каталог оборудования: ETL, подпись и OTA-обновление

### 5.1. Текущее состояние `data/verified/` (факты)
| Файл | Ключ версии | Ключ источника | Примечание |
| :--- | :--- | :--- | :--- |
| `bitzer_ecoline_tech_sample.json` | `schema_version: "1.0"` | `source` (объект, `source_id`) | содержит `absent_from_source` с явными `null` |
| `bitzer_screw_tech_sample.json` | `schema_version` | `sources` (словарь по `source_id`) | — |
| `bitzer_operating_rules.json` | `schemaVersion` | `sources` (массив, ключ `id`) | правила ПЧ, регулирования, масел, пределов |
| `bitzer_ecoline_full_catalog.json` | `schemaVersion` | построчно в `records[]` (`source_id`, `source_sha256`) | 256 записей ECOLINE/R717/R290/CO2 (флаг `v1_refrigerant_scope`), аудит #135 |
| `bitzer_screw_full_catalog.json` | `schemaVersion` | построчно в `records[]` (`source_id`, `source_sha256`) | 90 записей HS/CSH/CSW/CSVH/CSVW без дубликатов, аудит #135 |
| `bitzer_r410a_rating_grid.json` | `schemaVersion` | построчно в `points[]` (`source_id`, `source_sha256`) | 256 точек рейтинга R410A, аудит #135 |

Формат файлов неоднороден. **Решение:** перед ETL ввести единый конверт `verified-dataset v2` и привести все файлы `data/verified/` (включая `bitzer_ecoline_full_catalog.json`, `bitzer_screw_full_catalog.json`, `bitzer_r410a_rating_grid.json` и будущие таблицы CoolProp) к нему отдельной задачей с аудитом (файлы `data/verified/` не защищены хуком, но любые правки проходят `@auditor`; `data/golden/` не трогаем).

```json
{
  "envelope_version": 2,
  "dataset_id": "bitzer_ecoline_tech_sample",
  "dataset_kind": "compressor_technical_data",
  "verification": { "status": "verified", "audit_ref": "board #43", "verified_on": "YYYY-MM-DD" },
  "license": { "status": "pending", "note": "Требуется разрешение правообладателя на распространение в приложении" },
  "sources": [ { "source_id": "bitzer-kp-180", "sha256": "<64 hex из sources/manifest.json>", "pages": [36] } ],
  "records": [ ]
}
```
`dataset_kind` — закрытый список: `compressor_technical_data`, `compressor_polynomials`, `operating_envelopes`, `operating_rules`, `heat_exchangers`, `valves`, `pipes`, `climate_stations`, `climate_bins`, `product_thermal_properties`, `secondary_fluid_properties`, `electrical_conductor_tables`, `normative_limits`.

### 5.2. Конвейер ETL (офлайн, Python)

Расположение: `tools/catalog-etl/` (отдельное окружение `.venv-etl`, зависимости закреплены в `requirements.lock`; стандартные `sqlite3`/`hashlib` + `jsonschema`; подпись — отдельный офлайн-шаг).

```mermaid
flowchart LR
    A["collect data/verified/*.json"] --> B["validate: JSON Schema per dataset_kind + semantic checks"]
    B --> C["provenance: source sha256 == sources/manifest.json"]
    C --> D["channel filter: release = verified AND license permitted"]
    D --> E["build SQLite from canonical DDL"]
    E --> F["digest: file SHA-256 + content digest"]
    F --> G["verify: integrity_check, foreign_key_check, Swift smoke tests"]
    G --> H["sign manifest (offline Ed25519 key)"]
    H --> I["publish to HTTPS static hosting"]
```

| Шаг | Обязательные проверки (любая ошибка останавливает сборку) |
| :--- | :--- |
| `validate` | JSON Schema `tools/catalog-etl/schemas/<dataset_kind>.v2.schema.json`; хладагент ∈ 9 поддерживаемых; `motor_version` ∈ {`M1`,`M2`,`M3`,`standard`}; все 10 коэффициентов полинома присутствуют и конечны; `poly_t_*_min < poly_t_*_max`; полигон конверта ≥ 3 вершин, без самопересечений, с явным порядком обхода; положительные объёмы/массы/расходы; единицы указаны явно в имени поля или в атрибуте. **Отсутствующее значение = `null`, а не 0 и не оценка.** |
| `provenance` | каждый `source_id` есть в `sources/manifest.json` с совпадающим `sha256`; `scripts/verify_sources.ps1` проходит. |
| `channel filter` | `release`/`bundled`: только `verification.status == verified` **и** `license.status == permitted`; `beta` (только TestFlight): допускает `pending_verification` с обязательной пометкой строки; `dev`: всё, кроме `deprecated`. |
| `build` | DDL берётся из единственного канонического файла `schema/equipment_catalog/V001__init.sql`; Swift-константа `EquipmentDatabaseSchema.ddl` проверяется тестом на совпадение с этим файлом (`CAT-T07`, защита от расхождения). Вставка в порядке первичных ключей; `PRAGMA user_version = schema_version`; `PRAGMA application_id = 0x52544543` (ASCII `RTEC`); таблица `catalog_meta`; `journal_mode = DELETE`; финал — `VACUUM INTO`. |
| `digest` | `file_sha256` — SHA-256 файла; `content_digest` — SHA-256 канонического дампа (таблицы по алфавиту, строки по PK, каждая строка — `CanonicalJSON`). Байтовая идентичность файла между версиями SQLite не гарантируется, поэтому логическая проверка опирается на `content_digest`. |
| `verify` | повторное открытие read-only, `PRAGMA integrity_check`, `PRAGMA foreign_key_check`, сверка количества строк с ожидаемым; затем Swift-тест `EquipmentDatabaseTests` в Docker загружает собранный каталог и выполняет смоук-запросы. |

Таблица метаданных каталога:
```sql
CREATE TABLE catalog_meta (
    key   TEXT PRIMARY KEY NOT NULL CHECK (key IN (
              'catalog_version', 'schema_version', 'channel', 'content_digest',
              'built_from_git_commit', 'etl_tool_version', 'built_at'
          )),
    value TEXT NOT NULL
);
```

Расширение `data_sources` (миграция каталога `V002`):
```sql
ALTER TABLE data_sources ADD COLUMN license_status TEXT NOT NULL DEFAULT 'pending'
    CHECK (license_status IN ('permitted', 'pending', 'restricted'));
ALTER TABLE data_sources ADD COLUMN source_kind TEXT NOT NULL DEFAULT 'manufacturer_catalog'
    CHECK (source_kind IN ('manufacturer_catalog', 'manufacturer_software', 'normative_document',
                           'reference_handbook', 'scientific_database'));
```

### 5.3. Расширения схемы каталога (справочники РФ и производители)

Все таблицы ниже имеют `source_id TEXT NOT NULL REFERENCES data_sources(source_id)`, явные единицы в именах столбцов и строгие пределы применимости (интерполяция только внутри таблицы, **экстраполяция запрещена**). Числовые данные в схему **не** вносятся этим документом — только структура.

| Таблица | Назначение / модуль | Ключевые столбцы | Источник данных (требует загрузки в `sources/`) |
| :--- | :--- | :--- | :--- |
| `compressor_electrical` | `M03`, `M10` (`I_ном`) | `compressor_id`, `voltage_v`, `frequency_hz`, `start_type`, `max_operating_current_a`, `locked_rotor_current_a`, `motor_version` | каталоги BITZER/Dorin/Copeland/Frascold (для BITZER частично есть в `bitzer-kp-180`, `bitzer-sp-100`) |
| `compressor_capacity_control` | `M03`, `M09` | `compressor_id`, `control_kind` (`fi`, `stepped`, `stepless`), `fi_min_hz`, `fi_max_hz`, `step_percent` | каталоги производителей; правила в `bitzer_operating_rules.json` |
| `rf_climate_stations` | `M02`, `M04`, `M09` | `station_id`, `name_ru`, `region_ru`, `t_warm_design_c`, `t_cold_design_c`, `rh_warm_design_pct`, `parameter_set` (какая обеспеченность/параметр СП) | СП 131.13330 — редакция фиксируется в `data_sources.version` |
| `rf_climate_bins` | `M09` | `station_id`, `bin_lower_c`, `bin_upper_c`, `hours`, `CHECK (bin_lower_c < bin_upper_c)` | **источник не определён** (`Q-05`): СП 131.13330 содержит расчётные климатические параметры, а не часовые бины; нужен отдельный верифицированный источник |
| `insulation_norms` | `M02` | `chamber_temp_min_c`, `chamber_temp_max_c`, `max_u_w_m2k` или `min_r_m2k_w`, `construction_kind` | СП 109.13330 (если документ содержит нормируемые значения — проверить при загрузке) |
| `product_thermal_properties` | `M02` | `product_id`, `name_ru`, `cp_above_freezing_kj_kgk`, `cp_below_freezing_kj_kgk`, `latent_heat_kj_kg`, `t_freezing_c`, `respiration_*`, `storage_temp_*` | справочник теплофизики пищевых продуктов (конкретный выбирается при загрузке, `Q-06`) |
| `secondary_fluid_properties` | `M04`, будущие `M11`–`M15` | `fluid` (`ethylene_glycol`, `propylene_glycol`, …), `mass_fraction_pct`, `t_c`, `density_kg_m3`, `cp_kj_kgk`, `viscosity_mpa_s`, `conductivity_w_mk`, `t_freeze_c` | справочные таблицы производителя теплоносителя/научная БД (`Q-06`) |
| `electrical_conductor_tables` | `M10` (кабели) | `conductor_material`, `insulation_kind`, `installation_method`, `cross_section_mm2`, `allowable_current_a` | ПУЭ-7 (таблицы гл. 1.3) — только числовые значения с указанием таблицы/пункта |
| `normative_limits` | все модули | `limit_id`, `document_code`, `clause_ref`, `quantity_kind`, `value`, `unit`, `applicability_json` | ГОСТ EN 378-1, ТР ТС 032/2013, РМРС (морские установки) и др. — только числа и ссылки на пункты, без воспроизведения текста норм |
| `heat_exchangers`, `valves_and_components`, `pipe_catalog` | `M04`, `M05` | см. 00 §5.2 | каталоги производителей, ГОСТ 8732/8734, EN 12735 |

Для производителей `Dorin`, `Copeland`, `Frascold` используются те же таблицы `compressors`, `en12900_polynomials`, `operating_envelopes`; стандарт рейтинга, единицы полинома (`poly_temp_unit`, `poly_output_unit`) и опорная температура (`ref_temp_type`) задаются **для каждой строки** по первоисточнику — никаких допущений «по производителю» в коде.

> [!WARNING]
> Тексты ГОСТ/СП/ПУЭ и каталоги производителей являются объектами авторского права. В каталог переносятся только числовые значения со ссылками на пункт/таблицу/страницу; право распространения данных в коммерческом приложении фиксируется в `license_status` и проверяется ETL (`Q-04`). Это требование к процессу, а не юридическое заключение.

### 5.4. Подписанный манифест каталога
```json
{
  "manifest_version": 1,
  "catalog_version": "2026.12.07.1",
  "schema_version": 1,
  "channel": "release",
  "min_app_version": "1.0.0",
  "created_at": "2026-12-07T00:00:00.000Z",
  "file": { "name": "equipment_catalog.sqlite", "size_bytes": 0, "sha256": "<64 hex>" },
  "content_digest": "<64 hex>",
  "sources": [ { "source_id": "bitzer-kp-180", "sha256": "<64 hex>", "verification_status": "verified", "license_status": "permitted" } ],
  "record_counts": { "compressors": 0, "en12900_polynomials": 0, "operating_envelopes": 0 },
  "revoked_catalog_versions": [],
  "signing_key_id": "rtc-2026-a"
}
```
(Значения `0` и даты выше — заполнители формата, не данные.)

* Подпись: **Ed25519** над `CanonicalJSON(manifest)`; отдельный файл `manifest.sig` (64 байта, base64). На iOS — `CryptoKit.Curve25519.Signing.PublicKey.isValidSignature`; на Linux — `swift-crypto` с тем же API (`V-02`).
* SHA-256 файла обеспечивает целостность, подпись — подлинность; без валидной подписи файл не используется никогда.
* Публичные ключи (до двух, для ротации) встроены в приложение (`CatalogTrustAnchors`), выбор по `signing_key_id`. Приватный ключ хранится офлайн у владельца проекта (аппаратный ключ рекомендуется), **никогда** не попадает в репозиторий, CI-логи или агентам (`Q-03`).

### 5.5. Клиент OTA на iOS (`CatalogUpdate`)

**Хранение:**
```
Application Support/Catalog/
  active.json                      -- указатель {catalog_version, sha256, relative_path}; запись атомарная
  versions/<catalog_version>/equipment_catalog.sqlite
  versions/<catalog_version>/manifest.json + manifest.sig
  staging/<uuid>/                  -- временные загрузки
App bundle/BundledCatalog/         -- базовый каталог (read-only), всегда доступен офлайн
```
* Каталог исключён из резервного копирования (`isExcludedFromBackup = true`) — он восстанавливаем; `ProjectStore` при этом хранит манифесты использованных снимков (`catalog_snapshots`), так что отчёты остаются цитируемыми.
* Файлы каталога собираются с `journal_mode = DELETE` и открываются строго read-only (GRDB `Configuration.readonly = true`); для файла из бандла (read-only ФС) — дополнительно URI-параметр `immutable=1`, чтобы SQLite не пытался создавать `-wal`/`-shm` (`V-04`).

**Машина состояний:**
```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Checking: manual or BGAppRefreshTask
    Checking --> Idle: no newer version
    Checking --> Downloading: newer signed latest.json
    Downloading --> Verifying
    Verifying --> Failed: bad signature or sha256 or size or schema range or min_app_version
    Verifying --> Validating
    Validating --> Failed: integrity_check or foreign_key_check or smoke query fails
    Validating --> Staged
    Staged --> Activating: no active calculation session requires exclusive swap
    Activating --> Active: atomic write of active.json
    Active --> RolledBack: launch health check fails
    RolledBack --> Idle
    Failed --> Idle: staging deleted, current catalog untouched
```

Правила:
1. **Офлайн-гарантия:** ни одна ошибка сети/проверки не затрагивает активный каталог; при повреждении активного — откат на предыдущую версию, затем на `BundledCatalog`.
2. **Атомарность:** активация = атомарная запись `active.json` (`Data.write(options: .atomic)`); файлы версий не перезаписываются, только добавляются.
3. **Снимки и конкурентность:** `actor CatalogProvider` выдаёт `CatalogSnapshot` (неизменяемый: версия, SHA-256, read-only соединение). Расчёт держит свой снимок до конца; активация влияет только на новые снимки. Старая версия удаляется лишь когда на неё нет ссылок и она не входит в «последние 2».
4. **Совместимость:** приложение объявляет `supportedCatalogSchemaVersions` (диапазон). Каталог вне диапазона игнорируется (а не «частично используется»).
5. **Защита от отката:** версия ниже активной отклоняется, если она не подписана как явный откат; версии из `revoked_catalog_versions` помечаются, а отчёты, рассчитанные на них, получают предупреждение «каталог отозван».
6. **Сеть:** только HTTPS (ATS), фоновый `URLSession`; опция «только Wi‑Fi»; ручная проверка в настройках. Дельта-обновления — вне объёма v1 (полная загрузка файла).
7. **Трассировка:** каждый `CalculationRunRecord` получает `CatalogIdentity` из снимка, использованного именно этим расчётом.

### 5.6. Тесты каталога и OTA
| ID | Тест |
| :--- | :--- |
| `CAT-T01` | Двукратная сборка ETL из одинаковых входов → одинаковый `content_digest`. |
| `CAT-T02` | Изменён 1 байт файла каталога → отклонение на `Verifying` (sha256). |
| `CAT-T03` | Подпись чужим ключом / неизвестный `signing_key_id` → отклонение. |
| `CAT-T04` | `schema_version` вне поддерживаемого диапазона → отклонение, активный каталог не меняется. |
| `CAT-T05` | Симуляция сбоя между записью файла версии и `active.json` → после «перезапуска» активен прежний согласованный каталог. |
| `CAT-T06` | Запись с `verification_status = pending_verification` не попадает в канал `release` (ETL). |
| `CAT-T07` | `EquipmentDatabaseSchema.ddl` == `schema/equipment_catalog/V001__init.sql`. |
| `CAT-T08` | Источник с `sha256`, не совпадающим с `sources/manifest.json`, останавливает ETL. |

---

## 6. Коммерческая граница iOS: App Store, StoreKit 2, Free vs Pro

### 6.1. Принцип (неизменяемый)
**Подписка никогда не влияет на точность, безопасность и прозрачность расчётов.** Конкретно, во всех уровнях доступа одинаковы и всегда включены:
* все расчётные модули и оба режима (`.fast` / `.detailed`) в объёме, доступном в приложении;
* все проверки рабочих конвертов, блокировки (`blocker`), предупреждения, проверки EN 378 / ТР ТС;
* отображение всех допущений Быстрого режима, формул, источников и статуса верификации данных;
* обновления каталога, содержащие исправления данных (в том числе отзыв ошибочных данных).

### 6.2. Что может отличаться (кандидаты на Pro, решение — `Q-07`)
| Функция | Free | Pro |
| :--- | :--- | :--- |
| Независимые расчёты и просмотр полной трассы | да | да |
| Сохранение проектов | ограниченное число проектов (число — `Q-07`) | без ограничения |
| Композиция проекта `M10` и финальный отчёт | — / только черновик | да |
| Экспорт PDF/HTML/CSV | текстовый/черновой экспорт **со всеми допущениями и предупреждениями** | все форматы, фирменный бланк организации |
| Синхронизация между устройствами (будущее) | — | да |

Если экспорт в Free разрешён в каком-либо виде, он обязан включать полный реестр допущений, предупреждений и источников (`RV-07`); урезать можно оформление, а не инженерное содержание.

### 6.3. Архитектура
```swift
// Таргет Entitlements (только Apple)
public enum AccessTier: String, Sendable { case free, pro }
public protocol EntitlementProvider: Sendable {
    func currentTier() async -> AccessTier
    var tierUpdates: AsyncStream<AccessTier> { get }
}
public actor StoreKitEntitlementProvider: EntitlementProvider { /* Transaction.currentEntitlements, Transaction.updates */ }
```
* Проверка покупок — `Transaction.currentEntitlements` и подписка на `Transaction.updates`; принимаются только `VerificationResult.verified`. StoreKit 2 хранит транзакции локально, поэтому уровень доступа определяется и без сети; при невозможности определить уровень — `free`, но **без блокировки уже открытых данных пользователя** (проекты остаются читаемыми и экспортируемыми как черновик).
* Решения о доступе принимает только `AppUI` (`FeatureGate`), вызывая `EntitlementProvider`. `CalculationCore`, `ReportEngine`, `ProjectStore` не знают о подписке (граф §1 + `scripts/check_imports.py`).
* Идентификаторы продуктов — заполнители до решения владельца: `<bundle-id>.pro.monthly`, `<bundle-id>.pro.yearly`, опционально `<bundle-id>.pro.lifetime` (`Q-07`).
* Тест `ENT-T01` (обязательный): весь набор Golden-тестов `CalculationCore` и `ReportEngine` выполняется при `AccessTier.free` и `.pro` — результаты и канонические документы побайтово идентичны.
* Тест `ENT-T02`: StoreKit Configuration file в Xcode — покупка, отмена, истечение подписки, возврат средств, восстановление покупок; при понижении уровня сохранённые проекты не удаляются.

### 6.4. TestFlight и выпуск
1. **Internal TestFlight** — команда; канал каталога `dev`/`beta`.
2. **External TestFlight** — приглашённые холодильные инженеры; канал `beta` (строки `pending_verification` помечены в UI и отчётах «данные ожидают верификации»).
3. **App Store** — только канал `release`/`bundled` (исключительно `verified` + `permitted`), поэтапный выпуск (phased release).
4. Обязательные артефакты подачи: `PrivacyInfo.xcprivacy` (без трекинга; проекты хранятся локально), ответы на вопросы о шифровании (используются только стандартные HTTPS и проверка подписи — классификацию подтверждает владелец, `Q-08`), описание сбора данных — «не собираются» при отсутствии аналитики.
5. Перед каждой сборкой App Store: все тесты Docker `swift:6.0` + iOS Simulator зелёные, `scripts/verify_sources.ps1` проходит, `scripts/check_imports.py` проходит.

### 6.5. Масштабирование
* Новые модули `M11`–`M15` добавляются как новые файлы в `CalculationCore` + кодек в `ModuleCodecRegistry` + адаптер отчёта; схема `projects.sqlite` их уже допускает (§3.3).
* Новые справочники — новая миграция каталога `V00N` + `dataset_kind` + JSON Schema; старые версии приложения игнорируют несовместимый каталог (§5.5 п. 4).
* Новые форматы экспорта — новый экспортёр поверх `EngineeringReportDocument` без изменений ядра.

---

## 7. Проверки‑спайки (до опоры на них в коде)

| ID | Что проверить | Где | Что делаем при отрицательном результате |
| :--- | :--- | :--- | :--- |
| `V-01` | Собирается ли и проходит ли тесты `GRDB.swift` (закреплённая версия) в Docker `swift:6.0` на Linux | Docker | GRDB-адаптеры тестируются только на macOS/iOS; логика остаётся покрытой в Linux через `InMemoryProjectStore` и контрактные тесты |
| `V-02` | `swift-crypto` в Linux предоставляет `SHA256` и `Curve25519.Signing` с API, совместимым с `CryptoKit` | Docker | обёртка `SignatureVerifier` с двумя реализациями под `#if canImport(CryptoKit)` |
| `V-03` | Различается ли вывод `JSONEncoder` для `Double` между iOS 17 и Linux `swift:6.0` (обоснование `ADR-03-04`) | Docker + iOS Simulator | независимо от результата канонический writer остаётся (он устраняет зависимость от реализации) |
| `V-04` | Открытие read-only каталога из бандла с `immutable=1` через GRDB без создания `-wal`/`-shm` | iOS Simulator | копирование базового каталога в `Application Support` при первом запуске |
| `V-05` | Время открытия и размер каталога на целевом объёме данных | iOS-устройство | индексы/разбиение каталога по производителям |

## 8. Открытые вопросы к координатору/владельцу

| ID | Вопрос |
| :--- | :--- |
| `Q-01` | Подтвердить отклонения `ADR-03-01`…`ADR-03-05` от `00-system-architecture.md` (после аудита — внести в 00 как изменения версии 1.1). |
| `Q-02` | Хостинг каталога (статический HTTPS/CDN) и домен. |
| `Q-03` | Хранение приватного ключа подписи каталога и процедура ротации. |
| `Q-04` | Разрешения правообладателей (BITZER, Dorin, Copeland, Frascold) на распространение каталожных данных в коммерческом приложении. До получения — `license_status = pending`, данные не попадают в канал `release`. |
| `Q-05` | Верифицированный источник часовых температурных бинов для РФ (`rf_climate_bins`, `M09`). |
| `Q-06` | Конкретные справочники теплофизики продуктов и свойств гликолей для загрузки в `sources/`. |
| `Q-07` | Модель монетизации (подписка / разовая покупка), лимиты Free, идентификаторы продуктов. |
| `Q-08` | Классификация экспортного контроля шифрования для App Store Connect. |

## 9. План реализации после аудита (порядок)

1. `CanonicalCoding` + тесты детерминизма (Linux/macOS) — основа для всего остального.
2. `ProjectStore` (модели, порты, кодеки `M01`–`M10`, движок устаревания, `InMemoryProjectStore`, контрактные тесты).
3. `ReportEngine` (документ, валидатор `RV-01`…`RV-07`, JSON/CSV/HTML/TXT, Golden-файлы).
4. Спайки `V-01`, `V-02`, `V-04`; затем `ProjectStoreGRDB`, `EquipmentDatabaseGRDB`.
5. Нормализация `data/verified/` в конверт v2 (с аудитом) + `tools/catalog-etl/` + `CAT-T01`…`CAT-T08`.
6. `CatalogUpdate` (манифест, подпись, staging, атомарная активация, откат).
7. `ReportEnginePDF`, `Entitlements`, интеграция в `AppUI`, TestFlight.

Каждый шаг проходит независимый аудит (`cross-review`); статус `APPROVED` для расчётных частей по-прежнему требует Golden/Boundary тестов на верифицированных эталонах (`AGENTS.md` §2.9).
