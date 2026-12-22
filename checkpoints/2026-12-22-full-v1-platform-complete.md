# Checkpoint: Full v1 Refrigeration Toolbox Platform Complete

- **Date:** 2026-12-22
- **Branch:** `master`
- **Base Commit:** `1f5e3df` (`66 files changed, +43647 / -12 lines` since `261f9a2`)
- **Audit Status:** All constituent commits passed independent cross-review (`@auditor` on `Gemini 4 Neon`, `0 CRITICAL / 0 MAJOR / 0 MINOR`)

## Summary of Audited & Merged Deliverables (`261f9a2..1f5e3df`)

### 1. Architecture & Team Specs (`PASS`)
- [02-extended-modules-spec.md](../architecture/02-extended-modules-spec.md) (`e9795e6`) — specification for `M11`–`M15` and 10↔15 UI module mapping.
- [03-storage-reports-and-catalog-spec.md](../architecture/03-storage-reports-and-catalog-spec.md) (`e9795e6`) — `ProjectStore`, `ReportEngine`, `CatalogUpdate`, `Entitlements` (StoreKit 2), and catalog ETL/OTA architecture.
- [04-ios-appui-architecture.md](../architecture/04-ios-appui-architecture.md) (`f692ab4`) — native iOS 17+ SwiftUI `@Observable` app architecture for iPhone.
- [model-allocation.md](../architecture/model-allocation.md) & [SKILL.md](../.agents/skills/swarm-team/SKILL.md) (`e9795e6`) — hybrid role/model allocation record.

### 2. Extended CalculationCore (`M11`–`M15`) & `CoreUnits` Delta (`4fc04dd`, `a6f4248`)
- `sources/CoreUnits/ExtendedQuantities.swift` — `Angle`, `KinematicViscosity`, `PowerFactor`, `ElectricalResistivity`, `ThermalDiffusivity`.
- `sources/CalculationCore/M11RefrigerantPTCalculator.swift` — P/T lookup, bubble/dew/midpoint, field superheat vs `dewPoint` & subcooling vs `bubblePoint`.
- `sources/CalculationCore/M12ProductCoolingFreezingCalculator.swift` — product cooling/freezing load & Plank freezing time (2nd Law blocker on `targetProductTemp < chamberAirTemp`).
- `sources/CalculationCore/M13ElectricalAndAutomationCalculator.swift` — 1φ/3φ currents, `LRA`/`FLA`/`MRA` rules, `DOL`/`PW`/`Y-Δ`/`VFD` (`CM-SW-01` interlock), cables, `HP`/`LP` & `Delta-P II` guards.
- `sources/CalculationCore/M14MarineRefrigerationCalculator.swift` — РМРС marine inclination (`max(vesselAngles, requiredRMRSLimit) <= equipmentRatedLimit`), CuNi 90/10 seawater fouling, redundancy checks.
- `sources/CalculationCore/M15ChillerAndIndustrialCalculator.swift` — chillers, zeotrope-safe freeze blocker using `min(evapSaturation.bubbleTemp, outletTemp) > freezeTemp + requiredFreezeMargin`, pump hydraulics, seasonal `SEER`/`IPLV`.
- `Tests/CalculationCoreTests/CalculationCorePhase4Tests.swift` — unit & boundary tests covering all 5 modules.
- All 10 user-requested modules + 5 system modules (`M01`–`M15`) are now implemented in `CalculationCore`.

### 3. CoolProp 8.1.0 HEOS ThermoEngine (`86c8640`, `f782597`)
- [generate_coolprop_tables.py](../scripts/generate_coolprop_tables.py) — generated via Docker `python:3.12-slim` with `CoolProp 8.1.0` (`HEOS`).
- `data/verified/thermo_saturation_tables_v1.json` — 9 v1 refrigerants, `645` saturation points (`2 K` step), zero `NaN`/`Inf`, exact `bubble`/`dew`/`glide` (`R448A != R449A`, `R404A != R507`).
- `data/verified/thermo_cycle_reference_cases.json` — `21` HEOS cycle reference cases (`Case_A_EN12900_MT`, `Case_B_LT`, `Case_C_BubbleRef`).
- `sources/ThermoEngine/TabulatedCoolPropBackend.swift` — Plan B `ThermoProvider` strictly bounded to `[T_min, T_max]` / `[P_min, P_max]` (zero extrapolation, throws `ThermoError.missingTransportProperty` on `null` transport props).
- `Tests/ThermoEngineTests/CoolPropGoldenTests.swift` — `7/7` passed in Docker `swift:6.0`.

