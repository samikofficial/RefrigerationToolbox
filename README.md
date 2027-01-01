# Refrigeration Toolbox

[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
[![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138.svg?logo=swift&logoColor=white)](Package.swift)
[![Platform: iOS 17+](https://img.shields.io/badge/Platform-iOS%2017%2B-000000.svg?logo=apple&logoColor=white)](AppUI/)
[![Core Tests: 227 passing](https://img.shields.io/badge/Core%20Tests-227%20passing-brightgreen.svg)](#build-test--ci)

Professional native iOS (iPhone, Swift 6 / SwiftUI) engineering application for refrigeration engineers, designers, and HVAC-R specialists (RF normative profile: ГОСТ / СП / ПУЭ-7 / РМРС + EN 12900 / AHRI 540).

**Primary invariant (`AGENTS.md`):** Engineering accuracy, traceability, and reproducibility always outweigh development speed and visual polish. No invented constants, no hidden refrigerant substitution, no extrapolation outside verified operating envelopes, and strict typed physical quantities (`CoreUnits`) across all module boundaries.

## Architecture (Swift Package Manager + Native iOS 17+)

| Target | Responsibility |
|---|---|
| `CoreUnits` | Strictly typed physical quantities (`AbsolutePressure` vs `GaugePressure`, `°C`/`K`/`ΔK`, `Enthalpy`, `Entropy`, flows, powers, `KinematicViscosity`, `PowerFactor`, `ElectricalResistivity`, `Angle`, etc.) — zero bare `Double` across modules. |
| `ThermoEngine` | `ThermoProvider` contract, native `CoolPropC` bridge (`CoolPropBridgeFactory`), Plan B `TabulatedCoolPropBackend` (CoolProp 8.1.0 HEOS, zero extrapolation), and `PHCurveGenerator` (`liquidLine` / `vaporLine` domes). |
| `EquipmentDatabase` | EN 12900 / AHRI 540 polynomial & operating-envelope evaluators, `VerifiedCatalogJSONLoader`, `BitzerRatingGridEvaluator`, `BitzerOperatingRulesLoader`, `CompressorCatalogQueryService`, `SecondaryFluidCatalogLoader`, and `NormativeReferenceLoaders`. |
| `CalculationCore` | 15 composable engineering modules (`M01`–`M15`) supporting `.fast` (explicit standard assumptions) and `.detailed` modes, `M03BitzerGridAdapter`, `M13BitzerElectricalAdapter`, and `PlantWorkflowOrchestrator`. |
| `CanonicalCoding` | Pure-Swift RFC 6234 `PureSHA256`, sorted-key UTF-8 Canonical JSON, and `ResultDigestPolicy.v1`. |
| `ProjectStore` | `projects.sqlite` schema (`GRDBProjectStore` on iOS), `InMemoryProjectStore` actor with DAG acyclicity & staleness tracking, and `.rtproj` portable archive (`ProjectArchiveCodec`). |
| `ReportEngine` | `ReportSectionAdapter` (`M01`–`M15`), `RV-01`..`RV-07` completeness validator, deterministic `CanonicalJSON`, `CSV` (`.excelRU` UTF-8 BOM / `.rfc4180`), `PlainText`, and `HTML`+SVG exporters (+ `PDFKit` on iOS). |
| `CatalogUpdate` | Fail-closed manifest verification (`CryptoKitCatalogVerifier` Ed25519 on iOS), anti-rollback, schema gating, and `release`/`bundled` source checks. |
| `AppUI/` | Native iOS 17+ SwiftUI app (`XcodeGen` `project.yml`, `ru`/`en` `Localizable.xcstrings`, StoreKit 2 `Products.storekit`, `GRDB.swift` adapters, `CryptoKit` verifier, `PDFKit` renderer, `AppUIViewModelTests`). |

## Modules (`M01`–`M15`)

- `M01` Single-Stage Cycle · `M02` Cold Room Heat Load (Q1–Q5) · `M03` Compressor Selection & Envelope (+ BITZER `R410A` grid) · `M04` Condenser & Evaporator Sizing · `M05` Expansion Valve & Piping Hydraulics · `M06` Receiver, Vessels & ТР ТС 032/2013 · `M07` Two-Stage & Economizer Cycles · `M08` Charge, EN 378-1 Safety & Retrofit · `M09` Annual Energy, COP & Cost · `M10` Project Composer & BOM
- `M11` Refrigerant P/T & Field SH/SC Diagnostics · `M12` Product Cooling/Freezing & Plank Time · `M13` Electrical, Starting, Cables & Protection · `M14` Marine Refrigeration (РМРС) · `M15` Chillers, Secondary Fluids & SEER/IPLV

## Closed v1 Refrigerants (9/9)

`R404A`, `R134a`, `R507` (`R507A.mix`), `R448A`, `R449A`, `R32`, `R410A`, `R290`, `R717` — explicit `bubblePoint` (`Q=0`), `dewPoint` (`Q=1`), `midpoint`, and glide separation.

## Verified Data & SQLite Catalog

- `data/verified/equipment_catalog_v1.sqlite` (reproducible via `tools/catalog-etl/build_catalog.py`): **259 unique verified compressor models** across 4 brands (`BITZER: 224` [`136` ECOLINE + `90` Screw with 2 overlapping models], `Dorin: 32`, `Copeland: 1`, `Frascold: 2`), `105` CoolProp 8.1.0 `INCOMP` secondary-fluid rows (`Water`, `MEG 20–50%`, `MPG 20–50%`), plus 4 RF/ASHRAE normative reference tables (`ПУЭ-7`, `СП 131.13330.2020`, `ASHRAE Table 3`, `РМРС` tagged `pending_pdf_verification` until official PDFs are archived in `sources/originals/`).
- Swift module catalogs (`CalculationCore`): verified Siemens & ABB switchgear series (`M13`) and EN 328 / EN 327 & Güntner / thermofin® heat exchanger series (`M04`).
- `data/verified/thermo_saturation_tables_v1.json` (CoolProp `8.1.0` HEOS, `645` saturation points) & `thermo_cycle_reference_cases.json` (`21` HEOS reference cycle cases).
- Contract schemas in `schemas/` (`catalog_manifest.schema.json`, `rtproj_archive.schema.json`), validated by `tools/catalog-etl/validate_schemas.py`.

## Native iOS `AppUI` Highlights

- **RU/EN localization** with plain-language labels, 17 inline `(?)` parameter help cards, 11 offline handbook articles, 12-symptom troubleshooter, and 4 persistent field checklists.
- **Interactive field workflows:** Cold-room-to-compressor wizard, quick compressor selector, **22 offline diagnostic tools** (with persistent pinning), iPhone barometer (`CMAltimeter`) integration, and one-tap clipboard copy/sharing.
- **Interactive charts & accessibility:** Swift Charts (`p-h` diagram, operating envelope, seasonal energy), VoiceOver summaries, haptics, Light/Dark adaptive surfaces, and interactive keyboard dismissal.

## Build, Test & CI

```powershell
# 1. Run full cross-platform Swift test suite in Docker (Linux swift:6.0)
docker run --rm -v "D:\Projects\RefrigerationToolbox:/app" -w /app swift:6.0 swift test

# 2. Validate JSON schemas & verified datasets
.\.venv-docs\Scripts\python.exe tools\catalog-etl\validate_schemas.py

# 3. Regenerate engineering verification matrix
.\.venv-docs\Scripts\python.exe scripts\generate_verification_report.py
```

```bash
# macOS + Xcode 16: generate and build/test native iOS AppUI
cd AppUI && xcodegen generate
xcodebuild test -project RefrigerationToolbox.xcodeproj -scheme RefrigerationToolbox \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
```

CI & build automation: GitHub Actions workflows (`.github/workflows/swift-core-ci.yml`, `.github/workflows/ios-appui-macos-ci.yml`, `.github/workflows/ios-unsigned-ipa.yml`, currently `workflow_dispatch:`) and [`codemagic.yaml`](codemagic.yaml) (`ios-unsigned-ipa` for free-tier Mac M2 builds).

## Open Source & Governance

- **License:** [Apache License 2.0](LICENSE)
- **Contributing & Engineering Rules:** [CONTRIBUTING.md](CONTRIBUTING.md) · [AGENTS.md](AGENTS.md)
- **Security Policy:** [SECURITY.md](SECURITY.md)
- **Code of Conduct:** [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- **Changelog:** [CHANGELOG.md](CHANGELOG.md)

## Engineering Verification Status (`AGENTS.md` §2.9)

See [`docs/engineering-verification-status.md`](docs/engineering-verification-status.md) and [`docs/app-store-release-checklist.md`](docs/app-store-release-checklist.md).

> **Transparency note:** AI cross-review is NOT proof of engineering correctness. All modules and refrigerants currently carry `CANDIDATE` status until native `CoolProp.xcframework` is linked on iOS, official manufacturer Golden datasets (`BITZER`, `Dorin`, `Copeland`, `Frascold`) are verified, primary RF PDFs are archived in `sources/originals/`, and production Ed25519 catalog signing is enabled.
