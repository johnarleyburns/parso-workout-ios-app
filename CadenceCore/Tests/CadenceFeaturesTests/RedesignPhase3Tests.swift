import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Phase 3 of the iPhone/iPad redesign (SPEC §4.1–§4.7): presentation logic for
/// Today, This week, Why this workout, Strength start, and History. Rendered
/// layout is verified on device; these cover the small pure decisions behind
/// those screens.
struct RedesignPhase3Tests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 2
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      _ hour: Int = 9, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    private func recommendation() -> HomeRecommendation {
        HomeRecommendation(
            id: "cardio.run.outdoor",
            choice: .cardio(type: .run, indoor: false),
            title: "Easy run",
            reason: "Back and chest are due.",
            symbol: "figure.run",
            durationMinutes: 30,
            isOutdoor: false,
            timeOfDay: .morning,
            createdAt: date(2026, 12, 20))
    }

    private func presentation(_ recommendation: HomeRecommendation?)
        -> HomeCoachPresentation {
        let now = date(2026, 12, 20)
        let history = HomeWeeklyCoachHistory(
            thisWeek: .init(strengthSessions: 2, trainingDays: 2),
            lastWeek: .init(),
            weekKey: "2026-12-14")
        let input = HomeCoachPresentationInput(
            now: now,
            calendar: calendar,
            isHydrating: false,
            activeSession: nil,
            scheduledItems: [],
            indoorAlternative: nil,
            justSavedWorkoutID: nil,
            hasEligibleCompletedHistory: true,
            hasEligiblePlan: true,
            weeklyHistory: history,
            recommendation: recommendation,
            weather: nil,
            weatherCachedAt: nil,
            weatherPreferenceEnabled: false,
            weatherAuthorized: false,
            unit: .kilograms,
            historyRevision: "phase-3-test",
            sessionStateKey: "none",
            selectedPlanID: nil,
            excludedKeys: [])
        return HomeCoachPresentation.make(input: input)
    }

    // MARK: Today hero

    @Test func todayHeroUsesUpNextPreviewAndStartForARecognizedRecommendation() {
        let hero = RedesignTodayHeroPresenter.make(
            presentation: presentation(recommendation()),
            coachSaysEnabled: true)
        #expect(!hero.eyebrow.isEmpty)
        #expect(hero.title == "Easy run")
        #expect(hero.detail == "30 min")
        #expect(hero.rationale == "Back and chest are due.")
        #expect(hero.showsWhy)
        #expect(hero.actionTitle == "Start")
        #expect(hero.showsAction)
    }

    @Test func todayHeroHidesTheCoachLineAndWhyWhenCoachSaysIsOff() {
        let hero = RedesignTodayHeroPresenter.make(
            presentation: presentation(recommendation()),
            coachSaysEnabled: false)
        #expect(hero.title == "Easy run")
        #expect(hero.rationale == nil)
        #expect(!hero.showsWhy)
        #expect(hero.actionTitle == "Start")
        #expect(hero.showsAction)
    }

    // MARK: This week rings + muscle balance

    @Test func thisWeekRingsUseStrengthSetsCardioMinutesAndYogaMinutes() {
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: [.lats: 0, .chest: 12],
            tracked: [.lats, .chest])
        let week = RedesignWeekPresenter.make(
            strength: .init(completed: 12, target: 16,
                            displayText: "12/16 sets", normalized: 0.75),
            cardio: .init(completed: 45, target: 150,
                          displayText: "45/150 min", normalized: 0.30),
            yoga: .init(completed: 20, target: 150,
                        displayText: "20/150 min", normalized: 0.13),
            rows: rows,
            setsPerMuscleGoal: 12)
        #expect(week.display.strengthRing.valueText == "12/16 sets")
        #expect(week.display.cardioRing.valueText == "45/150 min")
        #expect(week.display.yogaRing.valueText == "20/150 min")
        #expect(week.legendRows.map(\.kind) == [.strength, .cardio, .yoga])
        #expect(week.legendRows.map(\.unitText) == ["sets", "min", "min"])
        #expect(week.muscleBalanceText?.contains("is behind") == true)
    }

    @Test func thisWeekMuscleBalanceIsSilentWhenEveryTrackedGroupIsAtTarget() {
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: [.lats: 12, .chest: 14],
            tracked: [.lats, .chest])
        let week = RedesignWeekPresenter.make(
            strength: .init(completed: 26, target: 24,
                            displayText: "26/24 sets", normalized: 1),
            cardio: .init(completed: 150, target: 150,
                          displayText: "150/150 min", normalized: 1),
            yoga: .init(completed: 150, target: 150,
                        displayText: "150/150 min", normalized: 1),
            rows: rows,
            setsPerMuscleGoal: 12)
        #expect(week.muscleBalanceText == nil)
    }

    // MARK: Why this workout

    @Test func whyPresentationKeepsAtMostThreeLinesAndResolvesSources() {
        let why = RedesignWhyPresenter.make(
            presentation: presentation(recommendation()),
            rationale: nil,
            workoutTitle: "Easy run")
        #expect(why.title == "Easy run")
        #expect(!why.lines.isEmpty)
        #expect(why.lines.count <= 3)
        #expect(why.lines.allSatisfy {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        })
        #expect(!why.citationIDs.isEmpty)
        #expect(why.citationIDs.allSatisfy {
            CitationRegistry.citation(forId: $0) != nil
        })
        #expect(why.actionTitle == "Start")
    }

    @Test func whyPresentationLeadsWithAnExistingSuggestedWorkoutRationale() {
        let rationale = SuggestedWorkoutRationale(
            whyWorkout: "Built for your current training gaps.",
            exercises: [])
        let why = RedesignWhyPresenter.make(
            presentation: presentation(recommendation()),
            rationale: rationale,
            workoutTitle: nil)
        #expect(why.lines.first == "Built for your current training gaps.")
        #expect(why.lines.count <= 3)
        #expect(why.title == "Easy run")
    }

    // MARK: Strength start

    @Test func strengthStartBuildsASingleExercisePlanAndPicksAHeroName() {
        let plan = RedesignStrengthStartPresenter.singleExercisePlan(
            name: "Bench Press", sets: 3, reps: 8)
        #expect(plan.movementNames == ["Bench Press"])
        #expect(plan.items.first?.targetSets == 3)
        #expect(plan.items.first?.reps == 8)
        #expect(plan.name == "Bench Press")

        let suggested = EditablePlan(
            title: "Suggested",
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [
                EditableExercise(name: "Goblet Squat", sets: [], notes: "")
            ])
        #expect(RedesignStrengthStartPresenter.suggestedExerciseName(
            plan: suggested,
            preview: presentation(recommendation()).preview,
            fallbackNames: ["Fallback"]) == "Goblet Squat")
        #expect(RedesignStrengthStartPresenter.suggestedExerciseName(
            plan: nil,
            preview: presentation(recommendation()).preview,
            fallbackNames: ["Fallback"]) == "Fallback")
    }

    // MARK: History

    @Test func historyRowsKeepTheWorkoutTitleDateAndActivityKind() {
        let strength = TodayActivityPresenter.Entry(
            id: UUID(), kind: .strength, title: "Upper Strength",
            detail: "Bench Press", value: "9 sets · 34m",
            occurredAt: date(2026, 12, 18, 18), sourceId: UUID())
        let cardio = TodayActivityPresenter.Entry(
            id: UUID(), kind: .cardio, title: "Easy run",
            detail: nil, value: "30m",
            occurredAt: date(2026, 12, 17, 8), sourceId: UUID())
        let rows = RedesignHistoryPresenter.rows(from: [strength, cardio])
        #expect(rows.map(\.title) == ["Upper Strength", "Easy run"])
        #expect(rows.map(\.isStrength) == [true, false])
        #expect(rows.allSatisfy { !$0.dateLabel.isEmpty })
        #expect(rows[0].id == strength.id)
    }
}
