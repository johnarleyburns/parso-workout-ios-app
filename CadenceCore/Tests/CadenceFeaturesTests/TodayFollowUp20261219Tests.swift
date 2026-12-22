import Foundation
import Testing

/// Field-feedback follow-ups (2026-12-19): Today/Watch Home responsiveness,
/// Today alignment, and the recommendation review confirmation label.
struct TodayFollowUp20261219Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    private func chunk(in text: String, from marker: String, to endMarker: String) throws -> String {
        let start = try #require(text.range(of: marker), "missing \(marker)")
        let tail = text[start.lowerBound...]
        if let end = tail.range(of: endMarker) {
            return String(tail[..<end.lowerBound])
        }
        return String(tail)
    }

    // MARK: Today alignment

    @Test func todayStartHeaderAlignsWithCardContentAndAllActivitiesWithProgress() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        let header = try chunk(in: controls, from: "Start a workout", to: "LazyVGrid")
        #expect(header.contains(".padding(.horizontal, CadenceTheme.cardInset)"),
                "Start a workout and All activities must share the card content inset with This Week / Progress")
    }

    @Test func observationsRowUsesSameIconColumnAsYoga() throws {
        let observations = try source("Cadence/Cadence/Features/Home/HomeObservationsBar.swift")
        #expect(observations.contains(".frame(width: CadenceTheme.rowIconColumn, height: CadenceTheme.rowIconColumn)"))
        #expect(!observations.contains("minWidth: 38"))
        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaHomeEntryCard.swift")
        #expect(yoga.contains(".frame(width: CadenceTheme.rowIconColumn)"))
    }

    @Test func launchTilesUseTheSavedRowIconColumn() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        let tile = try chunk(in: controls, from: "private func launchTile", to: "private func start(")
        #expect(tile.contains(".frame(width: CadenceTheme.rowIconColumn, height: CadenceTheme.rowIconColumn)"))
        #expect(!tile.contains(".frame(width: 32, height: 32)"))
        let supporting = try source("Cadence/Cadence/Features/Home/HomeTodaySupportingSections.swift")
        #expect(supporting.contains("private struct HomeTodayModuleRow"))
        #expect(supporting.contains(".frame(width: CadenceTheme.rowIconColumn)"))
    }

    // MARK: Recommendation review label

    @Test func strengthRecommendationReviewOffersChooseThisWorkout() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        let detail = try chunk(in: card, from: "struct HomeRecommendationDetailSheet", to: "\n}\n")
        #expect(detail.contains("private var primaryActionTitle: LocalizedStringKey"))
        #expect(detail.contains("if case .strength = recommendation.choice"))
        #expect(detail.contains("return \"Choose this Workout\""))
        #expect(detail.contains("Label(primaryActionTitle, systemImage: primaryActionSymbol)"))
        #expect(detail.contains("home.recommendedForYou.detail.start"))
    }

    @Test func chooseThisWorkoutIsLocalizedInEveryShippedLocale() throws {
        let raw = try source("Cadence/Cadence/Localizable.xcstrings")
        let object = try JSONSerialization.jsonObject(with: Data(raw.utf8))
        let root = try #require(object as? [String: Any])
        let strings = try #require(root["strings"] as? [String: Any])
        let entry = try #require(strings["Choose this Workout"] as? [String: Any],
                                 "Choose this Workout missing from the phone catalog")
        let localizations = try #require(entry["localizations"] as? [String: Any])
        for locale in ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"] {
            let localization = try #require(localizations[locale] as? [String: Any],
                                            "Choose this Workout missing \(locale)")
            let unit = try #require(localization["stringUnit"] as? [String: Any])
            let value = try #require(unit["value"] as? String)
            #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: Today responsiveness

    @Test func todayRenderPathReadsCachedProjectionAndSchedule() throws {
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let primary = try chunk(in: scroll, from: "private func todayPrimaryColumn", to: "private var weeklyDashboardScroll")
        #expect(primary.contains("displayedCoachProjection"))
        #expect(!primary.contains("homeCoachTodayProjection()"))
        #expect(primary.contains("dashboardTopContent"))
        #expect(primary.contains("workoutStartControls"))
        #expect(!primary.contains("YogaHomeEntryCard"))
        #expect(!primary.contains("HomeObservationsBar"))
        #expect(scroll.contains(".task(id: homeCoachProjectionRefreshKey)"))
        #expect(scroll.contains(".task(id: homeTodayScheduleRefreshKey)"))

        let supportingSections = try source("Cadence/Cadence/Features/Home/HomeTodaySupportingSections.swift")
        let remaining = try chunk(in: supportingSections,
                                  from: "var homeRemainingScheduleSection",
                                  to: "var homeSavedRoutinesRow")
        #expect(remaining.contains("cachedTodayScheduledItems"))
        #expect(!remaining.contains("todayScheduledItems()"))

        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        let refreshKey = try chunk(in: recommendation,
                                   from: "var homeRecommendationRefreshKey",
                                   to: "func homeRecommendationContextKey")
        #expect(refreshKey.contains("cachedTodayScheduledItems"))
        #expect(!refreshKey.contains("todayScheduledItems(now:"))

        let cache = try source("Cadence/Cadence/Features/Home/HomeView+TodayProjectionCache.swift")
        #expect(cache.contains("struct HomeCoachProjectionRefreshKey"))
        #expect(cache.contains("func refreshTodayCoachProjectionCache() async"))
        #expect(cache.contains("func refreshTodayScheduleCache() async"))
        #expect(cache.contains("cachedTodayScheduledItems ="))
        #expect(cache.contains("cachedCoachProjection ="))
    }

    // MARK: Watch Home responsiveness

    @Test func watchHomeRecentCardioIsLoadedOffTheRenderPathWithABoundedFetch() throws {
        let root = try watch("WatchRootView.swift")
        #expect(!root.contains("@Query(sort: \\CardioWorkout.start, order: .reverse)"))
        #expect(root.contains("@State var recentCardioTypes: [WorkoutType] = []"))
        #expect(root.contains("refreshRecentCardioTypes()"))
        #expect(root.contains("WatchRoutinesLibraryView(isActive: launcherPage == 3)"))
        #expect(root.contains("isActive: launcherPage == 3"))
        #expect(root.contains("cardioHistoryRevision"))

        let loader = try watch("WatchRootView+HomePerformance.swift")
        #expect(loader.contains("enum WatchRecentCardioLoader"))
        #expect(loader.contains("descriptor.fetchLimit = limit"))
        #expect(loader.contains("Task.detached"))
        #expect(loader.contains("WatchRecentCardioMapping.types"))

        let mapping = try watch("WatchHomeChoiceRows.swift")
        #expect(mapping.contains("enum WatchRecentCardioMapping"))
        #expect(mapping.contains("if recent.count == HomeRecentCardioChoices.visibleLimit { break }"))
        #expect(!mapping.contains("var recentCardioTypes: [WorkoutType]"))
    }

    @Test func inactiveRoutinesPageDoesNotBuildItsListOnToday() throws {
        let routines = try watch("WatchRoutinesLibraryView.swift")
        #expect(routines.contains("var isActive: Bool = true"))
        #expect(routines.contains("if isActive {"))
        #expect(routines.contains("Color.clear"))
    }
}
