import Foundation
import Testing
import CadencePhoneFeatures

/// Structural guards for the compact weekly band on Progress and the start
/// workout list.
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
        let content = try source("Cadence/Cadence/Features/Progress/ProgressWeeklyIntentCard.swift")
        #expect(content.contains("ThisWeekCompactPresentation.rows"))
        #expect(content.contains("compact: true"))
        #expect(content.contains("ThisWeekCompactPresentation.ringDiameter"))
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(!home.contains("ThisWeekCompactPresentation.rows"),
                "Home no longer owns the weekly rings")
        let card = try source("Cadence/Cadence/Features/Home/WeeklyIntentRingsCard.swift")
        #expect(card.contains("compact"))
        #expect(card.contains("ThisWeekCompactPresentation.ringDiameter"))
    }

    @Test func startWorkoutListIsStrengthAndCardioWithAllActivitiesSheet() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("Start a workout"))
        #expect(controls.contains("case strength, cardio, yoga"))
        #expect(!controls.contains("HomeStartList.rows(recentCardio:"))
        #expect(!controls.contains("HomeStartList.moreChoices()"))
        #expect(controls.contains("All activities"))
        #expect(controls.contains("CardioTypePickerView("))
        #expect(controls.contains("home.start.more"))
    }

    @Test func sectionCardPaddingIsDoubleThePreviousInset() {
        #expect(LayoutMetrics.sectionCardPadding == LayoutMetrics.pagePadding)
        #expect(LayoutMetrics.sectionCardPadding == 16)
    }

    /// The compact weekly card moved to Progress. Its ring is on the left and
    /// the row values are tinted by their own ring, with one uppercase unit
    /// size for SETS, MIN and MUSCLES.
    @Test func thisWeekUsesRingTintedValuesAndTheSameUppercaseUnit() throws {
        let content = try source("Cadence/Cadence/Features/Progress/ProgressWeeklyIntentCard.swift")
        #expect(!content.contains("sectionCardPadding"))
        #expect(content.contains("frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(content.contains("CadenceTheme.weeklyTextTint"))
        #expect(content.contains("row.tintRole"))
        #expect(content.contains("row.amountText"))
        #expect(content.contains("row.unitText"))
        #expect(!content.contains("smallCaps"),
                "SETS and MIN must use the same uppercase size")
        #expect(content.contains(".textCase(.uppercase)"))
        #expect(!content.contains("thisWeekTitleLeading"))
        #expect(!content.contains("Spacer(minLength: 0)"))
    }

    @Test func thisWeekLabelsUseTheSmallFontAndNoRedundantProgressTag() throws {
        let content = try source("Cadence/Cadence/Features/Progress/ProgressWeeklyIntentCard.swift")
        #expect(content.contains("Text(title(for: row.kind))"))
        // The header is the only body-semibold label left; Strength, Cardio,
        // and Yoga all use the small caption token. The Cladiron redesign routes
        // both through the shared cadenceFont type tokens.
        #expect(content.components(separatedBy: ".cadenceFont(.bodySemibold)").count - 1 == 1)
        #expect(content.components(separatedBy: ".cadenceFont(.captionSemibold)").count - 1 >= 2)
        #expect(!content.contains("Text(\"Progress\")"),
                "the card is already on Progress; the header must not repeat it")
    }

    @Test func setEditorFooterGapIsTheSectionRhythm() {
        #expect(LayoutMetrics.setEditorFooterGap == 8)
    }

    /// Home now carries only the history-based Coach says panel; This Week
    /// moved to Progress. Start a Workout stays frameless and shares the page
    /// gutter without reintroducing the old phone section padding.
    @Test func homeCarriesHistoryCoachSaysAndStartWorkoutStaysFrameless() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("coachSaysPanel"))
        #expect(content.contains("homeWeeklyCoachHistory"))
        #expect(!content.contains("thisWeekPanel"))
        #expect(!content.contains("sectionCardPadding"))
        #expect(!controls.contains(".padding(CGFloat(LayoutMetrics.cardPadding))"))
        #expect(!controls.contains(".padding(.horizontal, 8)"))
    }

    @Test func removedTodaySectionsLiveInTheHeaderOverflowInsteadOfTheBody() throws {
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(!home.contains("YogaHomeEntryCard()"))
        #expect(!home.contains("HomeObservationsBar("))
        #expect(!home.contains("homeRemainingScheduleSection"))
        #expect(!home.contains("homeSavedRoutinesRow"))

        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(header.contains("onYoga"))
        #expect(header.contains("Label(\"Yoga\""))
        #expect(header.contains("Label(\"Fill the Gaps\""))
        #expect(header.contains("Label(\"Easy options\""))
        #expect(header.contains("Label(\"Saved workouts\""))
        #expect(header.contains("Label(\"This Week\""))
        #expect(header.contains("Label(\"Browse routines\""))

        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(!progress.contains("ProgressObservationsView"))
        let menu = try source("Cadence/Cadence/Features/Progress/ProgressSectionMenuButton.swift")
        #expect(!menu.contains("observations"))
    }
}
