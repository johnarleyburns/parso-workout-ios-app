import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

struct HomeCoachPresentationTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 2
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    private func recommendation(id: String = "cardio.run.outdoor",
                                type: CardioType = .run,
                                indoor: Bool = false,
                                title: String = "Easy Run",
                                minutes: Int = 20) -> HomeRecommendation {
        HomeRecommendation(
            id: id,
            choice: .cardio(type: type, indoor: indoor),
            title: title,
            reason: "You have completed two lifts this week and are due for easy aerobic work.",
            symbol: indoor ? "figure.indoor.cycle" : "figure.run",
            durationMinutes: minutes,
            isOutdoor: !indoor,
            timeOfDay: .morning,
            weather: nil,
            createdAt: date(2026, 12, 18, 9, 41))
    }

    private func makeHistory(strength: Int = 2, cardio: Int = 0, yoga: Int = 0,
                             days: Int = 2, last: Int = 0,
                             now: Date) -> HomeWeeklyCoachHistory {
        HomeWeeklyCoachHistory(
            thisWeek: .init(strengthSessions: strength, cardioSessions: cardio,
                            yogaSessions: yoga, trainingDays: days),
            lastWeek: .init(strengthSessions: last),
            weekKey: "2026-12-14")
    }

    private func input(now: Date,
                       history: HomeWeeklyCoachHistory,
                       recommendation: HomeRecommendation? = nil,
                       weather: WorkoutWeatherSnapshot? = nil,
                       cachedAt: Date? = nil,
                       preference: Bool = true,
                       authorized: Bool = true,
                       hydrating: Bool = false,
                       active: HomeCoachActiveSession? = nil,
                       scheduled: [HomeTodayScheduledItem] = [],
                       justSaved: UUID? = nil,
                       hasPlan: Bool = true,
                       eligibleHistory: Bool = true) -> HomeCoachPresentationInput {
        HomeCoachPresentationInput(
            now: now,
            calendar: calendar,
            isHydrating: hydrating,
            activeSession: active,
            scheduledItems: scheduled,
            indoorAlternative: nil,
            justSavedWorkoutID: justSaved,
            hasEligibleCompletedHistory: eligibleHistory,
            hasEligiblePlan: hasPlan,
            weeklyHistory: history,
            recommendation: recommendation,
            weather: weather,
            weatherCachedAt: cachedAt,
            weatherPreferenceEnabled: preference,
            weatherAuthorized: authorized,
            unit: .pounds,
            historyRevision: "history-1",
            sessionStateKey: active?.sessionID?.uuidString ?? "none",
            selectedPlanID: nil,
            excludedKeys: [])
    }

    @Test func activeSessionWinsAndSuppressesCompetingStarts() {
        let now = date(2026, 12, 18, 9, 41)
        let active = HomeCoachActiveSession(sessionID: UUID(), title: "Upper Strength",
                                            isWatchOwned: false, setsCount: 2)
        let scheduled = [HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "occ-1", title: "Evening Run",
            scheduledDate: date(2026, 12, 18, 18), durationMinutes: 30,
            isRepeating: false, modality: .cardio)]
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now), recommendation: recommendation(),
            weather: WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7, updatedAt: now.addingTimeInterval(-120)),
            cachedAt: now.addingTimeInterval(-60), active: active, scheduled: scheduled))
        #expect(result.intent == .liveOrResume)
        #expect(result.suppressesStarts)
        #expect(result.mainRoute == .resumeStrength(active.sessionID!))
        #expect(result.weather == nil, "A live session cannot show a competing weather CTA")
        #expect(result.message.contains("twice") || result.message.contains("2"))
    }

    @Test func watchOwnedSessionOffersOpenOnWatch() {
        let now = date(2026, 12, 18, 9, 41)
        let active = HomeCoachActiveSession(sessionID: nil, title: "Outdoor Run",
                                            isWatchOwned: true, setsCount: 0)
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now), active: active))
        #expect(result.intent == .liveOrResume)
        #expect(result.mainRoute == .openOnWatch)
        #expect(result.actionTitle == "Open on Watch")
        #expect(result.suppressesStarts)
    }

    @Test func hydratingUsesStaticNeutralStateInsteadOfFirstUseInvitation() {
        let now = date(2026, 12, 18, 9, 41)
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(strength: 0, days: 0, now: now),
            hydrating: true, eligibleHistory: false))
        #expect(result.intent == .loading)
        #expect(result.mainRoute == nil)
        #expect(result.message.localizedCaseInsensitiveContains("loading"))
        #expect(!result.message.localizedCaseInsensitiveContains("browse routines"))
    }

    @Test func scheduledItemKeepsOccurrenceAndCurrentWeatherWithoutMovingIt() {
        let now = date(2026, 12, 18, 9, 41)
        let item = HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "occ-run-6pm", title: "Run",
            scheduledDate: date(2026, 12, 18, 18), durationMinutes: 30,
            isRepeating: false, modality: .cardio)
        let storm = WorkoutWeatherSnapshot(condition: .thunderstorms,
                                           temperatureCelsius: 24.4,
                                           updatedAt: now.addingTimeInterval(-180))
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now),
            weather: storm, cachedAt: now.addingTimeInterval(-90), scheduled: [item]))
        #expect(result.intent == .scheduled)
        #expect(result.mainRoute == .scheduledOccurrence("occ-run-6pm"))
        #expect(result.weather?.conditionText == "Thunderstorms")
        #expect(result.weather?.temperatureText == "76°F")
        #expect(result.message.localizedCaseInsensitiveContains("check again later"))
        #expect(result.actionTitle == "Review run")
        #expect(result.weather?.isUnsafe == true)
    }

    @Test func justSavedWorkoutPrecedesSuggestionAndHistoryInvitation() {
        let now = date(2026, 12, 18, 9, 41)
        let saved = UUID()
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(strength: 3, days: 3, now: now),
            recommendation: recommendation(), justSaved: saved))
        #expect(result.intent == .justSaved)
        #expect(result.mainRoute == .workoutSummary(saved))
        #expect(result.message.contains("3"))
        #expect(result.weather == nil)
    }

    @Test func noHistoryAndNoPlanInvitesRoutinesWithoutAssumedGoalOrLocation() {
        let now = date(2026, 12, 18, 9, 41)
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(strength: 0, days: 0, now: now),
            weather: WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7,
                                            updatedAt: now.addingTimeInterval(-60)),
            cachedAt: now.addingTimeInterval(-30), hasPlan: false, eligibleHistory: false))
        #expect(result.intent == .firstUse)
        #expect(result.mainRoute == .browseRoutines)
        #expect(result.weather == nil)
        #expect(!result.message.localizedCaseInsensitiveContains("missed"))
        #expect(!result.message.localizedCaseInsensitiveContains("location"))
    }

    @Test func suggestionCombinesHistoryWeatherAndSingleCompatibleAction() {
        let now = date(2026, 12, 18, 9, 41)
        let clear = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7,
                                           updatedAt: now.addingTimeInterval(-180))
        let rec = recommendation()
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(strength: 2, days: 2, now: now),
            recommendation: rec, weather: clear,
            cachedAt: now.addingTimeInterval(-120)))
        #expect(result.intent == .suggestion)
        #expect(result.mainRoute == .recommendation(rec))
        #expect(result.preview?.route == result.mainRoute)
        #expect(result.preview?.id == rec.id)
        #expect(result.preview?.title == "Easy Run")
        #expect(result.preview?.summary == "20 min")
        #expect(result.actionTitle == "Review run")
        #expect(result.weather?.conditionText == "Clear")
        #expect(result.weather?.temperatureText == "62°F")
        #expect(result.message.contains("two lifts"))
        #expect(result.message.localizedCaseInsensitiveContains("aerobic"))
    }

    @Test func stormsReplaceOutdoorSuggestionWithIndoorAlternative() {
        let now = date(2026, 12, 18, 9, 41)
        let storm = WorkoutWeatherSnapshot(condition: .thunderstorms,
                                           temperatureCelsius: 24.4,
                                           updatedAt: now.addingTimeInterval(-120))
        let indoor = recommendation(id: "cardio.cycle.indoor", type: .cycle,
                                    indoor: true, title: "Indoor Cycle", minutes: 20)
        let base = input(now: now, history: makeHistory(now: now),
                         recommendation: recommendation(), weather: storm,
                         cachedAt: now.addingTimeInterval(-90))
        let result = HomeCoachPresentation.make(
            input: base.replacingIndoorAlternative(indoor))
        #expect(result.intent == .suggestion)
        #expect(result.mainRoute == .recommendation(indoor))
        #expect(result.weather?.isUnsafe == true)
        #expect(result.actionTitle == "Review indoor cycle")
    }

    @Test func absentOrIneligibleWeatherNeverShowsTemperatureConditionOrAttribution() {
        let now = date(2026, 12, 18, 9, 41)
        let snapshot = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7,
                                              updatedAt: now.addingTimeInterval(-60))
        let cases: [(WorkoutWeatherSnapshot?, Date?, Bool, Bool)] = [
            (nil, nil, true, true),
            (snapshot, nil, true, true),
            (snapshot, now.addingTimeInterval(-60), false, true),
            (snapshot, now.addingTimeInterval(-60), true, false),
            (snapshot, now.addingTimeInterval(-1800), true, true),
            (snapshot, now.addingTimeInterval(-60), true, true),
        ]
        for (index, item) in cases.enumerated() {
            var adjusted = snapshot
            if index == 5 {
                adjusted = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7,
                                                   updatedAt: now.addingTimeInterval(-1800))
            }
            let result = HomeCoachPresentation.make(input: input(
                now: now, history: makeHistory(now: now), recommendation: recommendation(),
                weather: adjusted, cachedAt: item.1, preference: item.2, authorized: item.3))
            #expect(result.weather == nil, "case \(index)")
            let copy = result.message.lowercased()
            #expect(!copy.contains("°f") && !copy.contains("°c"), "case \(index)")
            #expect(!copy.contains("clear"), "case \(index)")
            #expect(!result.weatherAttributionVisible, "case \(index)")
        }
    }

    @Test func missingTemperatureIsOmittedNotRenderedAsZero() {
        let now = date(2026, 12, 18, 9, 41)
        let snapshot = WorkoutWeatherSnapshot(condition: .clear,
                                              updatedAt: now.addingTimeInterval(-60))
        let display = HomeWeatherEligibility.display(
            snapshot: snapshot, cachedAt: now.addingTimeInterval(-30),
            now: now, preferenceEnabled: true, authorized: true, unit: .pounds)
        #expect(display?.conditionText == "Clear")
        #expect(display?.temperatureText == nil)
        #expect(display?.accessibilityText.contains("0") == false)
    }

    @Test func unknownConditionAndFutureTimestampsAreRejected() {
        let now = date(2026, 12, 18, 9, 41)
        let unknown = WorkoutWeatherSnapshot(condition: .unknown, temperatureCelsius: 10,
                                             updatedAt: now.addingTimeInterval(-60))
        let future = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 10,
                                            updatedAt: now.addingTimeInterval(60))
        let futureCache = now.addingTimeInterval(60)
        #expect(HomeWeatherEligibility.display(snapshot: unknown, cachedAt: now, now: now,
                                                preferenceEnabled: true, authorized: true,
                                                unit: .kilograms) == nil)
        #expect(HomeWeatherEligibility.display(snapshot: future, cachedAt: now, now: now,
                                                preferenceEnabled: true, authorized: true,
                                                unit: .kilograms) == nil)
        #expect(HomeWeatherEligibility.display(
            snapshot: WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 10,
                                             updatedAt: now.addingTimeInterval(-60)),
            cachedAt: futureCache, now: now, preferenceEnabled: true, authorized: true,
            unit: .kilograms) == nil)
    }

    @Test func exactThirtyMinutesExpiresWeatherEligibility() {
        let now = date(2026, 12, 18, 9, 41)
        let snapshot = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 10,
                                              feelsLikeCelsius: 9,
                                              updatedAt: now.addingTimeInterval(-1799))
        #expect(HomeWeatherEligibility.display(snapshot: snapshot,
                                                cachedAt: now.addingTimeInterval(-1799),
                                                now: now, preferenceEnabled: true,
                                                authorized: true, unit: .kilograms) != nil)
        let expiredObservation = WorkoutWeatherSnapshot(
            condition: .clear, temperatureCelsius: 10,
            updatedAt: now.addingTimeInterval(-1800))
        #expect(HomeWeatherEligibility.display(snapshot: expiredObservation,
                                                cachedAt: now.addingTimeInterval(-60),
                                                now: now, preferenceEnabled: true,
                                                authorized: true, unit: .kilograms) == nil)
        let expiredCache = HomeWeatherEligibility.display(
            snapshot: snapshot, cachedAt: now.addingTimeInterval(-1800),
            now: now, preferenceEnabled: true, authorized: true, unit: .kilograms)
        #expect(expiredCache == nil)
    }

    @Test func noHistoryAndNoSuggestionOffersFindOrRoutinesWithoutZeroClaims() {
        let now = date(2026, 12, 18, 9, 41)
        let result = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(strength: 0, cardio: 0, yoga: 0, days: 0, now: now),
            recommendation: nil, eligibleHistory: false))
        #expect(result.intent == .browse)
        #expect(result.mainRoute == .findExercises)
        #expect(result.alternateRoute == .browseRoutines)
        #expect(!result.message.lowercased().contains("0 sessions"))
    }

    @Test func revisionIsStableForSameInputsAndChangesForEachMaterialInput() {
        let now = date(2026, 12, 18, 9, 41)
        let snapshot = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 16.7,
                                              updatedAt: now.addingTimeInterval(-60))
        let base = input(now: now, history: makeHistory(now: now),
                         recommendation: recommendation(), weather: snapshot,
                         cachedAt: now.addingTimeInterval(-30))
        let first = HomeCoachPresentation.make(input: base)
        let second = HomeCoachPresentation.make(input: base)
        #expect(first.revision == second.revision)
        #expect(!first.revision.contains(String(Int(now.timeIntervalSince1970))))

        let changedWeather = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now), recommendation: recommendation(),
            weather: WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 18,
                                            updatedAt: now),
            cachedAt: now))
        #expect(first.revision != changedWeather.revision)

        let changedConsent = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now), recommendation: recommendation(),
            weather: snapshot, cachedAt: now, preference: false))
        #expect(first.revision != changedConsent.revision)

        let nilTemp = HomeCoachPresentation.make(input: input(
            now: now, history: makeHistory(now: now), recommendation: recommendation(),
            weather: WorkoutWeatherSnapshot(condition: .clear, updatedAt: now),
            cachedAt: now))
        #expect(first.revision != nilTemp.revision)
    }

    @Test func sundayToMondayAndDSTLeadToLocalWeekBoundaries() {
        let sunday = date(2026, 12, 20, 23, 30)
        let monday = date(2026, 12, 21, 0, 30)
        #expect(calendar.dateInterval(of: .weekOfYear, for: sunday)?.start
                != calendar.dateInterval(of: .weekOfYear, for: monday)?.start)
        let resultSunday = HomeCoachPresentation.make(input: input(
            now: sunday, history: makeHistory(now: sunday), recommendation: recommendation()))
        let resultMonday = HomeCoachPresentation.make(input: input(
            now: monday, history: makeHistory(now: monday), recommendation: recommendation()))
        #expect(resultSunday.dayKey != resultMonday.dayKey)
        #expect(resultSunday.revision != resultMonday.revision)

        let beforeDST = date(2026, 11, 1, 0, 30)
        let afterDST = date(2026, 11, 1, 3, 30)
        #expect(HomeCoachPresentation.make(input: input(
            now: beforeDST, history: makeHistory(now: beforeDST),
            recommendation: recommendation())).dayKey ==
                HomeCoachPresentation.make(input: input(
                    now: afterDST, history: makeHistory(now: afterDST),
                    recommendation: recommendation())).dayKey)
    }

    @Test func habitRequiresThreeDaysAndStrictMajority() {
        var history: [HomeActivityHistoryEntry] = []
        let now = date(2026, 12, 18, 9, 41)
        for offset in 1...3 {
            let day = calendar.date(byAdding: .day, value: -offset, to: now)!
            history.append(HomeActivityHistoryEntry(
                modality: .strength,
                date: calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)!,
                durationMinutes: 45))
        }
        let twoDays = WorkoutTimeHabit.make(from: Array(history.prefix(2)), now: now, calendar: calendar)
        #expect(twoDays.typicalTimeOfDay == nil)
        let threeDays = WorkoutTimeHabit.make(from: history, now: now, calendar: calendar)
        #expect(threeDays.typicalTimeOfDay == .morning)
        // Two morning and two evening entries is not a strict majority.
        let tie = Array(history.prefix(2)) + history.prefix(2).map {
            HomeActivityHistoryEntry(
                modality: $0.modality,
                date: calendar.date(bySettingHour: 19, minute: 0, second: 0, of: $0.date)!,
                durationMinutes: $0.durationMinutes)
        }
        let tied = WorkoutTimeHabit.make(from: tie, now: now, calendar: calendar)
        #expect(tied.typicalTimeOfDay == nil)
    }

    @Test func refreshKeyIncludesMaterialContextButNotLiveSeconds() {
        let now = date(2026, 12, 18, 9, 41)
        func context(_ mutate: (inout HomeCoachRefreshContext) -> Void) -> HomeCoachRefreshContext {
            var value = HomeCoachRefreshContext(
                localDayKey: "2026-12-18",
                timeBucket: WorkoutTimeOfDay(date: now, calendar: calendar),
                timeZoneIdentifier: calendar.timeZone.identifier,
                localeIdentifier: "en_US",
                unit: .pounds,
                ownerID: "owner",
                historyRevision: "h1",
                displayedTotals: "2 lifts",
                scheduleKey: "run@18:00#scheduled",
                sessionState: "none",
                selectedPlanID: "plan-1",
                excludedKeys: ["x"],
                weatherEligible: true,
                weatherCondition: "clear",
                displayedTemperature: 62,
                hazardReason: nil,
                consent: true)
            mutate(&value)
            return value
        }
        let base = context { _ in }
        var changed = base
        changed.weatherEligible = false
        #expect(base.cacheKey != changed.cacheKey)
        var changedTemp = base
        changedTemp.displayedTemperature = 63
        #expect(base.cacheKey != changedTemp.cacheKey)
        var nilTemp = base
        nilTemp.displayedTemperature = nil
        #expect(base.cacheKey != nilTemp.cacheKey)
        var changedLocale = base
        changedLocale.localeIdentifier = "de_DE"
        #expect(base.cacheKey != changedLocale.cacheKey)
        #expect(base.cacheKey == context { _ in }.cacheKey)
    }

    @Test func v3P88P89P90PreviewAndWeatherStatesAreExact() {
        // P88 clear weather: concrete 20-minute walk, exact preview route.
        let p88Rec = HomeRecommendationEngine.recommend(
            input: IphoneV3Fixtures.cardioGapInput(weather: IphoneV3Fixtures.clearWeather))
        let p88 = HomeCoachPresentation.make(input: IphoneV3Fixtures.presentationInput(
            recommendation: p88Rec,
            weather: IphoneV3Fixtures.clearWeather,
            cachedAt: IphoneV3Fixtures.now.addingTimeInterval(-60),
            weatherStatus: .available))
        #expect(p88.intent == .suggestion)
        #expect(p88.mainRoute == .recommendation(p88Rec))
        #expect(p88.preview?.route == p88.mainRoute)
        #expect(p88.preview?.id == p88Rec.id)
        #expect(p88.preview?.title == "Brisk outdoor walk")
        #expect(p88.preview?.summary == "20 min · Steady state · Moderate")
        #expect(p88.actionTitle == "Review walk")
        #expect(p88.weather?.conditionText == "Clear")
        #expect(p88.weather?.temperatureText == "62°F")
        #expect(p88.weatherStatus == .available)
        if case .cardio(let cardio)? = p88.preview?.detail {
            #expect(cardio.sport == .walk)
            #expect(!cardio.indoor)
            #expect(cardio.minutes == 20)
            #expect(cardio.mode == .steady)
            #expect(cardio.intensity == .moderate)
        } else {
            Issue.record("Expected structured cardio preview for P88")
        }

        // P91 Why exposes arithmetic, training days and observation time.
        let why = p88.whyDetails.joined(separator: "\n")
        #expect(why.contains("7 lifts on 5 days"))
        #expect(why.contains("130 of 150"))
        #expect(why.contains("9:38"))
        #expect(why.contains("Clear"))
        #expect(why.contains("62°F"))
        #expect(p88.preview?.evidence.contains(where: { $0.contains("130 of 150") }) == true)

        // P89 storms: indoor cycling, weather change explained, no outdoor CTA.
        let p89Rec = HomeRecommendationEngine.recommend(
            input: IphoneV3Fixtures.cardioGapInput(weather: IphoneV3Fixtures.stormWeather))
        let p89 = HomeCoachPresentation.make(input: IphoneV3Fixtures.presentationInput(
            recommendation: p89Rec,
            weather: IphoneV3Fixtures.stormWeather,
            cachedAt: IphoneV3Fixtures.now.addingTimeInterval(-60),
            weatherStatus: .available))
        #expect(p89.mainRoute == .recommendation(p89Rec))
        #expect(p89.preview?.route == p89.mainRoute)
        #expect(p89.preview?.title == "Indoor cycling")
        #expect(p89.actionTitle == "Review indoor cycle")
        #expect(p89.weather?.isUnsafe == true)
        #expect(p89.preview?.rationale.localizedCaseInsensitiveContains("thunderstorm") == true)
        #expect(p89.preview?.rationale.localizedCaseInsensitiveContains("outdoor") == true)
        if case .cardio(let cardio)? = p89.preview?.detail {
            #expect(cardio.sport == .cycle)
            #expect(cardio.indoor)
            #expect(cardio.minutes == 20)
        } else {
            Issue.record("Expected indoor cycling preview for P89")
        }

        // P90 weather off: history-based indoor option, setting state, no location data.
        let p90Rec = HomeRecommendationEngine.recommend(
            input: IphoneV3Fixtures.cardioGapInput(weather: nil))
        let p90 = HomeCoachPresentation.make(input: IphoneV3Fixtures.presentationInput(
            recommendation: p90Rec,
            weather: nil,
            cachedAt: nil,
            preference: false,
            authorized: false,
            weatherStatus: .disabled))
        #expect(p90.weatherStatus == .disabled)
        #expect(p90.weather == nil)
        #expect(p90.preview?.rationale.localizedCaseInsensitiveContains("history") == true)
        if case .cardio(let cardio)? = p90.preview?.detail {
            #expect(cardio.indoor)
            #expect(cardio.minutes == 20)
        } else {
            Issue.record("Expected history-based indoor preview for P90")
        }
        #expect(p90.whyDetails.contains(where: { $0.contains("Weather use is off") }))
        let p90Copy = (p90.preview?.rationale ?? "") + " " + p90.message
        #expect(!p90Copy.lowercased().contains("clear"))
        #expect(!p90Copy.contains("°"))
    }

    @Test func v3P92StrengthPreviewCarriesExactPlanAndPrescription() {
        let rec = HomeRecommendationEngine.recommend(input: IphoneV3Fixtures.latGapInput())
        let result = HomeCoachPresentation.make(input: IphoneV3Fixtures.presentationInput(
            recommendation: rec,
            weather: IphoneV3Fixtures.clearWeather,
            cachedAt: IphoneV3Fixtures.now.addingTimeInterval(-60),
            weatherStatus: .available))
        #expect(result.mainRoute == .recommendation(rec))
        #expect(result.preview?.route == result.mainRoute)
        #expect(result.preview?.title == "Barbell Row")
        #expect(result.preview?.summary == "3 sets × 8 reps · Lats · Barbell")
        #expect(result.actionTitle == "Review workout")
        if case .strength(let strength)? = result.preview?.detail,
           case .strength(let routine) = rec.choice {
            #expect(strength.planID == routine.plan.id)
            #expect(strength.exerciseCount == 1)
            #expect(strength.totalSets == 3)
            #expect(strength.reps == 8)
            #expect(strength.targetMuscleGroups == [.lats])
        } else {
            Issue.record("Expected structured strength preview for P92")
        }
    }

    @Test func v3P93AchievedGoalsOfferWeeklyReviewNotAnotherLift() {
        let rec = HomeRecommendationEngine.recommend(input: IphoneV3Fixtures.goalsMetInput())
        let metHistory = HomeWeeklyCoachHistory(
            thisWeek: .init(strengthSessions: 7, cardioSessions: 0, yogaSessions: 0,
                            trainingDays: 5, cardioMinutes: 150, yogaMinutes: 0),
            lastWeek: .init(),
            weekKey: "2026-12-14")
        let result = HomeCoachPresentation.make(input: IphoneV3Fixtures.presentationInput(
            recommendation: rec,
            weather: IphoneV3Fixtures.clearWeather,
            cachedAt: IphoneV3Fixtures.now.addingTimeInterval(-60),
            weatherStatus: .available,
            weeklyHistory: metHistory))
        #expect(result.mainRoute == .viewThisWeek)
        #expect(result.actionTitle == "View this week")
        #expect(result.alternateRoute == nil)
        #expect(result.preview?.route == .viewThisWeek)
        #expect(result.preview?.actionTitle == "View this week")
        if case .goalAchieved(let achieved)? = result.preview?.detail {
            #expect(achieved.lifts == 7)
            #expect(achieved.trainingDays == 5)
            #expect(achieved.cardioMinutes == 150)
            #expect(achieved.cardioTargetMinutes == 150)
        } else {
            Issue.record("Expected structured achieved totals for P93")
        }
        let copy = (result.preview?.title ?? "") + " " + result.message
        #expect(!copy.lowercased().contains("try a lift"))
        #expect(!copy.lowercased().contains("another lift"))
    }
}

private extension HomeCoachPresentationInput {
    func replacingIndoorAlternative(_ alternative: HomeRecommendation) -> HomeCoachPresentationInput {
        HomeCoachPresentationInput(
            now: now, calendar: calendar, isHydrating: isHydrating,
            activeSession: activeSession, scheduledItems: scheduledItems,
            indoorAlternative: alternative, justSavedWorkoutID: justSavedWorkoutID,
            hasEligibleCompletedHistory: hasEligibleCompletedHistory,
            hasEligiblePlan: hasEligiblePlan, weeklyHistory: weeklyHistory,
            recommendation: recommendation, weather: weather,
            weatherCachedAt: weatherCachedAt,
            weatherPreferenceEnabled: weatherPreferenceEnabled,
            weatherAuthorized: weatherAuthorized, unit: unit,
            historyRevision: historyRevision, sessionStateKey: sessionStateKey,
            selectedPlanID: selectedPlanID, excludedKeys: excludedKeys)
    }
}
