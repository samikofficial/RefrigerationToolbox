# Engineering Verification & Readiness Matrix (`AGENTS.md` §2.9)

> Auto-generated read-only by `scripts/generate_verification_report.py`.
> **Important (`AGENTS.md` §2.9):** AI cross-review is NOT proof of engineering correctness.
> Formal `APPROVED` status requires independent numerical reference data, passing Golden & Boundary tests, and verified primary source citations.

## 1. SQLite Catalog Integrity Snapshot

- **Database:** `data/verified/equipment_catalog_v1.sqlite` (`315,392` bytes)
- **SHA-256:** `e93ccb643cbbc334d55a10d751eac15f04bdc3856ea1c4c5376414fd8eaa7188`
- **Manifest Match:** `PASS` (`channel`: `dev`, `signingKeyId`: `offline-dev-pending-signing`)
- **`PRAGMA integrity_check`:** `ok`
- **`PRAGMA foreign_key_check`:** `0 errors`
- **PDF Originals Hashed (`sources/manifest.json`):** `4`
- **Swift Test Files (`Tests/`):** `59`

| SQLite Table | Row Count |
|---|---|
| `data_sources` | 9 |
| `compressors` | 224 |
| `compressor_electrical` | 243 |
| `rating_grid_points` | 256 |
| `secondary_fluid_properties` | 105 |
| `rf_pue7_copper_cables` | 12 |
| `rf_climate_stations` | 10 |
| `food_thermal_properties` | 8 |
| `rmrs_marine_limits` | 1 |

## 2. Dataset Verification Tiers

| Source / Dataset | Tier | Status / SHA-256 (prefix) |
|---|---|---|
| `thermo_saturation_tables_v1.json` (CoolProp `8.1.0` HEOS, `645` pts) | `verified_coolprop_heos` | `verified_coolprop_reference` |
| `thermo_cycle_reference_cases.json` (`21` HEOS cycle cases) | `verified_coolprop_heos` | `verified_coolprop_reference` |
| `secondary_fluids_coolprop_v1.json` (CoolProp `8.1.0` INCOMP, `105` pts) | `verified_coolprop_heos` | `verified_coolprop_reference` |
| `ashrae-refrigeration-thermal-properties-foods` | `pending_pdf_verification` | `pending_verification` (`fe6546ed793e…`) |
| `bitzer-csh-csw` | `verified_pdf_hashed` | `verified` (`41f75203b1c1…`) |
| `bitzer-kp-101-rus` | `verified_pdf_hashed` | `verified` (`dc5458dc456f…`) |
| `bitzer-kp-180` | `verified_pdf_hashed` | `verified` (`1a304a4f7340…`) |
| `bitzer-sp-100` | `verified_pdf_hashed` | `verified` (`368bfd496864…`) |
| `coolprop-8.1.0-incomp` | `verified_coolprop_heos` | `verified` (`d4dfd72548f4…`) |
| `rf-pue-7-gost-22483` | `pending_pdf_verification` | `pending_verification` (`74c30f1527a4…`) |
| `rf-sp-131-13330-2020` | `pending_pdf_verification` | `pending_verification` (`269ffa383a9c…`) |
| `rmrs-part-xii-part-vii` | `pending_pdf_verification` | `pending_verification` (`f6582c8458bf…`) |

## 3. Closed v1 Refrigerants (9/9)

