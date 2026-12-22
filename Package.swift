// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RefrigerationCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CoreUnits",
            targets: ["CoreUnits"]
        ),
        .library(
            name: "ThermoEngine",
            targets: ["ThermoEngine"]
        ),
        .library(
            name: "EquipmentDatabase",
            targets: ["EquipmentDatabase"]
        ),
        .library(
            name: "CalculationCore",
            targets: ["CalculationCore"]
        ),
        .library(
            name: "CanonicalCoding",
            targets: ["CanonicalCoding"]
        ),
        .library(
            name: "ProjectStore",
            targets: ["ProjectStore"]
        ),
        .library(
            name: "ReportEngine",
            targets: ["ReportEngine"]
        ),
        .library(
            name: "CatalogUpdate",
            targets: ["CatalogUpdate"]
        )
    ],
    targets: [
        .target(
            name: "CoreUnits",
            // Explicit path because repository root already contains lowercase 'sources/' on case-insensitive Windows NTFS.
            path: "sources/CoreUnits"
        ),
        .target(
            name: "ThermoEngine",
            dependencies: ["CoreUnits"],
            path: "sources/ThermoEngine"
        ),
        .target(
            name: "EquipmentDatabase",
            dependencies: ["CoreUnits"],
            path: "sources/EquipmentDatabase"
        ),
        .target(
            name: "CalculationCore",
            dependencies: ["CoreUnits", "ThermoEngine", "EquipmentDatabase"],
            path: "sources/CalculationCore"
        ),
        .target(
            name: "CanonicalCoding",
            dependencies: ["CoreUnits"],
            path: "sources/CanonicalCoding"
        ),
        .target(
            name: "ProjectStore",
            dependencies: ["CoreUnits", "CalculationCore", "CanonicalCoding"],
            path: "sources/ProjectStore"
        ),
        .target(
            name: "ReportEngine",
            dependencies: ["CoreUnits", "ThermoEngine", "CalculationCore", "CanonicalCoding"],
            path: "sources/ReportEngine"
        ),
        .target(
            name: "CatalogUpdate",
            dependencies: ["EquipmentDatabase", "CanonicalCoding"],
            path: "sources/CatalogUpdate"
        ),
        .testTarget(
            name: "CoreUnitsTests",
            dependencies: ["CoreUnits"],
            path: "Tests/CoreUnitsTests"
        ),
        .testTarget(
            name: "ThermoEngineTests",
            dependencies: ["ThermoEngine", "CoreUnits"],
            path: "Tests/ThermoEngineTests"
        ),
        .testTarget(
            name: "EquipmentDatabaseTests",
            dependencies: ["EquipmentDatabase", "CoreUnits"],
            path: "Tests/EquipmentDatabaseTests"
        ),
        .testTarget(
            name: "CalculationCoreTests",
            dependencies: [
                "CalculationCore",
                "CoreUnits",
                "ThermoEngine",
                "EquipmentDatabase",
                "CanonicalCoding",
                "ProjectStore",
                "ReportEngine"
            ],
            path: "Tests/CalculationCoreTests"
        ),
        .testTarget(
            name: "CanonicalCodingTests",
            dependencies: ["CanonicalCoding", "CoreUnits", "CalculationCore"],
            path: "Tests/CanonicalCodingTests"
        ),
        .testTarget(
            name: "ProjectStoreTests",
            dependencies: ["ProjectStore", "CalculationCore", "CanonicalCoding", "CoreUnits"],
            path: "Tests/ProjectStoreTests"
        ),
        .testTarget(
            name: "ReportEngineTests",
            dependencies: ["ReportEngine", "CalculationCore", "CanonicalCoding", "ThermoEngine", "CoreUnits"],
            path: "Tests/ReportEngineTests"
        ),
        .testTarget(
            name: "CatalogUpdateTests",
            dependencies: ["CatalogUpdate", "EquipmentDatabase", "CanonicalCoding"],
            path: "Tests/CatalogUpdateTests"
        )
    ]
)
