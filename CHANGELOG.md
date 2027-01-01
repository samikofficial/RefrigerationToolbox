# Changelog

All notable changes to **Refrigeration Toolbox** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

- Native `CoolProp.xcframework` linking on iOS and official macOS/Xcode Simulator screenshot verification.
- Primary PDF archival for normative RF standards (`ПУЭ-7`, `СП 131.13330.2020`, `РМРС`) and per-model heat exchanger rating tables.
- Production Ed25519 catalog signing workflow.

## [0.1.0-alpha] - 2027-01-01

### Added

- **Swift 6 Calculation Core (`M01`–`M15`):** 15 composable refrigeration engineering modules with `.fast` (explicit assumptions) and `.detailed` modes, strict typed physical quantities (`CoreUnits`), and explicit `bubble`/`dew`/`midpoint` and `bar(a)`/`bar(g)` handling.
- **Closed v1 Refrigerant Set (9/9):** `R404A`, `R134a`, `R507` (`R507A.mix`), `R448A`, `R449A`, `R32`, `R410A`, `R290`, and `R717`.
- **Thermodynamic Engine (`ThermoEngine`):** `ThermoProvider` abstraction, native `CoolPropC` bridge, offline `TabulatedCoolPropBackend` (CoolProp `8.1.0` HEOS, zero extrapolation), and `PHCurveGenerator`.
- **Verified Equipment Catalog (`EquipmentDatabase` & `CalculationCore`):** SQLite + JSON catalog (`equipment_catalog_v1.sqlite`) covering **259 unique verified compressor models** across 4 brands (`BITZER: 224`, `Dorin: 32`, `Copeland: 1`, `Frascold: 2`), CoolProp `8.1.0` `INCOMP` secondary fluids (`105` rows), and RF/ASHRAE normative reference tables, plus Swift module catalogs for Siemens & ABB switchgear (`M13`) and EN 328 / EN 327 & Güntner / thermofin® heat exchanger series (`M04`).
- **Integrity, Storage & Reporting:** RFC 6234 pure-Swift SHA-256 and canonical JSON (`CanonicalCoding`), offline `ProjectStore` with `.rtproj` portable archives, fail-closed `CatalogUpdate` manifest verification, and deterministic `ReportEngine` exports (`CanonicalJSON`, `CSV`, `PlainText`, XSS-escaped `HTML`+SVG, and iOS `PDFKit`) with `RV-01`–`RV-07` validation.
- **Native iOS 17+ `AppUI` (SwiftUI):** RU/EN localization, guided cold-room-to-compressor wizard, quick compressor selector, 22 offline field diagnostic tools, interactive Swift Charts (`p-h`, operating envelope, seasonal energy), offline engineering handbook & checklists, iPhone barometer (`CMAltimeter`) integration, VoiceOver accessibility, haptics, one-tap clipboard copy, and interactive keyboard dismissal.
- **CI, Verification & Release Tooling:** Cross-platform Docker `swift:6.0` test suite (**227 passing tests**), `scripts/preflight_release_check.py`, JSON schema validation (`tools/catalog-etl/validate_schemas.py`), manual GitHub Actions workflows, and `codemagic.yaml` (`ios-unsigned-ipa`).
- **Open Source Governance:** `Apache-2.0` `LICENSE`, `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, GitHub Issue/PR templates, `CODEOWNERS`, and `dependabot.yml`.

> **Note:** Per `AGENTS.md` §2.9, modules and refrigerants remain at `CANDIDATE` status until primary normative PDFs, manufacturer Golden datasets, native `CoolProp.xcframework`, and production Ed25519 signing are completed.
