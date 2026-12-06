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
        )
    ],
    targets: [
        .target(
            name: "CoreUnits",
            // Explicit path because repository root already contains lowercase 'sources/' on case-insensitive Windows NTFS.
            path: "sources/CoreUnits"
        ),
        .testTarget(
            name: "CoreUnitsTests",
            dependencies: ["CoreUnits"],
            path: "Tests/CoreUnitsTests"
        )
    ]
)
