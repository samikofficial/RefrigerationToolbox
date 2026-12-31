import CalculationCore
import CanonicalCoding
import CatalogUpdate
import CoreUnits
import Entitlements
import EquipmentDatabase
import Foundation
import Observation
import ProjectStore
import ReportEngine
import ThermoEngine

/// Preferred pressure scale for UI input/display (`bar(a)` vs `bar(g)`).
public enum PressureDisplayScale: String, CaseIterable, Sendable, Hashable, Codable {
    case absoluteBar = "bar(a)"
    case gaugeBar = "bar(g)"
}

/// Preferred temperature unit for UI display.
public enum TemperatureDisplayUnit: String, CaseIterable, Sendable, Hashable, Codable {
    case celsius = "°C"
    case kelvin = "K"
    case fahrenheit = "°F"
}

/// User-configurable display preferences stored at the UI boundary.
/// Conversions always go through `CoreUnits` (`AbsolutePressure` <-> `GaugePressure`, `Temperature`).
public struct UnitDisplayPreferences: Sendable, Hashable {
    public var pressureScale: PressureDisplayScale
    public var temperatureUnit: TemperatureDisplayUnit
    public var atmosphericReference: AtmosphericReference
    public var atmosphericStationLabel: String
    public var language: ReportLanguage
    public var wifiOnlyOTA: Bool
    public var favoriteRefrigerants: [Refrigerant]
    public var organizationName: String
    public var engineerName: String

    public init(
        pressureScale: PressureDisplayScale = .gaugeBar,
        temperatureUnit: TemperatureDisplayUnit = .celsius,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        atmosphericStationLabel: String = "ISO 2533 / Sea Level (1.01325 bar(a))",
        language: ReportLanguage = .ru,
        wifiOnlyOTA: Bool = true,
        favoriteRefrigerants: [Refrigerant] = [.R404A, .R448A, .R134a],
        organizationName: String = "",
        engineerName: String = ""
    ) {
        self.pressureScale = pressureScale
        self.temperatureUnit = temperatureUnit
        self.atmosphericReference = atmosphericReference
        self.atmosphericStationLabel = atmosphericStationLabel
        self.language = language
        self.wifiOnlyOTA = wifiOnlyOTA
        self.favoriteRefrigerants = favoriteRefrigerants
        self.organizationName = organizationName
        self.engineerName = engineerName
    }

    public var isRU: Bool { language == .ru }

    public var formattedReportHeader: String? {
        let org = organizationName.trimmingCharacters(in: .whitespacesAndNewlines)
        let eng = engineerName.trimmingCharacters(in: .whitespacesAndNewlines)
        switch (org.isEmpty, eng.isEmpty) {
        case (true, true): return nil
        case (false, true): return org
        case (true, false): return eng
        case (false, false): return "\(org) • \(eng)"
        }
    }
}

/// Root `@MainActor @Observable` dependency container for `AppUI` (`04-ios-appui-architecture.md` §6).
/// Loads verified bundled datasets (`TabulatedCoolPropBackend`, `SecondaryFluidCatalogLoader`,
/// `VerifiedCatalogJSONLoader`, `BitzerRatingGridEvaluator`, `CatalogBundleManifest`) without
/// fabricating any fallback numbers if a resource is missing.
@MainActor
@Observable
public final class AppEnvironment {
    public var thermo: any ThermoProvider
    public var thermoBackendKind: CoolPropBackendKind
    public let projectStore: any (ProjectRepository & CalculationRunRepository & ProjectGraphRepository & CatalogSnapshotRepository & ReportExportRepository)
    public let entitlements: any EntitlementProvider
    public let catalogManager: CatalogUpdateManager

    public var secondaryFluidCatalog: SecondaryFluidCatalogLoader?
    public var bitzerCatalogBundle: VerifiedBitzerCatalogBundle?
    public var compressorQueryService: CompressorCatalogQueryService?
    public var bitzerR410AEvaluator: BitzerRatingGridEvaluator?
    public var bitzerRulesLoader: BitzerOperatingRulesLoader?
    public var seriesApprovalsLoader: CompressorSeriesApprovalsLoader?
    public var catalogManifest: CatalogBundleManifest?
    public var pue7CablesDataset: PUE7CopperCableDataset?
    public var rfClimateDataset: RFClimateStationsDataset?
    public var foodPropertiesDataset: FoodThermalPropertiesDataset?
    public var rmrsMarineLimitsDataset: RMRSMarineLimitsDataset?
    public var searchIndex: EquipmentSearchIndex = EquipmentSearchIndex()
    public var dataLoadErrors: [String] = []