| Refrigerant | ASHRAE Safety | Glide Class | CoolProp HEOS Name | Approval Status |
|---|---|---|---|---|
| `R404A` | `A1` | `zeotropic` | `R404A.mix` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R134a` | `A1` | `pure` | `R134a` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R507` | `A1` | `azeotropic` | `R507A.mix` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R448A` | `A1` | `zeotropic` | `R448A.mix` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R449A` | `A1` | `zeotropic` | `R449A.mix` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R32` | `A2L` | `pure` | `R32` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R410A` | `A1` | `quasiAzeotropic` | `R410A.mix` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R290` | `A3` | `pure` | `R290` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |
| `R717` | `B2L` | `pure` | `R717` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |

## 4. Module Readiness Matrix (`M01`–`M15`)

| Module | Name | Implementation | Approval Status |
|---|---|---|---|
| `M01` | Single-Stage Vapor Compression Cycle | `sources/CalculationCore/M01CycleCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M02` | Cold Room Heat Load (Q1–Q5) | `sources/CalculationCore/M02ColdRoomLoadCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M03` | Compressor Selection & Envelope + R410A Grid | `sources/CalculationCore/M03CompressorSelector.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M04` | Condenser & Evaporator Thermal Sizing | `sources/CalculationCore/M04HeatExchangerCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M05` | Expansion Valve & Piping Hydraulics | `sources/CalculationCore/M05ExpansionAndPipingCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M06` | Receiver, Vessels & TR TS 032/2013 | `sources/CalculationCore/M06VesselsAndOilCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M07` | Two-Stage & Economizer Cycles | `sources/CalculationCore/M07TwoStageAndEcoCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M08` | Charge, EN 378-1 Safety & Retrofit | `sources/CalculationCore/M08ChargeAndRetrofitCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M09` | Annual Energy, COP & Electricity Cost | `sources/CalculationCore/M09EnergyAndCostCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M10` | Project Composer & BOM Aggregation | `sources/CalculationCore/M10ProjectComposer.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M11` | Refrigerant P/T & Field SH/SC Diagnostics | `sources/CalculationCore/M11RefrigerantPTCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M12` | Product Cooling/Freezing & Plank Time | `sources/CalculationCore/M12ProductCoolingFreezingCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M13` | Electrical, Starting, Cables & Protection | `sources/CalculationCore/M13ElectricalAndAutomationCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M14` | Marine Refrigeration (RMRS Rules) | `sources/CalculationCore/M14MarineRefrigerationCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |
| `M15` | Chillers, Secondary Fluids & SEER/IPLV | `sources/CalculationCore/M15ChillerAndIndustrialCalculator.swift` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |

## 5. Remaining Gates for Formal `APPROVED` & App Store Release

1. **Native `CoolProp.xcframework` on iOS:** Run `scripts/build_coolprop_xcframework.sh` on macOS and link into the iOS target to replace Plan B constant-`cp` vapor superheat approximation.
2. **macOS / Xcode 16 Build & XCTest:** Verify `.github/workflows/ios-appui-macos-ci.yml` (`xcodegen generate`, `xcodebuild build`, `xcodebuild test`) with `GRDB.swift` and `CryptoKit`.
3. **Official Primary PDFs for Normative Tables:** Archive official PDFs (`СП 131.13330.2020`, `ПУЭ-7`, `ГОСТ 22483-2012`, `ASHRAE Table 3`, `РМРС`) in `sources/originals/` with SHA-256 hashes to upgrade `pending_pdf_verification` -> `verified_pdf_hashed`.
4. **Multi-Brand Manufacturer Golden Datasets:** Add `Dorin`, `Copeland`, and `Frascold` catalogs, full EN 12900 / AHRI 540 10-coefficient polynomials, and numeric operating-envelope polygons (`research/rea/dorin-copeland-frascold-sources.md`).
5. **Production Ed25519 Release Signing:** Switch `catalog_manifest_v1.json` from `channel: "dev"` (`offline-dev-pending-signing`) to `channel: "release"` using `tools/catalog-etl/sign_manifest.py` and pinned public keys in `CryptoKitCatalogVerifier`.

## 6. Discovered Swift Test Suites

