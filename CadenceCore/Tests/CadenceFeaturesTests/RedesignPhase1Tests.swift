import Foundation
import Testing
import CadencePhoneFeatures

/// Phase 1 of the iPhone/iPad redesign: retire the "Quick Lift" copy, name the
/// strength/yoga routine entries exactly, and expose the shared design tokens
/// and components the later phases build on. Rendered layout is checked on
/// device; these are headless catalog, source-contract, and contrast tests.
struct RedesignPhase1Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func stringCatalogsRetireQuickLiftCopy() throws {
        for path in [
            "Cadence/Cadence/Localizable.xcstrings",
            "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"
        ] {
            let raw = try source(path).lowercased()
            #expect(!raw.contains("quick lift"), "\(path) still contains retirement copy")
        }
    }

    @Test func routineEntriesUseExactStrengthAndYogaRoutinesNames() throws {
        let phoneCatalog = try source("Cadence/Cadence/Localizable.xcstrings")
        #expect(phoneCatalog.contains("\"Strength routines\""))
        #expect(phoneCatalog.contains("\"Yoga routines\""))

        let routinePicker = try source("Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift")
        #expect(routinePicker.contains(".navigationTitle(\"Strength routines\")"))
        #expect(!routinePicker.contains("Workout Routines"))

        let workoutRoutinePicker = try source("Cadence/Cadence/Features/Train/WorkoutRoutinePicker.swift")
        #expect(workoutRoutinePicker.contains(".navigationTitle(\"Strength routines\")"))
        #expect(!workoutRoutinePicker.contains("Workout Routines"))

        let findRoutines = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routines.swift")
        #expect(findRoutines.contains("String(localized: \"Strength routines\")"))
        #expect(findRoutines.contains("String(localized: \"Yoga routines\")"))
        #expect(!findRoutines.contains("Strength Routines"))
        #expect(!findRoutines.contains("Yoga Routines"))

        let yogaHome = try source("Cadence/Cadence/Features/Yoga/YogaHomeView.swift")
        #expect(yogaHome.contains(".navigationTitle(\"Yoga routines\")"))

        let watchIntents = try source(
            "Cadence/Cadence Watch App Watch App/WatchActionButtonIntents.swift")
        #expect(watchIntents.contains(
            "IntentDescription(\"Starts today's planned workout, or a Strength session.\")"))
    }

    @Test func redesignTokensMatchTheSpecifiedDarkPalette() {
        let dark = CadenceDesignTokens.dark
        #expect(dark.background == CadenceRGB(hex: 0x000000))
        #expect(dark.card == CadenceRGB(hex: 0x1C1C1E))
        #expect(dark.elevated == CadenceRGB(hex: 0x2C2C2E))
        #expect(dark.secondaryText == CadenceRGB(hex: 0xA1A1A8))
        #expect(dark.strength == CadenceRGB(hex: 0x3DDC84))
        #expect(dark.cardio == CadenceRGB(hex: 0xFF5C8A))
        #expect(dark.yoga == CadenceRGB(hex: 0xA78BFA))
        #expect(dark.time == CadenceRGB(hex: 0xF6D743))
        #expect(dark.heartRate == CadenceRGB(hex: 0xFF7A7A))
        #expect(dark.pace == CadenceRGB(hex: 0x6FD3F5))
        #expect(dark.distance == CadenceRGB(hex: 0xC7F36B))
        #expect(dark.warning == CadenceRGB(hex: 0xFFB454))
        #expect(dark.destructive == CadenceRGB(hex: 0xFF6B6B))

        for appearance in CadenceAppearance.allCases {
            let tokens = CadenceDesignTokens.colors(for: appearance)
            let surfaces = [tokens.background, tokens.card, tokens.elevated]
            let foregrounds = [
                ("secondaryText", tokens.secondaryText),
                ("strength", tokens.strength),
                ("cardio", tokens.cardio),
                ("yoga", tokens.yoga),
                ("time", tokens.time),
                ("heartRate", tokens.heartRate),
                ("pace", tokens.pace),
                ("distance", tokens.distance),
                ("warning", tokens.warning),
                ("destructive", tokens.destructive)
            ]
            for (name, foreground) in foregrounds {
                for surface in surfaces {
                    let pair = CadenceContrastPair("test", foreground: foreground, background: surface)
                    #expect(pair.contrastRatio >= 4.5,
                            "\(appearance.rawValue) \(name) contrast \(pair.contrastRatio)")
                }
            }
        }
    }

    @Test func semanticPaletteConfirmsRedesignRolesInDarkMode() {
        let dark = CadenceSemanticPalette.dark
        #expect(dark.secondary == CadenceRGB(hex: 0xA1A1A8))
        #expect(dark.accent == CadenceRGB(hex: 0x3DDC84))
        #expect(dark.yoga == CadenceRGB(hex: 0xA78BFA))
        #expect(dark.warning == CadenceRGB(hex: 0xFFB454))
        #expect(dark.destructive == CadenceRGB(hex: 0xFF6B6B))
    }

    @Test func themeAndSharedComponentsExposeThePhaseOneSurface() throws {
        let theme = try source("Cadence/Cadence/Shared/CadenceTheme.swift")
        for token in [
            "static let background", "static let card", "static let elevated",
            "static let strength", "static let cardio", "static let time",
            "static let heartRate", "static let pace", "static let distance"
        ] {
            #expect(theme.contains(token), "CadenceTheme is missing \(token)")
        }

        let components = try source("Cadence/Cadence/Shared/CadenceComponents.swift")
        for symbol in [
            "struct CadencePrimaryButton", "struct CadenceCircleButton",
            "struct CadenceSectionLabel", "struct CadenceRow", "struct CadenceSheet"
        ] {
            #expect(components.contains(symbol), "Shared components missing \(symbol)")
        }
        #expect(components.contains("accessibilityLabel"))
    }

    @Test func cadenceFontUsesSingleUniformModifierType() throws {
        // A @ViewBuilder switch in cadenceFont grows the opaque View type with
        // every role and overflows Swift's type substitution in Release WMO.
        let type = try source("Cadence/Cadence/Shared/CadenceType.swift")
        #expect(type.contains("var font: Font"))
        #expect(type.contains("font(role.font)"))
        #expect(!type.contains("@ViewBuilder\n    func cadenceFont"))
    }
}
