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
            dependencies: ["CalculationCore", "CoreUnits", "ThermoEngine", "EquipmentDatabase"],
            path: "Tests/CalculationCoreTests"
        )
    ]
)
