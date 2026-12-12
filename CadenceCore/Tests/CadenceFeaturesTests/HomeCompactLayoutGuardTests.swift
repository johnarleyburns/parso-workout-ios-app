import Foundation
import Testing
import CadencePhoneFeatures

/// Structural guards for the compact This Week band and the five-row Start a
/// Workout list.
struct HomeCompactLayoutGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func thisWeekIsCompactWithTheLegendOnTheRight() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("ThisWeekCompactPresentation.rows"))
        #expect(content.contains("compact: true"))
        let card = try source("Cadence/Cadence/Features/Home/WeeklyIntentRingsCard.swift")
        #expect(card.contains("compact"))
        #expect(card.contains("ThisWeekCompactPresentation.ringDiameter"))
    }

    @Test func startWorkoutListIsLiftThreeRecentCardioAndMore() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("Start a Workout"))
        #expect(!controls.contains("Start a workout"))
        #expect(controls.contains("HomeStartList.rows(recentCardio:"))
        #expect(controls.contains("HomeStartList.moreChoices()"))
        #expect(controls.contains("home.start.more"))
    }

    @Test func sectionCardPaddingIsDoubleThePreviousInset() {
        #expect(LayoutMetrics.sectionCardPadding == LayoutMetrics.pagePadding)
        #expect(LayoutMetrics.sectionCardPadding == 16)
    }

    /// The title sits at the card's top-left; the two halves are equal-width;
    /// the ring is centered in the left half and the legend is leading in the
    /// right half. Values are larger and tinted by their own ring.
    @Test func thisWeekUsesEqualHalvesAndRingTintedValues() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(!content.contains("sectionCardPadding"))
        #expect(content.contains("frame(maxWidth: .infinity, alignment: .center)"))
        #expect(content.contains("frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(content.contains("CadenceTheme.weeklyTextTint"))
        #expect(content.contains("row.tintRole"))
        #expect(content.contains("row.amountText"))
        #expect(content.contains("row.unitText"))
        #expect(!content.contains("smallCaps"),
                "SETS and MIN must use the same uppercase size")
        #expect(content.contains(".padding(.bottom, 8)"))
        #expect(!content.contains("thisWeekTitleLeading"))
        #expect(!content.contains("Spacer(minLength: 0)"))

        let home = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(!home.contains("thisWeekTitleLeading"),
                "The rejected midpoint offset state must not come back")
    }

    @Test func setEditorFooterGapIsTheSectionRhythm() {
        #expect(LayoutMetrics.setEditorFooterGap == 8)
    }

    /// Phone This Week and Start a Workout stay frameless and share the page
    /// gutter. The regular-width Home pairs the same panels in cards without
    /// reintroducing the old phone section padding.
    @Test func thisWeekAndStartWorkoutStayFramelessAndLeftAligned() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(!controls.contains("cadenceCard"))
        #expect(content.contains("if isRegularWidth"))
        #expect(!content.contains("sectionCardPadding"))
        #expect(controls.contains(".padding(.bottom, 8)"))
        #expect(!controls.contains(".padding(CGFloat(LayoutMetrics.cardPadding))"))
        #expect(!controls.contains(".padding(.horizontal, 8)"))
    }
}
