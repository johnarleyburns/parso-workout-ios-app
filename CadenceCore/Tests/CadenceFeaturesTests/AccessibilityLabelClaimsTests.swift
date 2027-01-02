import Foundation
import Testing
import CadencePhoneFeatures

/// What the App Store page may claim under Accessibility (owner, 2027-01-02:
/// "yes improve accessibility"): readable gray text on the iPhone, no moving
/// titles on the Watch with Reduce Motion, and a name for every button.
@Suite struct AccessibilityLabelClaimsTests {
    /// The system's own secondary gray is 3.3:1 on the light background and its
    /// tertiary gray 1.7:1; the theme's grays clear 4.5:1.
    @Test func phoneTextNeverUsesTheSystemGrays() throws {
        let faint = ["foregroundStyle(.secondary)", "foregroundStyle(.tertiary)", "foregroundStyle(.quaternary)",
                     "foregroundStyle(.gray)", "Color.secondary", "? .secondary", "accentText : .secondary)",
                     "destructive : .secondary)", "row.zone) : .secondary)"]
        for (path, source) in try phoneSources() {
            for style in faint { #expect(!source.contains(style), "\(path): \(style)") }
        }
    }

    @Test func theThemeGraysAreReadableOnEveryCard() {
        for appearance in CadenceAppearance.allCases {
            let text = CadenceSemanticPalette.colors(for: appearance)
            let surface = CadenceDesignTokens.colors(for: appearance)
            for foreground in [text.secondary, text.tertiary] {
                for background in [surface.background, surface.card, surface.elevated] {
                    let pair = CadenceContrastPair("gray", foreground: foreground, background: background)
                    #expect(pair.contrastRatio >= 4.5, "\(appearance.rawValue) \(pair.contrastRatio)")
                }
            }
        }
    }

    @Test func coloredWordsUseTheReadableColors() throws {
        for (file, bright) in [
            ("Features/Progress/ProgressView+TestResults.swift", "font(CadenceType.caption).foregroundStyle(.orange)"),
            ("Features/Progress/ProgressView+Cards.swift", "foregroundStyle(.green)"),
            ("Features/Progress/ProgressView+Cards.swift", "foregroundStyle(.blue)"),
            ("Features/Train/ExerciseCardView+RenderingSupport.swift", "foregroundStyle(.orange)"),
            ("Features/Train/WeightKeypadSheet.swift", "foregroundStyle(.orange)"),
            ("Features/Train/ExerciseCardView.swift", "set.isWarmup ? .orange"),
            ("Features/Train/ExerciseCardView+QuickLog.swift", "kind == .warmup ? .orange"),
            ("Features/Home/HomeWhatYouDidRow.swift", "foregroundStyle(.red)"),
            ("Features/Home/HomeWeekDashboardSection+Volume.swift", "foregroundStyle(row.isTracked ? tint("),
            ("Features/Shared/WorkoutElapsedHeader.swift", "? .green : .blue")
        ] {
            #expect(!(try text("Cadence/Cadence/\(file)")).contains(bright), "\(file): \(bright)")
        }
    }

    @Test func watchTitlesStandStillWithReduceMotion() throws {
        let ticker = try text("Cadence/Cadence Watch App Watch App/WatchTickerTitle.swift")
        let count = { (part: String) in ticker.components(separatedBy: part).count - 1 }
        #expect(count("TimelineView(.animation") == 2)
        #expect(count("@Environment(\\.accessibilityReduceMotion) private var reduceMotion") == 2)
        #expect(count("!reduceMotion && (alwaysScroll || WatchTickerPresentation.needsScroll") == 2)
        // A title that does not move ends in an ellipsis instead of a cut letter.
        #expect(!ticker.contains(".fixedSize(horizontal: true"))
        let map = try text("Cadence/Cadence Watch App Watch App/WatchRoutePage.swift")
        #expect(map.contains("withAnimation(reduceMotion ? nil : .default)"))
    }

    @Test func removingASetFromAPastWorkoutHasAName() throws {
        let editor = try text("Cadence/Cadence/Features/Home/ManualStrengthItemEditor.swift")
        let button = try #require(editor.range(of: "Image(systemName: \"minus.circle\")"))
        #expect(editor[button.upperBound...].prefix(160).contains(".accessibilityLabel(Text(\"Remove set\"))"))
    }

    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    private func text(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    private func phoneSources() throws -> [(String, String)] {
        let folder = root.appendingPathComponent("Cadence/Cadence")
        let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        var found: [(String, String)] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            found.append((file.lastPathComponent, try String(contentsOf: file, encoding: .utf8)))
        }
        #expect(found.count > 100)
        return found
    }
}
