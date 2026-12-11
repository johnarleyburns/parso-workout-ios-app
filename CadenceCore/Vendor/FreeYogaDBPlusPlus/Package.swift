// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FreeYogaDBPlusPlus",
    platforms: [.iOS(.v15), .macOS(.v12), .watchOS(.v8)],
    products: [
        .library(name: "FreeYogaDBPlusPlus", targets: ["FreeYogaDBPlusPlus"]),
    ],
    targets: [
        .target(
            name: "FreeYogaDBPlusPlus",
            path: "Sources/FreeYogaDBPlusPlus"
        ),
        .testTarget(
            name: "FreeYogaDBPlusPlusTests",
            dependencies: ["FreeYogaDBPlusPlus"],
            path: "Tests/FreeYogaDBPlusPlusTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
