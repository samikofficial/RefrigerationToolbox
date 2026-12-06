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
        )
    ]
)