    public var unitPreferences: UnitDisplayPreferences
    public var activeTier: AccessTier = .free
    public var catalogState: CatalogUpdateState = .idle
    public var activeCatalogPointer: ActiveCatalogPointer

    public let coreVersion: SemanticVersion = SemanticVersion(major: 1, minor: 0, patch: 0)
    public let appVersion: String = "1.0.0"
    public let appBuild: String = "1"

    private static let favoritesDefaultsKey = "rt.favoriteRefrigerants.v1"
    private static let organizationDefaultsKey = "rt.profile.organization.v1"
    private static let engineerDefaultsKey = "rt.profile.engineer.v1"

    public func isFavoriteRefrigerant(_ refrigerant: Refrigerant) -> Bool {
        unitPreferences.favoriteRefrigerants.contains(refrigerant)
    }

    public func toggleFavoriteRefrigerant(_ refrigerant: Refrigerant) {
        var current = unitPreferences.favoriteRefrigerants
        if let idx = current.firstIndex(of: refrigerant) {
            if current.count > 1 {
                current.remove(at: idx)
            }
        } else {
            current.append(refrigerant)
        }
        unitPreferences.favoriteRefrigerants = current
        UserDefaults.standard.set(current.map(\.rawValue), forKey: Self.favoritesDefaultsKey)
    }

    public func saveEngineerProfile(organization: String, engineer: String) {
        unitPreferences.organizationName = organization
        unitPreferences.engineerName = engineer
        UserDefaults.standard.set(organization, forKey: Self.organizationDefaultsKey)
        UserDefaults.standard.set(engineer, forKey: Self.engineerDefaultsKey)
    }

    private var tierObservationTask: Task<Void, Never>?