- `Tests/CalculationCoreTests/AllNineRefrigerantsRegressionTests.swift`
- `Tests/CalculationCoreTests/BitzerOfficialGoldenTests.swift`
- `Tests/CalculationCoreTests/CalculationCorePhase2Tests.swift`
- `Tests/CalculationCoreTests/CalculationCorePhase3Tests.swift`
- `Tests/CalculationCoreTests/CalculationCorePhase4Tests.swift`
- `Tests/CalculationCoreTests/CalculationCoreTests.swift`
- `Tests/CalculationCoreTests/ColdRoomPullDownTimeEstimatorTests.swift`
- `Tests/CalculationCoreTests/CompressorPowerDeratingEstimatorTests.swift`
- `Tests/CalculationCoreTests/CondenserFoulingImpactEstimatorTests.swift`
- `Tests/CalculationCoreTests/CoolingLoadDiversityEstimatorTests.swift`
- `Tests/CalculationCoreTests/CoolingTowerApproachEstimatorTests.swift`
- `Tests/CalculationCoreTests/CoolingWaterBlowdownEstimatorTests.swift`
- `Tests/CalculationCoreTests/DefrostEnergyEstimatorTests.swift`
- `Tests/CalculationCoreTests/EndToEndPlantIntegrationTests.swift`
- `Tests/CalculationCoreTests/EnergyTariffEstimatorTests.swift`
- `Tests/CalculationCoreTests/EngineeringInvariantStressTests.swift`
- `Tests/CalculationCoreTests/EvaporatorSuperheatValveSizingEstimatorTests.swift`
- `Tests/CalculationCoreTests/HeatRecoveryEstimatorTests.swift`
- `Tests/CalculationCoreTests/InsulationThicknessEstimatorTests.swift`
- `Tests/CalculationCoreTests/LiquidLineFlashGasCheckerTests.swift`
- `Tests/CalculationCoreTests/M03BitzerRealGridTests.swift`
- `Tests/CalculationCoreTests/M13BitzerElectricalAdapterTests.swift`
- `Tests/CalculationCoreTests/MoistureCondensationCheckerTests.swift`
- `Tests/CalculationCoreTests/OilReturnVelocityCheckerTests.swift`
- `Tests/CalculationCoreTests/PerformanceAndDeterminismTests.swift`
- `Tests/CalculationCoreTests/PipeHeatGainEstimatorTests.swift`
- `Tests/CalculationCoreTests/PipeSizingAdvisorTests.swift`
- `Tests/CalculationCoreTests/PlantScenarioComparatorTests.swift`
- `Tests/CalculationCoreTests/PlantWorkflowOrchestratorTests.swift`
- `Tests/CalculationCoreTests/PressureReliefValveSizingEstimatorTests.swift`
- `Tests/CalculationCoreTests/PsychrometricsCalculatorTests.swift`
- `Tests/CalculationCoreTests/PumpHydraulicPowerEstimatorTests.swift`
- `Tests/CalculationCoreTests/RefrigerantChargeEstimatorTests.swift`
- `Tests/CalculationCoreTests/SubcoolerEffectivenessEstimatorTests.swift`
- `Tests/CalculationCoreTests/SuperheatSubcoolingAdvisorTests.swift`
- `Tests/CalculationCoreTests/ThermalExpansionVolumeEstimatorTests.swift`
- `Tests/CalculationCoreTests/VentilationCoolingLoadEstimatorTests.swift`
- `Tests/CanonicalCodingTests/CanonicalCodingTests.swift`
- `Tests/CatalogUpdateTests/CatalogManifestLiveValidationTests.swift`
- `Tests/CatalogUpdateTests/CatalogUpdateTests.swift`
- `Tests/CoreUnitsTests/CoreUnitsTests.swift`
- `Tests/EquipmentDatabaseTests/BitzerOperatingRulesLoaderTests.swift`
- `Tests/EquipmentDatabaseTests/BitzerRatingGridEvaluatorTests.swift`
- `Tests/EquipmentDatabaseTests/EquipmentDatabaseTests.swift`
- `Tests/EquipmentDatabaseTests/EquipmentSearchIndexTests.swift`
- `Tests/EquipmentDatabaseTests/NormativeReferenceLoadersTests.swift`
- `Tests/EquipmentDatabaseTests/SecondaryFluidCatalogLoaderTests.swift`
- `Tests/EquipmentDatabaseTests/VerifiedCatalogLoaderTests.swift`
- `Tests/ProjectStoreTests/ProjectArchiveCodecTests.swift`
- `Tests/ProjectStoreTests/ProjectStoreTests.swift`
- `Tests/ReportEngineTests/DiagnosticsReportAdaptersTests.swift`
- `Tests/ReportEngineTests/ModuleReportAdaptersTests.swift`
- `Tests/ReportEngineTests/PHDiagramSVGExporterTests.swift`
- `Tests/ReportEngineTests/ReportEngineTests.swift`
- `Tests/ReportEngineTests/ScenarioComparisonExportersTests.swift`
- `Tests/ThermoEngineTests/CoolPropBridgeFactoryTests.swift`
- `Tests/ThermoEngineTests/CoolPropGoldenTests.swift`
- `Tests/ThermoEngineTests/PHCurveGeneratorTests.swift`
- `Tests/ThermoEngineTests/ThermoEngineTests.swift`
