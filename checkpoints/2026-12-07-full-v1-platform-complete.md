# Checkpoint: Full v1 Platform Complete (SPM core + AppUI sources)

- **Date of integration:** 2026-12-22 (assignment #182, issued 2026-12-07)
- **Branch:** `master`
- **Verified commit:** `1f5e3df` (merge of `swarm-ui-dev-b315d2f2` on top of `0720a22`, merge of `swarm-core-dev-a7ce4171`, on top of `f782597`)
- **Test runner:** Docker `swift:6.0`, `swift test` (Linux x86_64) run on a clean detached worktree of `1f5e3df`
- **Result:** `Executed 79 tests, with 0 failures (0 unexpected)`

## Test breakdown (79/79 passed)

| Suite | Tests |
|---|---|
| `CoreUnitsTests` | 9 |
| `ThermoEngineTests` | 5 |
| `CoolPropGoldenTests` | 7 |
| `EquipmentDatabaseTests` | 9 |
| `VerifiedCatalogLoaderTests` | 3 |
| `CalculationCoreTests` (M01–M03) | 8 |
| `CalculationCorePhase2Tests` (M04–M07) | 8 |
| `CalculationCorePhase3Tests` (M08–M10) | 6 |
| `CalculationCorePhase4Tests` (M11–M15) | 11 |
| `CanonicalCodingTests` | 4 |
| `ProjectStoreTests` | 3 |
| `ReportEngineTests` | 4 |
| `CatalogUpdateTests` | 2 |

## Platform contents on `master`

- **`CoreUnits`** — strictly typed physical quantities (absolute vs gauge pressure, °C/K/ΔK, enthalpy, entropy, flows, powers, extended quantities). No bare `Double` across module boundaries.
- **`ThermoEngine`** — `ThermoProvider` contract, `CoolPropThermoEngine` (bridge protocol for native libCoolProp), and the Plan B `TabulatedCoolPropBackend` (`f782597`), which reads only `data/verified/thermo_saturation_tables_v1.json` (CoolProp 8.1.0 HEOS, 9 refrigerants). It does not extrapolate: outside the tabulated T/P range it throws `ThermoError.outOfEOSBounds`. It never fills in `null` transport properties: they stay `nil`, or the backend throws `ThermoError.missingTransportProperty` in strict mode. Golden-checked against 21 HEOS cycle cases in `data/verified/thermo_cycle_reference_cases.json`.
- **`EquipmentDatabase`** — schema, EN 12900 / AHRI 540 polynomial evaluator, operating-envelope checks, plus `VerifiedCatalogJSONLoader` and `data/verified/equipment_catalog_v1.sqlite` and `catalog_manifest_v1.json` (BITZER v1 scope: 224 unique compressors, 243 electrical rows, 256 R410A rating-grid points, `channel: dev`), built by `tools/catalog-etl/build_catalog.py`. Audited PASS in #175.
- **`CalculationCore`** — modules `M01`–`M15` (user-facing 10 modules mapped onto 15 engine modules, see `architecture/02-extended-modules-spec.md`).
- **`CanonicalCoding`, `ProjectStore`, `ReportEngine`, `CatalogUpdate`** — pure SPM targets (canonical JSON + SHA-256, project storage, report document model, signed catalog update flow).
- **`AppUI/`** — native iOS 17+ SwiftUI sources (XcodeGen `project.yml`, StoreKit 2 entitlement manager, PDFKit report renderer, charts, module workspaces). Audited PASS in #181. **Not compiled by the Linux `swift test` run.** It needs macOS + Xcode 16 (`xcodegen generate && xcodebuild`).

## Not yet verified / remaining milestones

1. **macOS/Xcode build of `AppUI`.** Nothing has compiled or run it on Apple toolchains yet.
2. **Native libCoolProp XCFramework on iOS.** The Plan B tabulated backend uses a constant-`cp` vapor approximation in superheat (`ls`/`COP_theo` tolerance 15% vs HEOS in tests; saturation within 0.2% / 0.05 K). Per `AGENTS.md` §2.9, that isn't enough for `APPROVED` status on cycle work figures.
3. **Official manufacturer Golden tests.** These would compare against BITZER, Dorin, Copeland and Frascold selection software and are still missing. The catalog covers only BITZER v1 scope.
4. **Release catalog signing.** It still uses `offline-dev-pending-signing` on channel `dev`, and licensing review is pending.

> Note: AI cross-review is not proof of engineering correctness (`AGENTS.md` §2.9). No calculation module is `APPROVED` yet.
