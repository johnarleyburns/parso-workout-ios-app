// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CadenceCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .watchOS(.v11),
        .macOS(.v14)
    ],
    products: [
        .library(name: "CadenceWorkoutFeatures", targets: ["CadenceWorkoutFeatures"]),
        .library(name: "CadencePhoneFeatures", targets: ["CadencePhoneFeatures"]),
        .library(name: "CadencePortability", targets: ["CadencePortability"]),
        .library(name: "CadenceCore", targets: ["CadenceCore"]),
        // Foundation-only planning domain; builds and tests on Linux.
        .library(name: "CadencePlanning", targets: ["CadencePlanning"]),
        .library(name: "CadenceExerciseImages", targets: ["CadenceExerciseImages"]),
        // Bundled fydb++ 2D photo thumbnails for the phone Yoga surfaces.
        .library(name: "CadenceYogaMedia", targets: ["CadenceYogaMedia"]),
        // Headless app logic lifted out of SwiftUI Views so `swift test` can
        // exercise it without a simulator (test-pyramid plan, 2026-07-12).
        .library(name: "CadenceFeatures", targets: ["CadenceFeatures"]),
        // Shared deterministic seed catalog for previews + tests.
        .library(name: "CadenceFixtures", targets: ["CadenceFixtures"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/johnarleyburns/free-exercise-db-plusplus.git",
            exact: "1.22.0"
        ),
        // Pinned fydb++ 0.1.0-preview loader, vendored at the release tag so
        // CI does not depend on a second remote package resolution.
        .package(path: "Vendor/FreeYogaDBPlusPlus")
    ],
    targets: [
        // Foundation ONLY — never SwiftUI, SwiftData, HealthKit, UIKit,
        // WatchConnectivity, CoreLocation, StoreKit, or app model types.
        .target(name: "CadencePortability", dependencies: [
            "CadenceCore",
            .product(name: "FreeExerciseDBPlusPlus", package: "free-exercise-db-plusplus"),
            .product(name: "FreeExerciseDBPlusPlusFIT", package: "free-exercise-db-plusplus")
        ], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CadencePortabilityTests", dependencies: ["CadencePortability"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
        .target(name: "CadencePlanning", swiftSettings: [.swiftLanguageMode(.v6)]),
        .target(
            name: "CadenceCore",
            dependencies: [
                "CadencePlanning",
                .product(
                    name: "FreeExerciseDBPlusPlus",
                    package: "free-exercise-db-plusplus"
                ),
                .product(
                    name: "FreeYogaDBPlusPlus",
                    package: "FreeYogaDBPlusPlus"
                )
            ],
            resources: [
                // Versioned Coach knowledge-base changelog (quarterly protocol packs).
                .copy("Resources/coach-kb-version.json"),
                // DB++ names remain the canonical identifiers; this sidecar is
                // the user-facing localized label layer.
                .copy("Resources/exercise-names.i18n.json"),
                // DB++'s own translated names, one small file per language.
                .copy("Resources/ExerciseNames"),
                // Cladiron's own exercise instructions, one file per language.
                .copy("Resources/ExerciseInstructions"),
                // UI copy produced by Core (labels, summaries, errors), looked
                // up with `bundle: .module`.
                .process("Resources/Localizable.xcstrings"),
                // Pinned fydb++ 0.1.0-preview database (CC BY-SA 4.0 data).
                .copy("Resources/free-yoga-db-plusplus.json"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "CadenceExerciseImages",
            dependencies: ["CadenceCore"],
            resources: [.copy("Resources/ExerciseImages")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        // Phone-only bundled fydb++ media. Kept out of the Watch target.
        .target(
            name: "CadenceYogaMedia",
            resources: [.copy("Resources/YogaMedia")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        // Foundation + SwiftData + Observation ONLY. No SwiftUI, no HealthKit,
        // no StoreKit, no UIKit — that is what keeps it testable on macOS.
        .target(
            name: "CadenceFeatures",
            dependencies: [],
            resources: [.process("Resources/Localizable.xcstrings")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(name: "CadenceWorkoutFeatures", dependencies: ["CadenceCore", "CadenceFeatures"],
                swiftSettings: [.swiftLanguageMode(.v6)]),
        // Phone-only dashboards, backup/export, assessment presentation and
        // full plan editing. Never linked into the Watch target.
        .target(name: "CadencePhoneFeatures",
                dependencies: ["CadenceCore", "CadenceFeatures", "CadenceWorkoutFeatures", "CadenceYogaMedia"],
                swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CadencePlatformTests", dependencies: ["CadenceFeatures"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
        .target(name: "CadenceFixtures", dependencies: ["CadenceCore"], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(
            name: "CadencePlanningTests",
            dependencies: ["CadencePlanning"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(name: "CadenceCoreTests", dependencies: [
            "CadencePlanning", "CadenceCore", "CadenceFeatures", "CadenceExerciseImages",
            // Only WeightSuggestionTests.swift needs this, and that file is
            // itself `#if canImport(SwiftData)`-gated (Apple platforms only),
            // so CadenceWorkoutFeatures need not build on Linux for the rest
            // of this target's 83 SwiftData-free tests to compile and run.
            .target(name: "CadenceWorkoutFeatures", condition: .when(platforms: [.iOS, .macOS, .watchOS])),
        ], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(
            name: "CadenceExerciseImagesTests",
            dependencies: ["CadenceCore", "CadenceExerciseImages"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "CadenceFeaturesTests",
            dependencies: ["CadenceFeatures", "CadenceWorkoutFeatures", "CadencePhoneFeatures", "CadenceFixtures"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)