### 4. Verified BITZER Catalog & SQLite ETL (`e9795e6`, `0720a22`)
- [extract_bitzer_verified.py](../scripts/extract_bitzer_verified.py) & [extracted-bitzer-tables-inventory.md](../research/rea/extracted-bitzer-tables-inventory.md) — `256` ECOLINE/NH3/R290/R410A records + `90` Screw records + `256` R410A rating points (read-only from `sources/extracted/`).
- [build_catalog.py](../tools/catalog-etl/build_catalog.py) — builds `data/verified/equipment_catalog_v1.sqlite` (`224` unique v1 BITZER compressors, `243` `compressor_electrical` rows, `256` R410A `rating_grid_points`, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = []`, zero `R744`/`R515B` leakage) and `data/verified/catalog_manifest_v1.json` (`channel: "dev"`).
- `sources/EquipmentDatabase/VerifiedCatalogJSONLoader.swift` & `Tests/EquipmentDatabaseTests/VerifiedCatalogLoaderTests.swift` — end-to-end SHA-256 verification (`3/3` passed in Docker `swift:6.0`).

### 5. Storage, Reports & OTA Catalog (`9d6efd9`, `a6f4248`)
- `sources/CanonicalCoding/CanonicalCoding.swift` — pure-Swift RFC 6234 `PureSHA256`, `CanonicalJSONParser`, post-NFC UTF-8 sorted-key canonical JSON, `ResultDigestPolicy.v1`.
- `sources/ProjectStore/` — `projects.sqlite` DDL (`ON DELETE SET NULL`/`CASCADE`, composite FKs), `Sendable` repository protocols, `InMemoryProjectStore` actor with DAG cycle check and transitive `.upstreamCatalogChanged` staleness.
- `sources/ReportEngine/` — `ReportValue` covering all `43` `CoreUnits` types (extended with the 5 Phase 4 types in `a6f4248`), `RV-01`..`RV-07` completeness validator (auto-downgrading `.final` -> `.draft` on stale/blocked/`user_supplied`/catalog-changed), deterministic `CanonicalJSON`, `CSV` (`.rfc4180`/`.excelRU`), `PlainText`, and `HTML`+SVG exporters.
- `sources/CatalogUpdate/CatalogManifest.swift` — fail-closed `DottedVersion` validation (`minAppVersion` & anti-rollback), `release`/`bundled` source guard, double rollback (`v3 -> v2 -> bundled`).

### 6. Native iOS 17+ SwiftUI App (`1f5e3df`)
- `21` files under `AppUI/`: `project.yml` (XcodeGen), `Info.plist`, `PrivacyInfo.xcprivacy`, `README.md`, `StoreKitEntitlementManager.swift` (UI-only Free/Pro gate, `RV-07`/`ENT-T01`), `PDFReportRenderer.swift` (`CoreGraphics`/`PDFKit` A4 with `.draft` watermark).
- `AppUI/Sources/AppUI/`: `RefrigerationToolboxApp`, `AppEnvironment`, 4-tab `MainTabView`, 10-module `TenModulesDashboardView` mapped to `M01`–`M15`, `ModuleWorkspaceView` (`.fast` banner, `bar(a)`/`bar(g)` + `AtmosphericReference`, `dew`/`bubble`/`midpoint`, `.blocked` zero-number guard, `CalculationTraceSheet`), `ModuleInputViews`, `PHDiagramChartView` (`bar(g)` axis bound to `AtmosphericReference`), `OperatingEnvelopeChartView`, `SeasonalEnergyChartView`, `ProjectWorkspaceView` + `ReportExportSheet`, `CatalogBrowserView`, `SettingsView`.

## Verification Status (Verified Snapshot)

- **Audited branch test results prior to final merge (Docker `swift:6.0`):**
  - `f782597` (`master` + `TabulatedCoolPropBackend` + `CoolPropGoldenTests`): `76/76 passed` (0 failures)
  - `042cef5` (`swarm-core-dev-a7ce4171` + `VerifiedCatalogLoaderTests`): `72/72 passed` (0 failures; +3 loader tests over `a6f4248`'s `69/69`)
  - `6530095` (`swarm-ui-dev-b315d2f2` + `AppUI`): `69/69 passed` (0 failures)
- **Post-merge combined `swift test` on `1f5e3df` (clean detached worktree) and `d560fe7` (`master` HEAD, Docker `swift:6.0`):** **79/79 passed, 0 failures, 0 unexpected** across all 13 suites:
  - `CoreUnitsTests`: 9/9
  - `ThermoEngineTests`: 5/5
  - `CoolPropGoldenTests`: 7/7
  - `EquipmentDatabaseTests`: 9/9
  - `VerifiedCatalogLoaderTests`: 3/3
  - `CalculationCoreTests` (M01–M03): 8/8
  - `CalculationCorePhase2Tests` (M04–M07): 8/8
  - `CalculationCorePhase3Tests` (M08–M10): 6/6
  - `CalculationCorePhase4Tests` (M11–M15): 11/11
  - `CanonicalCodingTests`: 4/4
  - `ProjectStoreTests`: 3/3
  - `ReportEngineTests`: 4/4
  - `CatalogUpdateTests`: 2/2
- **Note:** `AppUI/` is not compiled by the Linux `swift test` run; it requires macOS + Xcode 16 (`xcodegen generate && xcodebuild`).

## Remaining Milestones for Commercial App Store Release (`AGENTS.md` §2.9)
1. Build & test `AppUI/` on macOS + Xcode 16 (`cd AppUI && xcodegen generate`).
2. Link native C++ `CoolProp.xcframework` (replacing Plan B constant-`cp` vapor approximation; saturation within 0.2% / 0.05 K, superheat `ls`/`COP_theo` tolerance 15% vs HEOS in tests) and `GRDB.swift` concrete repositories (`ProjectStoreGRDB`, `EquipmentDatabaseGRDB`).
3. Add official `Dorin`, `Copeland`, and `Frascold` catalogs, full `EN 12900` / `AHRI 540` 10-coefficient polynomials & numeric operating-envelope polygons, verified RF normative tables (`СП 131.13330`, `СП 109.13330`, `ПУЭ-7`, `РМРС`), Ed25519 release signing for `catalog_manifest`, and official manufacturer Golden test datasets required for formal `APPROVED` status.
