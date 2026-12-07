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

    public init(
        pressureScale: PressureDisplayScale = .gaugeBar,
        temperatureUnit: TemperatureDisplayUnit = .celsius,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        atmosphericStationLabel: String = "ISO 2533 / Sea Level (1.01325 bar(a))",
        language: ReportLanguage = .ru,
        wifiOnlyOTA: Bool = true
    ) {
        self.pressureScale = pressureScale
        self.temperatureUnit = temperatureUnit
        self.atmosphericReference = atmosphericReference
        self.atmosphericStationLabel = atmosphericStationLabel
        self.language = language
        self.wifiOnlyOTA = wifiOnlyOTA
    }

    public var isRU: Bool { language == .ru }
}

/// Root `@MainActor @Observable` dependency container for `AppUI` (`04-ios-appui-architecture.md` §6).
@MainActor
@Observable
public final class AppEnvironment {
    public let thermo: any ThermoProvider
    public let projectStore: any (ProjectRepository & CalculationRunRepository & ProjectGraphRepository & CatalogSnapshotRepository & ReportExportRepository)
    public let entitlements: any EntitlementProvider
    public let catalogManager: CatalogUpdateManager

    public var unitPreferences: UnitDisplayPreferences
    public var activeTier: AccessTier = .free
    public var catalogState: CatalogUpdateState = .idle
    public var activeCatalogPointer: ActiveCatalogPointer

    public let coreVersion: SemanticVersion = SemanticVersion(major: 1, minor: 0, patch: 0)
    public let appVersion: String = "1.0.0"
    public let appBuild: String = "1"

    private var tierObservationTask: Task<Void, Never>?

    public init(
        thermo: any ThermoProvider = CoolPropThermoEngine(),
        projectStore: any (ProjectRepository & CalculationRunRepository & ProjectGraphRepository & CatalogSnapshotRepository & ReportExportRepository) = InMemoryProjectStore(),
        entitlements: any EntitlementProvider = StoreKitEntitlementManager(),
        catalogManager: CatalogUpdateManager? = nil,
        unitPreferences: UnitDisplayPreferences = UnitDisplayPreferences(),
        bundledCatalogPointer: ActiveCatalogPointer? = nil
    ) {
        self.thermo = thermo
        self.projectStore = projectStore
        self.entitlements = entitlements
        self.unitPreferences = unitPreferences

        let defaultPointer = bundledCatalogPointer ?? ActiveCatalogPointer(
            catalogVersion: "2026.12.07.1",
            sha256: String(repeating: "0", count: 64),
            relativePath: "bundled/equipment_catalog_v1.sqlite",
            channel: "release",
            schemaVersion: EquipmentDatabaseSchema.schemaVersion
        )
        self.activeCatalogPointer = defaultPointer

        if let catalogManager {
            self.catalogManager = catalogManager
        } else {
            self.catalogManager = CatalogUpdateManager(
                bundledCatalog: defaultPointer,
                pointerStore: InMemoryCatalogPointerStore(initial: defaultPointer),
                signatureVerifier: DefaultAppCatalogSignatureVerifier(),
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
