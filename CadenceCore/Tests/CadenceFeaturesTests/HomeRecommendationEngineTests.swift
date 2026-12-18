import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

/// Deterministic RNG for the headless recommendation tests.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

private struct ConstantGenerator: RandomNumberGenerator {
    let value: UInt64
    mutating func next() -> UInt64 { value }
}

private struct MockWeatherProvider: WorkoutWeatherProviding {
    let snapshot: WorkoutWeatherSnapshot?
    func currentWeather() async -> WorkoutWeatherSnapshot? { snapshot }
}

struct HomeRecommendationEngineTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }

    private func date(hour: Int, day: Int = 14) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private let clearCoolMorning = WorkoutWeatherSnapshot(
        condition: .clear,
        temperatureCelsius: 12,
        feelsLikeCelsius: 11,
        precipitationChance: 0.05,
        windSpeedKph: 8,
        updatedAt: Date(timeIntervalSince1970: 1_797_000_000))

    private let rainyMorning = WorkoutWeatherSnapshot(
        condition: .rain,
        temperatureCelsius: 10,
        feelsLikeCelsius: 8,
        precipitationChance: 0.9,
        windSpeedKph: 18,
        updatedAt: Date(timeIntervalSince1970: 1_797_000_000))

    private let stormMorning = WorkoutWeatherSnapshot(
        condition: .thunderstorms,
        temperatureCelsius: 18,
        feelsLikeCelsius: 18,
        precipitationChance: 0.8,
        windSpeedKph: 32,
        updatedAt: Date(timeIntervalSince1970: 1_797_000_000))

    private func balancedSets(except exceptions: [MuscleGroup: Double] = [:]) -> [MuscleGroup: Double] {
        var sets: [MuscleGroup: Double] = [:]
        for group in MuscleGroup.allCases { sets[group] = 12 }
        for (group, value) in exceptions { sets[group] = value }
        return sets
    }

    @Test func largestWeeklyMuscleDeficitSelectsAFullStrengthRoutine() {
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 1, .lats: 6]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 150,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 8),
            calendar: calendar)
        var rng = SeededGenerator(seed: 1)
        let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
        guard case .strength(let routine) = recommendation.choice else {
            Issue.record("Expected a strength recommendation, got \(recommendation.choice)")
            return
        }
        #expect(routine.exerciseCount >= 4)
        #expect(routine.exerciseCount <= suggestedWorkoutMaximumExercises)
        #expect(!routine.exerciseSummary.isEmpty)
        #expect(routine.plan.source == .coachSuggested)
        #expect(routine.plan.items.allSatisfy { $0.targetSets != nil })
        #expect(recommendation.title == routine.title)
        #expect(recommendation.sets == routine.plannedSetTotal)
        #expect(recommendation.reason.localizedCaseInsensitiveContains("chest"))
    }

    @Test func largerCardioDeficitSelectsAContextAwareCardioWorkout() {
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 0,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 8),
            calendar: calendar)
        var rng = SeededGenerator(seed: 2)
        let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
        guard case .cardio(let type, _) = recommendation.choice else {
            Issue.record("Expected a cardio recommendation, got \(recommendation.choice)")
            return
        }
        #expect(type != .hiit)
        #expect(type != .other)
        #expect((recommendation.durationMinutes ?? 0) >= 15)
        #expect(recommendation.isOutdoor)
        #expect(recommendation.title.localizedCaseInsensitiveContains("morning"))
        #expect(recommendation.reason.localizedCaseInsensitiveContains("cardio"))
    }

    @Test func rainAndStormsNeverRecommendOutdoorExercise() async {
        let providers = [MockWeatherProvider(snapshot: rainyMorning),
                         MockWeatherProvider(snapshot: stormMorning)]
        for provider in providers {
            let weather = await provider.currentWeather()
            let input = HomeRecommendationInput(
                weeklySetsByMuscle: balancedSets(),
                trackedMuscles: MuscleGroup.defaultTracked,
                weeklySetsGoal: 12,
                cardioMinutes: 0,
                cardioTargetMinutes: 150,
                weather: weather,
                now: date(hour: 8),
                calendar: calendar)
            for seed in UInt64(1)...12 {
                var rng = SeededGenerator(seed: seed)
                let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
                #expect(!recommendation.isOutdoor,
                        "Outdoor pick leaked through unsafe weather: \(recommendation.title)")
                if case .cardio(_, let indoor) = recommendation.choice {
                    #expect(indoor)
                }
                #expect(recommendation.contextNote?.localizedCaseInsensitiveContains("indoor") == true
                        || recommendation.reason.localizedCaseInsensitiveContains("indoor"))
            }
        }
    }

    @Test func clearWeatherCanRecommendOutdoorButNightDoesNot() {
        let daytime = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 0,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 9),
            calendar: calendar)
        var dayRng = ConstantGenerator(value: 0)
        let dayPick = HomeRecommendationEngine.recommend(input: daytime, using: &dayRng)
        #expect(dayPick.isOutdoor)

        let night = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 0,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 23),
            calendar: calendar)
        for seed in UInt64(1)...12 {
            var rng = SeededGenerator(seed: seed)
            let pick = HomeRecommendationEngine.recommend(input: night, using: &rng)
            #expect(!pick.isOutdoor)
        }
    }

    @Test func historyTypicalTimeIsDetectedAndTailorsTheRecommendation() {
        let morningEntries = (1...6).map { offset in
            HomeActivityHistoryEntry(
                modality: .strength,
                date: date(hour: 7, day: 14 - offset),
                durationMinutes: 45)
        }
        let habit = WorkoutTimeHabit.make(from: morningEntries, now: date(hour: 8), calendar: calendar)
        #expect(habit.typicalTimeOfDay == .morning)
        #expect(habit.typicalModality == .strength)
        #expect(habit.sampleCount == 6)
        #expect(habit.count(for: .morning) == 6)

        // Equal deficits; rainy morning removes outdoor cardio. The user's
        // morning-strength habit should keep the indoor-compatible strength
        // suggestion ahead of indoor cardio.
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 6]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 75,
            cardioTargetMinutes: 150,
            history: morningEntries,
            weather: rainyMorning,
            now: date(hour: 8),
            calendar: calendar)
        var rng = ConstantGenerator(value: 0)
        let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
        #expect(recommendation.modality == .strength)
        #expect(recommendation.contextNote?.localizedCaseInsensitiveContains("morning") == true
                || recommendation.contextNote?.localizedCaseInsensitiveContains("routine") == true)
    }

    @Test func recentRecommendationsAreExcludedSoTheSameFewDoNotRepeat() {
        let baseInput = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 2, .lats: 2, .quadriceps: 2]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 20,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 10),
            calendar: calendar)
        var recent: [String] = []
        var rng = SeededGenerator(seed: 9)
        var shown: [String] = []
        for _ in 0..<8 {
            let input = HomeRecommendationInput(
                weeklySetsByMuscle: baseInput.weeklySetsByMuscle,
                trackedMuscles: baseInput.trackedMuscles,
                weeklySetsGoal: baseInput.weeklySetsGoal,
                cardioMinutes: baseInput.cardioMinutes,
                cardioTargetMinutes: baseInput.cardioTargetMinutes,
                weather: baseInput.weather,
                now: baseInput.now,
                calendar: baseInput.calendar,
                recentRecommendationIDs: recent)
            let pick = HomeRecommendationEngine.recommend(input: input, using: &rng)
            if recent.count >= 4 {
                #expect(!recent.prefix(4).contains(pick.id))
            }
            #expect(!shown.contains(pick.id))
            shown.append(pick.id)
            recent.insert(pick.id, at: 0)
        }
        #expect(Set(shown).count == shown.count)
        #expect(Set(shown).count >= 6)
    }

    @Test func injectedRandomnessChangesSelectionWithinTheTopBand() {
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 0]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 150,
            cardioTargetMinutes: 150,
            now: date(hour: 8),
            calendar: calendar)
        var low = ConstantGenerator(value: 0)
        var high = ConstantGenerator(value: UInt64.max)
        let first = HomeRecommendationEngine.recommend(input: input, using: &low)
        let last = HomeRecommendationEngine.recommend(input: input, using: &high)
        guard case .strength(let firstRoutine) = first.choice,
              case .strength(let lastRoutine) = last.choice else {
            Issue.record("Expected full strength routines, got \(first.choice) and \(last.choice)")
            return
        }
        #expect(firstRoutine.exerciseCount <= suggestedWorkoutMaximumExercises)
        #expect(lastRoutine.exerciseCount <= suggestedWorkoutMaximumExercises)
        #expect(first.id != last.id,
                "Injected RNG should vary selection among equally scored strength routines")
    }

    @Test func surpriseRollCanPromoteAFreshSecondTierCandidate() {
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 0, .lats: 5]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 150,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 8),
            calendar: calendar)
        var low = ConstantGenerator(value: 0)
        var high = ConstantGenerator(value: UInt64.max)
        let topBand = HomeRecommendationEngine.recommend(input: input, using: &low)
        let surprise = HomeRecommendationEngine.recommend(input: input, using: &high)
        #expect(topBand.id != surprise.id)
        #expect(surprise.modality == .strength)
        if case .strength(let routine) = surprise.choice {
            #expect(routine.exerciseCount <= suggestedWorkoutMaximumExercises)
        } else {
            Issue.record("Expected a strength routine")
        }
    }

    @Test func scheduledStrengthTodayPrefersAnotherModality() {
        let scheduled = HomeScheduledActivity(
            title: "Push Day",
            modality: .strength,
            scheduledDate: date(hour: 18))
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 1]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 120,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 8),
            calendar: calendar,
            scheduledToday: [scheduled])
        for seed in UInt64(1)...12 {
            var rng = SeededGenerator(seed: seed)
            let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
            #expect(recommendation.modality != .strength,
                    "A scheduled Lift today should not recommend another Lift")
            #expect(recommendation.contextNote?.contains("Push Day") == true)
        }
    }

    @Test func scheduledCardioTodayPrefersStrengthRoutine() {
        let scheduled = HomeScheduledActivity(
            title: "Morning Run",
            modality: .cardio,
            scheduledDate: date(hour: 7))
        let input = HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(except: [.chest: 8]),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 0,
            cardioTargetMinutes: 150,
            weather: clearCoolMorning,
            now: date(hour: 8),
            calendar: calendar,
            scheduledToday: [scheduled])
        var rng = ConstantGenerator(value: 0)
        let recommendation = HomeRecommendationEngine.recommend(input: input, using: &rng)
        #expect(recommendation.modality == .strength)
        #expect(recommendation.contextNote?.contains("Morning Run") == true)
    }

    @Test func weatherSnapshotDescribesOutdoorSafetyAndCoolCrispConditions() {
        #expect(clearCoolMorning.isOutdoorFriendly)
        #expect(!clearCoolMorning.isOutdoorUnsafe)
        #expect(clearCoolMorning.temperatureFeel == "cool crisp")
        #expect(clearCoolMorning.coachFact.localizedCaseInsensitiveContains("cool crisp"))
        #expect(rainyMorning.isOutdoorUnsafe)
        #expect(rainyMorning.coachFact.localizedCaseInsensitiveContains("rain"))
        #expect(stormMorning.isOutdoorUnsafe)
        #expect(stormMorning.coachFact.localizedCaseInsensitiveContains("storm"))

        let hot = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 38, feelsLikeCelsius: 41)
        #expect(hot.isOutdoorUnsafe)
        let freezing = WorkoutWeatherSnapshot(condition: .cloudy, temperatureCelsius: -5, feelsLikeCelsius: -10)
        #expect(freezing.isOutdoorUnsafe)
    }

    @Test func recentStoreDeduplicatesPrunesAndPreservesOrder() {
        let suite = "HomeRecommendationEngineTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = date(hour: 9)
        let stale = now.addingTimeInterval(-40 * 24 * 60 * 60)
        HomeRecommendationHistoryStore.record(id: "old", defaults: defaults, now: stale)
        HomeRecommendationHistoryStore.record(id: "a", defaults: defaults, now: now.addingTimeInterval(-100))
        HomeRecommendationHistoryStore.record(id: "b", defaults: defaults, now: now.addingTimeInterval(-50))
        HomeRecommendationHistoryStore.record(id: "a", defaults: defaults, now: now)
        let ids = HomeRecommendationHistoryStore.recentIDs(defaults: defaults, now: now)
        #expect(!ids.contains("old"))
        #expect(ids == ["a", "b"])
    }

    @Test func coachSaysMomentFactsUseTimeWeatherAndRecommendationAndStayGrounded() {
        let recommendation = HomeRecommendation(
            id: "cardio.run.outdoor.morning",
            choice: .cardio(type: .run, indoor: false),
            title: "Morning Run",
            reason: "Cardio is 150 minutes short of this week's target.",
            contextNote: "Cool crisp and clear — good for outdoors.",
            symbol: "figure.run",
            durationMinutes: 30,
            sets: nil,
            isOutdoor: true,
            timeOfDay: .morning,
            weather: clearCoolMorning,
            createdAt: date(hour: 8))
        let moment = HomeCoachMoment(
            currentTimeOfDay: .morning,
            typicalTimeOfDay: .morning,
            typicalWorkoutCount: 5,
            weather: clearCoolMorning,
            recommendation: recommendation)
        let history = HomeWeeklyCoachHistory(
            thisWeek: .init(strengthSessions: 1, cardioSessions: 1, yogaSessions: 0,
                           trainingDays: 2, cardioMinutes: 20, yogaMinutes: 0),
            lastWeek: .init(),
            weekKey: "2026-12-07",
            moment: moment)
        let facts = history.coachFacts.joined(separator: "\n")
        #expect(facts.localizedCaseInsensitiveContains("morning"))
        #expect(facts.localizedCaseInsensitiveContains("cool crisp"))
        #expect(facts.localizedCaseInsensitiveContains("Morning Run"))
        #expect(facts.localizedCaseInsensitiveContains("5"))
        let fallback = moment.fallbackSentence
        #expect(history.fallbackText.localizedCaseInsensitiveContains("cool crisp")
                || history.fallbackText.localizedCaseInsensitiveContains("cool and crisp"))
        #expect(history.refreshKey.localizedCaseInsensitiveContains("morning"))
        #expect(fallback?.localizedCaseInsensitiveContains("cool") == true)
        #expect(fallback?.localizedCaseInsensitiveContains("crisp") == true)
        let morningOccurrences = fallback?.lowercased()
            .components(separatedBy: "morning").count ?? 0
        #expect(morningOccurrences - 1 == 1,
                "Fallback should not repeat the time word: \(fallback ?? "")")

        let context = CoachSaysContext(surface: .homeHistory, facts: history.coachFacts,
                                       refreshKey: history.refreshKey)
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("cool crisp"))
        #expect(prompt.contains("time of day"))
        #expect(CoachSaysComposer.isSpecific(
            "A cool crisp morning jog fits well — your next workout is Morning Run.",
            facts: history.coachFacts,
            surface: .homeHistory))
        #expect(!CoachSaysComposer.isSpecific(
            "Morning is cool and crisp; a morning run fits your morning routine.",
            facts: history.coachFacts,
            surface: .homeHistory))
    }
}
