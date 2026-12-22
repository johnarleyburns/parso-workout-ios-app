import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Phase 7 of the iPhone/iPad redesign (SPEC §9 corrections + §4.4, §4.6, §4.13):
/// routine-first Strength start, the workout ending after the last planned set,
/// Minimize living in Options, and always-present exercise photos.
struct RedesignPhase7Tests {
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

    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func presentation(_ recommendation: HomeRecommendation?,
                              scheduled: [HomeTodayScheduledItem] = [])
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
            scheduledItems: scheduled,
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
            historyRevision: "phase-7-test",
            sessionStateKey: "none",
            selectedPlanID: nil,
            excludedKeys: [])
        return HomeCoachPresentation.make(input: input)
    }

    private func strengthRecommendation() -> HomeRecommendation {
        let items = ["Bench Press", "Overhead Press", "Barbell Row"].enumerated().map { index, name in
            PlanItem(id: index, movement: name, reps: 8, targetSets: 3)
        }
        let plan = WorkoutPlan(
            id: "phase7.upper", name: "Upper Strength", source: .coachSuggested,
            scheme: .strength, items: items, flexibleScheme: false)
        let routine = HomeStrengthRoutine(plan: plan, plannedSetTotal: 9, style: .fitness)
        return HomeRecommendation(
            id: "phase7.strength.upper",
            choice: .strength(routine: routine),
            title: "Upper Strength",
            reason: "Back and chest are due.",
            symbol: "dumbbell.fill",
            durationMinutes: 35,
            sets: 9,
            isOutdoor: false,
            timeOfDay: .morning,
            createdAt: date(2026, 12, 20))
    }

    private func cardioRecommendation() -> HomeRecommendation {
        HomeRecommendation(
            id: "phase7.cardio.easy",
            choice: .cardio(type: .run, indoor: false),
            title: "Easy run",
            reason: "Light day after lifting.",
            symbol: "figure.run",
            durationMinutes: 30,
            isOutdoor: false,
            timeOfDay: .morning,
            createdAt: date(2026, 12, 20))
    }

    // MARK: Strength start (SPEC §4.4 / §9.1)

    @Test func strengthStartLaunchesTheFullMultiExerciseTodayWorkout() throws {
        let hero = try #require(RedesignStrengthStartPresenter.todayWorkout(
            presentation: presentation(strengthRecommendation()),
            scheduledStrength: nil,
            unit: .kilograms,
            warmupMinutes: 5,
            cooldownMinutes: 0))
        #expect(hero.title == "Upper Strength")
        #expect(hero.detail == "3 exercises · 9 sets")
        #expect(hero.plan.exercises.count == 3)
        #expect(hero.plan.exercises.map(\.name) == ["Bench Press", "Overhead Press", "Barbell Row"])
        #expect(hero.plan.exercises.reduce(0) { $0 + $1.sets.count } == 9)
        #expect(hero.scheduledRecordID == nil)
    }

    @Test func scheduledTodayHeroStillOffersStart() {
        let item = HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "occ.phase7.cardio",
            title: "Upper Strength",
            scheduledDate: date(2026, 12, 20, 17),
            durationMinutes: 35, isRepeating: false, modality: .strength)
        let hero = RedesignTodayHeroPresenter.make(
            presentation: presentation(nil, scheduled: [item]),
            coachSaysEnabled: true)
        #expect(hero.actionTitle == "Start")
        #expect(hero.showsAction)
    }

    @Test func strengthStartHidesTodayHeroWhenTodayIsNotAStrengthWorkout() {
        #expect(RedesignStrengthStartPresenter.todayWorkout(
            presentation: presentation(cardioRecommendation()),
            scheduledStrength: nil,
            unit: .kilograms,
            warmupMinutes: 5,
            cooldownMinutes: 0) == nil)
    }

    @Test func strengthStartUsesTheScheduledStrengthWorkoutToday() throws {
        let recordID = UUID()
        let scheduledPlan = EditablePlan(
            title: "Upper Strength",
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [
                EditableExercise(name: "Bench Press",
                                 sets: [EditableSet(targetReps: 8, targetWeight: 60),
                                        EditableSet(targetReps: 8, targetWeight: 60)],
                                 notes: ""),
                EditableExercise(name: "Overhead Press",
                                 sets: [EditableSet(targetReps: 8, targetWeight: 40),
                                        EditableSet(targetReps: 8, targetWeight: 40)],
                                 notes: "")
            ])
        let scheduledItem = HomeTodayScheduledItem(
            recordID: recordID, occurrenceID: "occ.phase7.strength",
            title: "Upper Strength", scheduledDate: date(2026, 12, 20, 17),
            durationMinutes: 35, isRepeating: false, modality: .strength)
        let hero = try #require(RedesignStrengthStartPresenter.todayWorkout(
            presentation: presentation(nil, scheduled: [scheduledItem]),
            scheduledStrength: StrengthStartScheduledWorkout(
                recordID: recordID, occurrenceDayKey: "2026-12-20",
                title: "Upper Strength", plan: scheduledPlan),
            unit: .kilograms,
            warmupMinutes: 5,
            cooldownMinutes: 0))
        #expect(hero.title == "Upper Strength")
        #expect(hero.detail == "2 exercises · 4 sets")
        #expect(hero.plan.exercises.count == 2)
        #expect(hero.scheduledRecordID == recordID)
        #expect(hero.occurrenceDayKey == "2026-12-20")
    }

    @Test func strengthStartNeverBuildsASingleExerciseSession() throws {
        let view = try source("Cadence/Cadence/Features/Train/StrengthStartView.swift")
        #expect(!view.contains("singleExercisePlan"))
        #expect(!view.contains("startSingle"))
        #expect(!view.contains("Start with"))
        #expect(view.contains("TODAY’S WORKOUT"))
        #expect(view.contains("Strength routines"))
        #expect(view.contains("Empty workout"))
        #expect(view.contains("Repeat last workout"))
        #expect(view.contains("Search exercises"))
        #expect(view.contains("WorkoutPlanEditor("))
        #expect(!view.contains("ExercisePickerView(action: .use"))

        let session = try source("Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift")
        #expect(session.contains("presentStrengthAdd(fromPlan: false)"))
    }

    // MARK: Sets end after the last planned set (SPEC §4.6 / §9.2)

    private func context(id: UUID, name: String,
                         pending: [SessionRenderModel.PendingSetDisplay] = [],
                         sets: Int = 0) -> SessionRenderModel.ExerciseContext {
        let done = (0..<sets).map { index in
            SessionRenderModel.SetDisplay(
                setID: UUID(), weight: 80, reps: 8, rpe: nil, isWarmup: false,
                kind: .working, usesBodyweight: false, isOwnerSet: true,
                performedBy: nil, isAllTimePR: false)
        }
        return SessionRenderModel.ExerciseContext(
            exerciseID: id, name: name, sets: done,
            pendingCount: pending.count, pendingReps: pending.map(\.targetReps),
            performerContexts: [], pendingSets: pending,
            hasPlannedWork: true)
    }

    private func pending(index: Int) -> SessionRenderModel.PendingSetDisplay {
        SessionRenderModel.PendingSetDisplay(
            performerID: nil, performerName: "Me", setIndex: index,
            targetReps: 8, targetWeightKg: 80, kind: .working)
    }

    @Test func restPrimaryActionIsFinishAfterTheLastPlannedSetOfTheLastExercise() {
        let bench = UUID()
        let contexts = [context(id: bench, name: "Bench Press", sets: 3)]
        #expect(StrengthSetFlowRouter.nextPlannedSet(contexts: contexts) == nil)
        #expect(StrengthSetFlowRouter.restPrimaryAction(contexts: contexts) == .finish)
    }

    @Test func finalPlannedWorkingSetIsDetectedBeforeLogging() {
        let bench = UUID()
        #expect(StrengthSetFlowRouter.isFinalPlannedWorkingSet(
            contexts: [context(id: bench, name: "Bench Press",
                               pending: [pending(index: 2)], sets: 2)],
            performerID: nil, kind: .working))
        #expect(!StrengthSetFlowRouter.isFinalPlannedWorkingSet(
            contexts: [context(id: bench, name: "Bench Press",
                               pending: [pending(index: 1), pending(index: 2)], sets: 1)],
            performerID: nil, kind: .working))
        #expect(!StrengthSetFlowRouter.isFinalPlannedWorkingSet(
            contexts: [context(id: bench, name: "Bench Press",
                               pending: [pending(index: 2)], sets: 2)],
            performerID: nil, kind: .warmup))
    }

    @Test func restPrimaryActionStartsTheNextPlannedSetWhileWorkRemains() {
        let bench = UUID()
        let row = UUID()
        let contexts = [
            context(id: bench, name: "Bench Press", sets: 1),
            context(id: row, name: "Barbell Row", pending: [pending(index: 1), pending(index: 2)])
        ]
        let next = StrengthSetFlowRouter.nextPlannedSet(contexts: contexts)
        #expect(next?.exerciseID == row)
        #expect(next?.setNumber == 1)
        #expect(StrengthSetFlowRouter.restPrimaryAction(contexts: contexts)
            == .startSet(number: 1))
    }

    // MARK: Collapse chevron removed, Minimize in Options (SPEC §4.6 / §9.3)

    @Test func minimizeLivesInTheOptionsSheetAndNotTheTopBar() throws {
        let flow = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        #expect(!flow.contains("onMinimize"))
        #expect(!flow.contains("label: \"Minimize workout\""))

        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(!layout.contains("onMinimize"))
        #expect(!layout.contains("onMinimize:"))

        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(!actions.contains("session.minimize"))
        #expect(!actions.contains("active.minimize()"))

        let options = try source("Cadence/Cadence/Features/Train/StrengthOptionsSheet.swift")
        #expect(options.contains("case minimizeWorkout"))
        #expect(options.contains("Minimize workout"))
        #expect(options.contains("strength.options.minimize"))

        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        #expect(sheets.contains("case .minimizeWorkout:"))
        #expect(sheets.contains("active.minimize()"))
    }

    // MARK: Large two-frame set card (SPEC §4.6 / §9.4)

    @Test func setCardUsesTheTwoFramePhotoBandInsteadOfATinyThumbnail() throws {
        let flow = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        let cardStart = try #require(flow.range(of: "struct StrengthSetCardSurface"))
        let restStart = try #require(flow.range(of: "struct StrengthRestSurface"))
        let card = String(flow[cardStart.lowerBound..<restStart.lowerBound])
        #expect(card.contains("ExercisePhotoRow("))
        #expect(card.contains("StrengthSetCardLayoutPolicy.resolvedBandHeight("))
        #expect(!card.contains("ExerciseThumbnail("))
        #expect(!card.contains("compact: true"))
        #expect(flow.contains("StrengthRestSurface"))
        #expect(flow.contains("customSize: CGFloat(StrengthSetCardLayoutPolicy.restImageSize)"))

        let photo = try source("Cadence/Cadence/Features/Train/ExercisePhotoRow.swift")
        #expect(photo.contains("fixedHeight"))
        #expect(photo.contains("noPhotoFrame"))
    }

    @Test func setCardBandNeverShrinksBelowOneHundredTenPoints() {
        #expect(StrengthSetCardLayoutPolicy.bandHeight >= 110)
        #expect(StrengthSetCardLayoutPolicy.bandHeight <= 130)
        #expect(StrengthSetCardLayoutPolicy.resolvedBandHeight(isCompactHeight: true)
            == StrengthSetCardLayoutPolicy.minimumBandHeight)
        #expect(StrengthSetCardLayoutPolicy.minimumBandHeight >= 110)
        #expect(StrengthSetCardLayoutPolicy.restImageSize >= 64)
    }

    @Test func lastSetRestAndFinishSheetKeepTheWorkoutEndReachable() throws {
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocus.swift")
        #expect(focus.contains("isFinalPlannedWorkingSet"))
        #expect(focus.contains("restRunning: rest.isRunning || isFinalPlannedWorkingSet"))
        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(layout.contains("strengthFinishPresented = true"))
        #expect(!layout.contains("showFinishConfirm = true"))
    }

    // MARK: Exercise detail always shows two frames (SPEC §4.13 / §9.5)

    @Test func exerciseDetailAlwaysRendersTheStartFinishPair() throws {
        let detail = try source("Cadence/Cadence/Features/Train/ExerciseDetailView.swift")
        #expect(!detail.contains("if hasAnyMedia"))
        #expect(detail.contains("imageRow"))
        #expect(detail.contains("ExercisePhotoRow("))
        #expect(detail.contains("Start"))
        #expect(detail.contains("Finish"))
        #expect(detail.contains("fixedHeight: 168"))

        let suggested = try source("Cadence/Cadence/Features/Home/SuggestedExerciseInfoView.swift")
        #expect(suggested.contains("ExerciseDetailView(exercise: exercise)"))
        let routine = try source("Cadence/Cadence/Features/Library/RoutineExerciseInfoSheet.swift")
        #expect(routine.contains("ExerciseDetailView(exercise: exercise)"))
        let howTo = try source("Cadence/Cadence/Features/Train/StrengthPlateHowToSheets.swift")
        #expect(howTo.contains("ExercisePhotoRow("))
    }
}
