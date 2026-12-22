# Refrigeration Toolbox — Навигационный индекс (`INDEX.md`)

Компактная карта проекта. Агенты читают этот файл первым, чтобы загружать **только релевантные фрагменты** вместо обхода всего репозитория.

## 1. Правила и регламенты
* [AGENTS.md](AGENTS.md) — обязательные инженерные инварианты, профиль РФ, список 9 хладагентов, критерии `APPROVED`.
* [.agents/skills/cross-review/SKILL.md](.agents/skills/cross-review/SKILL.md) — чек-лист независимого аудита.
* [.agents/skills/swarm-team/SKILL.md](.agents/skills/swarm-team/SKILL.md) — предварительная матрица ролей и моделей для `/swarm`.
* [.agents/skills/token-discipline/SKILL.md](.agents/skills/token-discipline/SKILL.md) — экономия токенов, поиск по индексу и маршрутизация субагентов.
* [.agents/skills/doc-extract/SKILL.md](.agents/skills/doc-extract/SKILL.md) — извлечение данных из PDF/XLSX в `.venv-docs`.
* [.agents/hooks.json](.agents/hooks.json) — `PreToolUse`-защита оригиналов и проверенных данных.

## 2. Документация и спецификации
* [docs/README.md](docs/README.md) — обзор технической документации.
* [docs/context-and-workflow.md](docs/context-and-workflow.md) — правила `checkpoints/`, `/context`, `/btw`, `/compact`, субагентов.
* [docs/coolprop-verification-plan.md](docs/coolprop-verification-plan.md) — план верификации CoolProp на 9 хладагентах для iOS.
* [docs/engineering-verification-status.md](docs/engineering-verification-status.md) — матрица верификации и готовности (`M01`–`M15`, 9 хладагентов, SQLite, `AGENTS.md` §2.9).
* [docs/app-store-release-checklist.md](docs/app-store-release-checklist.md) — чек-лист подготовки к TestFlight и App Store.
* [docs/github-and-macos-quickstart.md](docs/github-and-macos-quickstart.md) — пошаговый старт: GitHub, macOS CI, Xcode 16, `CoolProp.xcframework` и расширение каталогов.
* [docs/demo/index.html](docs/demo/index.html) — автономный HTML/CSS демо-хаб с живым `lg p-h` отчётом `R448A` и сравнением `R404A`/`R448A`/`R290`.
* [AppUI/Metadata/app-store-ru-en.md](AppUI/Metadata/app-store-ru-en.md) — готовые RU/EN метаданные App Store Connect и заметки для App Review.
* [AppUI/Metadata/privacy-policy-ru-en.md](AppUI/Metadata/privacy-policy-ru-en.md) — политика конфиденциальности и условия StoreKit 2 подписки (RU/EN).
* [architecture/README.md](architecture/README.md) — архитектурные решения (ADR), схемы SPM и SQLite.
* [architecture/00-system-architecture.md](architecture/00-system-architecture.md) — системная архитектура iOS (SPM-модули, строгие физические единицы `CoreUnits`, контракт `ThermoEngine`, схема SQLite `EquipmentDatabase`, трассировка `CalculationTrace`).
* [architecture/01-ten-modules-spec.md](architecture/01-ten-modules-spec.md) — спецификация 10 инженерных модулей (`M01`–`M10`): входы, Быстрый/Подробный режимы, выходы, блокировки, Golden/Boundary тесты и композиция.
* [architecture/02-extended-modules-spec.md](architecture/02-extended-modules-spec.md) — спецификация расширенных модулей (`M11`–`M15`: хладагенты `P/T` + SH/SC, охлаждение/заморозка продуктов, электрика/автоматика ПУЭ-7 + BITZER, судовые установки РМРС, чиллеры/гликоли/SEER-IPLV) и карта соответствия 10 модулям iOS.
* [architecture/03-storage-reports-and-catalog-spec.md](architecture/03-storage-reports-and-catalog-spec.md) — спецификация `CanonicalCoding`, `ProjectStore` (`projects.sqlite`, граф портов, кодеки, устаревание), `ReportEngine` / `ReportEnginePDF`, офлайн-ETL каталога (`data/verified/` → `equipment_catalog.sqlite`), OTA `CatalogUpdate` и `Entitlements` (StoreKit 2).
* [architecture/04-ios-appui-architecture.md](architecture/04-ios-appui-architecture.md) — архитектура нативного SwiftUI `AppUI` (iOS 17+, `@Observable`, 4 вкладки + 10-модульный экран, `Swift Charts` `p-h`/конверт/бины, явные бейджи `bar(a)`/`bar(g)` и Fast-допущений, `ProjectWorkspaceView`, `PDFKit` + `ShareLink`, StoreKit 2 `FeatureGate`, TestFlight/App Store).
* [architecture/agent-team.md](architecture/agent-team.md) — постоянные и специализированные роли AI-команды.
* [architecture/model-allocation.md](architecture/model-allocation.md) — целевое распределение и фактическая проверка доступности моделей.
* [architecture/agent-workflow.md](architecture/agent-workflow.md) — протокол взаимодействия агентов и правила валидации.

## 3. База знаний и источники данных
* [references/README.md](references/README.md) — компактные проверенные выдержки из нормативов РФ и справочников.
* [sources/README.md](sources/README.md) — правила работы с первоисточниками (`originals/`, `extracted/`, `manifest.json`).
* [sources/manifest.json](sources/manifest.json) — реестр источников, версий, дат и `SHA-256`.
* [data/README.md](data/README.md) — разделение `verified/` (проверенные таблицы) и `golden/` (эталонные тесты).
* [audit/README.md](audit/README.md) — отчёты независимых технических проверок.
* [checkpoints/README.md](checkpoints/README.md) — компактные снимки состояния этапов.

## 4. Скрипты обслуживания
* `scripts/verify_sources.ps1` — проверка целостности `SHA-256` по `sources/manifest.json`.
* `scripts/add_source.ps1` — безопасное добавление нового оригинала в `sources/originals/` с расчётом `SHA-256` и установкой `+R`.
* `scripts/backup_knowledge.ps1` — резервное копирование оригиналов и проверенных данных.
* `scripts/kb_search.py` — локальный SQLite FTS5-поиск по базе знаний и `sources/extracted/` (возвращает точные диапазоны строк).