    public init(
        thermo: (any ThermoProvider)? = nil,
        projectStore: any (ProjectRepository & CalculationRunRepository & ProjectGraphRepository & CatalogSnapshotRepository & ReportExportRepository) = InMemoryProjectStore(),
        entitlements: any EntitlementProvider = StoreKitEntitlementManager(),
        catalogManager: CatalogUpdateManager? = nil,
        unitPreferences: UnitDisplayPreferences = UnitDisplayPreferences(),
        bundledCatalogPointer: ActiveCatalogPointer? = nil,
        resourceBundle: Bundle = .main
    ) {
        self.projectStore = projectStore
        self.entitlements = entitlements
        var resolvedPrefs = unitPreferences
        if let savedFavs = UserDefaults.standard.stringArray(forKey: Self.favoritesDefaultsKey) {
            let parsed = savedFavs.compactMap { Refrigerant(rawValue: $0) }
            if !parsed.isEmpty {
                resolvedPrefs.favoriteRefrigerants = parsed
            }
        }
        if resolvedPrefs.organizationName.isEmpty,
           let savedOrg = UserDefaults.standard.string(forKey: Self.organizationDefaultsKey) {
            resolvedPrefs.organizationName = savedOrg
        }
        if resolvedPrefs.engineerName.isEmpty,
           let savedEng = UserDefaults.standard.string(forKey: Self.engineerDefaultsKey) {
            resolvedPrefs.engineerName = savedEng
        }
        self.unitPreferences = resolvedPrefs

        var loadErrors: [String] = []

        // 1. Select highest-fidelity verified thermodynamic backend via CoolPropBridgeFactory.
        if let thermo {
            self.thermo = thermo
            self.thermoBackendKind = .tabulatedPlanB(version: thermo.backendIdentifier)
        } else {
            let tableURL = resourceBundle.url(forResource: "thermo_saturation_tables_v1", withExtension: "json")
            let selection = CoolPropBridgeFactory.makeProvider(tabulatedJSONURL: tableURL)
            self.thermo = selection.provider
            self.thermoBackendKind = selection.kind
            if case .unavailable(let reason) = selection.kind {
                loadErrors.append("Thermo backend unavailable: \(reason)")
            }
        }

        // 2. Load SecondaryFluidCatalogLoader (CoolProp 8.1.0 INCOMP Water/MEG/MPG).
        var loadedFluids: SecondaryFluidCatalogLoader?
        if let url = resourceBundle.url(forResource: "secondary_fluids_coolprop_v1", withExtension: "json") {
            do {
                loadedFluids = try SecondaryFluidCatalogLoader(fileURL: url)
            } catch {
                loadErrors.append("secondary_fluids_coolprop_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: secondary_fluids_coolprop_v1.json")
        }
        self.secondaryFluidCatalog = loadedFluids

        // 3. Load Verified BITZER v1 Catalog JSON + R410A Rating Grid Evaluator + Multi-Brand Verified Catalogs.
        var loadedBitzerBundle: VerifiedBitzerCatalogBundle?
        var extraBrandRecords: [CompressorRecord] = []
        let loader = VerifiedCatalogJSONLoader()
        if let ecoURL = resourceBundle.url(forResource: "bitzer_ecoline_full_catalog", withExtension: "json"),
           let screwURL = resourceBundle.url(forResource: "bitzer_screw_full_catalog", withExtension: "json"),
           let gridURL = resourceBundle.url(forResource: "bitzer_r410a_rating_grid", withExtension: "json") {
            do {
                let ecoSummary = try loader.loadCompressors(from: try Data(contentsOf: ecoURL))
                let screwSummary = try loader.loadCompressors(from: try Data(contentsOf: screwURL))
                let gridPoints = try loader.loadR410ARatingGrid(from: try Data(contentsOf: gridURL))
                let bundle = VerifiedBitzerCatalogBundle(
                    ecolineV1Compressors: ecoSummary.records,
                    ecolineOutOfScopeExcluded: ecoSummary.outOfScopeExcludedCount,
                    screwV1Compressors: screwSummary.records,
                    screwOutOfScopeExcluded: screwSummary.outOfScopeExcludedCount,
                    r410aRatingGrid: gridPoints
                )
                loadedBitzerBundle = bundle
                self.bitzerCatalogBundle = bundle
                self.bitzerR410AEvaluator = try BitzerRatingGridEvaluator(points: gridPoints)
            } catch {
                loadErrors.append("BITZER v1 catalog load error: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing one or more bundled BITZER catalog JSON resources.")
        }

        for brandResource in ["copeland_stream_verified_v1", "dorin_h_series_verified_v1", "frascold_recip_verified_v1"] {
            if let brandURL = resourceBundle.url(forResource: brandResource, withExtension: "json") {
                do {
                    let parsed = try loader.loadVerifiedBrandCatalog(from: try Data(contentsOf: brandURL))
                    extraBrandRecords.append(contentsOf: parsed)
                } catch {
                    loadErrors.append("\(brandResource).json: \(error.localizedDescription)")
                }
            }
        }

        let allCompressors = (loadedBitzerBundle?.ecolineV1Compressors ?? [])
            + (loadedBitzerBundle?.screwV1Compressors ?? [])
            + extraBrandRecords
        if !allCompressors.isEmpty {
            let excludedCount = (loadedBitzerBundle?.ecolineOutOfScopeExcluded ?? 0)
                + (loadedBitzerBundle?.screwOutOfScopeExcluded ?? 0)
            self.compressorQueryService = CompressorCatalogQueryService(
                records: allCompressors,
                excludedOutOfScopeCount: excludedCount
            )
        }

        // 3b. Load verified BITZER operating rules (VFD/FI windows & oil selection).
        if let rulesURL = resourceBundle.url(forResource: "bitzer_operating_rules", withExtension: "json") {
            do {
                self.bitzerRulesLoader = try BitzerOperatingRulesLoader(fileURL: rulesURL)
            } catch {
                loadErrors.append("bitzer_operating_rules.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: bitzer_operating_rules.json")
        }

        // 3c. Load verified compressor series refrigerant approvals & rating-grid bounds.
        if let approvalsURL = resourceBundle.url(forResource: "compressor_series_approvals_v1", withExtension: "json") {
            do {
                self.seriesApprovalsLoader = try CompressorSeriesApprovalsLoader(fileURL: approvalsURL)
            } catch {
                loadErrors.append("compressor_series_approvals_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: compressor_series_approvals_v1.json")
        }

        // 4. Load CatalogBundleManifest (real version, channel, SHA-256).
        var resolvedPointer = bundledCatalogPointer
        if let manifestURL = resourceBundle.url(forResource: "catalog_manifest_v1", withExtension: "json") {
            do {
                let manifestData = try Data(contentsOf: manifestURL)
                let manifest = try JSONDecoder().decode(CatalogBundleManifest.self, from: manifestData)
                self.catalogManifest = manifest
                if resolvedPointer == nil {
                    resolvedPointer = ActiveCatalogPointer(
                        catalogVersion: manifest.catalogVersion,
                        sha256: manifest.file.sha256,
                        relativePath: "bundled/\(manifest.file.name)",
                        channel: manifest.channel,
                        schemaVersion: manifest.schemaVersion
                    )
                }
            } catch {
                loadErrors.append("catalog_manifest_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: catalog_manifest_v1.json")
        }

        // 5. Load 4 audited normative datasets (ПУЭ-7, СП 131.13330.2020, ASHRAE foods, РМРС).
        var loadedPue7: PUE7CopperCableDataset?
        if let url = resourceBundle.url(forResource: "rf_pue7_copper_cables_v1", withExtension: "json") {
            do {
                loadedPue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(from: url)
            } catch {
                loadErrors.append("rf_pue7_copper_cables_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: rf_pue7_copper_cables_v1.json")
        }
        self.pue7CablesDataset = loadedPue7

        var loadedClimate: RFClimateStationsDataset?
        if let url = resourceBundle.url(forResource: "rf_sp131_climate_stations_v1", withExtension: "json") {
            do {
                loadedClimate = try NormativeReferenceLoaders.loadRFClimateStations(from: url)
            } catch {
                loadErrors.append("rf_sp131_climate_stations_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: rf_sp131_climate_stations_v1.json")
        }
        self.rfClimateDataset = loadedClimate

        var loadedFoods: FoodThermalPropertiesDataset?
        if let url = resourceBundle.url(forResource: "food_thermal_properties_v1", withExtension: "json") {
            do {
                loadedFoods = try NormativeReferenceLoaders.loadFoodThermalProperties(from: url)
            } catch {
                loadErrors.append("food_thermal_properties_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: food_thermal_properties_v1.json")
        }
        self.foodPropertiesDataset = loadedFoods

        if let url = resourceBundle.url(forResource: "rmrs_marine_limits_v1", withExtension: "json") {
            do {
                self.rmrsMarineLimitsDataset = try NormativeReferenceLoaders.loadRMRSMarineLimits(from: url)
            } catch {
                loadErrors.append("rmrs_marine_limits_v1.json: \(error.localizedDescription)")
            }
        } else {
            loadErrors.append("Missing bundled resource: rmrs_marine_limits_v1.json")
        }

        self.searchIndex = EquipmentSearchIndex(
            compressors: allCompressors,
            secondaryFluids: loadedFluids?.tables ?? [],
            climateStations: loadedClimate,
            foodProducts: loadedFoods,
            pue7Cables: loadedPue7
        )
        self.dataLoadErrors = loadErrors

        let defaultPointer = resolvedPointer ?? ActiveCatalogPointer(
            catalogVersion: "1.0.0",
            sha256: String(repeating: "0", count: 64),
            relativePath: "bundled/equipment_catalog_v1.sqlite",
            channel: "dev",
            schemaVersion: EquipmentDatabaseSchema.schemaVersion
        )
        self.activeCatalogPointer = defaultPointer

        if let catalogManager {
            self.catalogManager = catalogManager
        } else {
            #if canImport(CryptoKit)
            let verifier: any CatalogSignatureVerifier = CryptoKitCatalogVerifier(pinnedPublicKeysByID: [:])
            #else
            let verifier: any CatalogSignatureVerifier = DefaultAppCatalogSignatureVerifier()
            #endif
            self.catalogManager = CatalogUpdateManager(
                bundledCatalog: defaultPointer,
                pointerStore: InMemoryCatalogPointerStore(initial: defaultPointer),
                signatureVerifier: verifier,
                sqliteValidator: DefaultAppCatalogSQLiteValidator(),
                trustedKeyIds: ["rt-catalog-2026-ed25519"],
                supportedSchemaRange: 1...EquipmentDatabaseSchema.schemaVersion,
                currentAppVersion: "1.0.0"
            )
        }
    }

    public func bootstrap() async {
        activeTier = await entitlements.currentTier()
        catalogState = await catalogManager.state
        activeCatalogPointer = await catalogManager.currentCatalogPointer()

        tierObservationTask?.cancel()
        tierObservationTask = Task { [weak self] in
            guard let self else { return }
            for await tier in entitlements.tierUpdates {
                if Task.isCancelled { break }
                self.activeTier = tier
            }
        }
    }

    public static func makePreview() -> AppEnvironment {
        AppEnvironment(
            thermo: CoolPropThermoEngine(bridge: UnavailableCoolPropBridge()),
            projectStore: InMemoryProjectStore(),
            entitlements: StubEntitlementProvider(initialTier: .free)
        )
    }
}

/// Fail-closed signature verifier placeholder until Ed25519 public key bundle is configured.
private struct DefaultAppCatalogSignatureVerifier: CatalogSignatureVerifier {
    func verifySignature(manifestCanonicalJSON: Data, signatureBase64: String, signingKeyId: String) -> Bool {
        false
    }
}

/// Validates SQLite header magic bytes before accepting OTA catalog payloads.
private struct DefaultAppCatalogSQLiteValidator: CatalogSQLiteValidator {
    func validateCatalogPayload(_ data: Data, manifest: CatalogBundleManifest) -> Bool {
        let header = Data("SQLite format 3\0".utf8)
        return data.count >= header.count && data.prefix(header.count) == header
    }
}
