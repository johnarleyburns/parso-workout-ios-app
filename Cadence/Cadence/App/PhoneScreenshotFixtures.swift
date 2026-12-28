#if DEBUG
import Foundation
import Observation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Holds deterministic fixtures for the full-interface phone catalogue. Every
/// screen is the real SwiftUI view; only its data and binding state are seeded.
@MainActor
@Observable
final class PhoneScreenshotFixtures {
    private static let seedMarker = "phone.screenshot.catalog.seed.v1"

    var yogaCatalog: YogaCatalog?
    var yogaPlan: YogaRoutinePlan?
    var yogaPose: YogaPose?
    var customRoutineID: UUID?
    var customYogaRoutineID: UUID?
    var plannedWorkoutID: UUID?
    var editRecordID: UUID?
    var editTitle = ""
    var editPayloadData = Data()
    var editPayloadVersion = 1
    var editScheduledDate = Date()
    var editDurationMinutes = 30
    var editRepeatWeekdays: Set<Int> = []
    var suggestedExerciseRequest: SuggestedExerciseRequest?
    var coachInsight: Insight?
    var coachDecision: CoachDecision?
    var muscleHistory: HomeMuscleHistory?
    var volumeRows: [HomeDashboardState.VolumeRow] = []
    let warmupController = WarmupCoverController()
    let builtInPlan: WorkoutPlan = StrengthPresets.all.first ?? StrengthPresets.fallback
    let editablePlan: EditablePlan = PhoneScreenshotFixtures.makeEditablePlan()
    let liveVolumeState = LiveWorkoutVolumeState(
        current: [.chest: 4, .shoulders: 3, .triceps: 3, .middleBack: 2],
        weekly: [.chest: 10, .shoulders: 8, .triceps: 6, .middleBack: 9, .lats: 6],
        planned: [.chest: 9, .shoulders: 6, .triceps: 6, .middleBack: 9])
    let homeRecommendation = HomeRecommendation(
        id: "catalog-recommendation",
        choice: .strength(routine: HomeStrengthRoutine.fallback(preferredSets: 3,
                                                                goal: .hypertrophy)),
        title: "Upper Body Strength",
        reason: "Your chest and shoulders still have weekly volume to cover.",
        contextNote: "Built from this week's training and your available equipment.",
        symbol: "figure.strengthtraining.traditional",
        durationMinutes: 45,
        sets: 15,
        isOutdoor: false,
        timeOfDay: .evening,
        createdAt: Date())
    let cardioSuggestion = CardioSuggestion(
        type: .run,
        durationMinutes: 30,
        intensity: .moderate,
        indoor: false,
        warmupMinutes: 5,
        cooldownMinutes: 5,
        rationale: "A steady aerobic session adds guideline minutes without crowding recovery before your next strength day.",
        citationIDs: Array(CitationRegistry.all.prefix(2).map(\.id)),
        observation: "You have logged two cardio sessions this week.")
    let routineInfo = RoutineInfo(
        id: "catalog-routine-info",
        groupName: "Upper Body Strength",
        summary: "Press and pull movements balanced across chest, shoulders, back and arms.",
        notes: "Leave 1–2 reps in reserve on each working set. Rest 2 minutes between sets.",
        evidenceBasis: "Balanced weekly volume across major muscle groups supports hypertrophy and strength adaptations.",
        citations: Array(CitationRegistry.all.prefix(2)))

    init() {
        warmupController.minutes = 5
        warmupController.soundsEnabled = false
    }

    /// Deterministic hero presentation for the redesigned Today / Why screens.
    var coachPresentationFixture: HomeCoachPresentation {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20,
                                                      hour: 9, minute: 41)) ?? Date()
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
            recommendation: homeRecommendation,
            weather: nil,
            weatherCachedAt: nil,
            weatherPreferenceEnabled: false,
            weatherAuthorized: false,
            unit: .kilograms,
            historyRevision: "screenshot-catalog-redesign",
            sessionStateKey: "none",
            selectedPlanID: nil,
            excludedKeys: [])
        return HomeCoachPresentation.make(input: input)
    }

    /// Deterministic weekly dashboard for the redesigned This week screen.
    var dashboardFixture: HomeDashboardState {
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: [.chest: 10, .shoulders: 8, .lats: 6, .triceps: 5],
            tracked: [.chest, .shoulders, .lats, .triceps])
        let cardioDetail = HomeDashboardState.CardioDetail(
            loggedMinutes: 45,
            easyMinutes: 45,
            moderateMinutes: 0,
            vigorousMinutes: 0,
            moderateEquivalentMinutes: 45,
            targetMinutes: 150,
            citationID: CitationRegistry.piercy2018PhysicalActivityGuidelines.id)
        return HomeDashboardState(
            profileContext: .init(goal: "Hypertrophy", experience: "Intermediate", ageText: "35"),
            strength: .init(completed: 12, target: 16,
                            displayText: "12/16 sets", normalized: 0.75),
            cardio: .init(completed: 45, target: 150,
                          displayText: "45/150 min", normalized: 0.30),
            volumeCoverage: .init(completed: 7, target: 12,
                                  displayText: "7 sets", normalized: 0.58),
            volume: rows,
            cardioDetail: cardioDetail,
            activityDose: nil,
            suggestions: [],
            yoga: .init(completed: 20, target: 150,
                        displayText: "20/150 min", normalized: 0.13))
    }

    var weekDisplayFixture: RedesignWeekDisplay {
        let dashboard = dashboardFixture
        return RedesignWeekPresenter.make(
            strength: dashboard.strength,
            cardio: dashboard.cardio,
            yoga: dashboard.yoga,
            rows: dashboard.volume,
            setsPerMuscleGoal: 12)
    }

    nonisolated static func makeEditablePlan() -> EditablePlan {
        func sets(_ reps: Int, _ weight: Double) -> [EditableSet] {
            Array(repeating: EditableSet(targetReps: reps, targetWeight: weight), count: 3)
        }
        return EditablePlan(
            title: "Upper Strength",
            warmupMinutes: 5,
            cooldownMinutes: 5,
            exercises: [
                EditableExercise(name: "Bench Press", sets: sets(8, 80), notes: ""),
                EditableExercise(name: "Overhead Press", sets: sets(8, 50), notes: ""),
                EditableExercise(name: "Barbell Row", sets: sets(10, 60), notes: "")
            ])
    }

    func seedCatalogFixturesIfRequested(in context: ModelContext) {
        guard PhoneScreenshotSupport.isCatalogLaunch else { return }
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.seedMarker) else { return }

        if (try? context.fetch(FetchDescriptor<Exercise>()))?.isEmpty ?? true {
            _ = try? WorkoutRepository.seedStarterLibraryIfNeeded(context)
        }
        _ = try? WorkoutRepository.me(in: context)
        try? seedCustomExercise(in: context)
        try? seedCustomRoutine(in: context)
        try? seedScheduledWorkouts(in: context)
        try? seedAssessments(in: context)
        try? seedReadiness(in: context)
        try? seedMindfulness(in: context)
        try? seedExclusion(in: context)
        try? seedLiveSession(in: context)
        try? context.save()
        defaults.set(true, forKey: Self.seedMarker)
    }

    func prepare(screen: PhoneScreenshotScreen, context: ModelContext,
                 settings: AppSettings, active: ActiveWorkoutModel,
                 model: AppModel, contributions: ContributionCoordinator) async {
        active.discardActive()
        active.finishedSummary = nil

        populateDynamicFixtures(in: context)
        if screen == .suggestExerciseView || screen == .strengthAddExerciseSheet {
            suggestedExerciseRequest = try? SuggestedExerciseRequestFactory.make(
                context: context,
                settings: settings,
                style: .fitness,
                existingExerciseNames: ["Bench Press"],
                alreadyAllocatedByMuscle: [:])
        }
        if isYogaScreen(screen) {
            await loadYogaIfNeeded(in: context)
        }
        if screen == .sessionView || screen == .adaptiveSessionRoot,
           let live = liveSession(in: context) {
            _ = active.startStrength(live)
        }
        _ = (model, contributions)
    }

    /// The shared fixtures an App Store picture needs.
    func prepareStorePicture(_ picture: PhoneStorePicture, context: ModelContext) async {
        populateDynamicFixtures(in: context)
        if picture == .yoga { await loadYogaIfNeeded(in: context) }
    }

    func extraSettleMilliseconds(for screen: PhoneScreenshotScreen) -> Int {
        switch screen {
        case .adaptiveSessionRoot:
            return 5000
        case .rootTabView, .homeView, .strengthView, .cardioWeekView,
             .adaptiveProgressRoot, .trainingProgressView,
             .progressAnalyticsView, .historyView, .testsView, .yogaHomeView,
             .coachResearchUpdatesView, .exportView, .settingsView,
             .calendarView:
            return 1400
        case .findExercisesView, .exercisePickerView, .exerciseSwapView:
            return 2400
        case .sessionView, .workoutSummaryView, .calendarYogaPickerView,
             .cardioDetailView, .backupRestoreCenterView:
            return 600
        default:
            return 0
        }
    }

    func inlineEditorConfig() -> InlineEditorConfig {
        InlineEditorConfig(
            isEditing: false,
            weight: "80",
            reps: 8,
            rpe: 7,
            bodyweight: false,
            nonWeighted: false,
            performerID: nil,
            roster: [RosterEntry(personID: nil, name: "Me", isMe: true)],
            hasPartners: false,
            unit: .kilograms,
            priorWeightHint: 80,
            exerciseName: "Bench Press",
            setNumberText: "Set 2",
            setNumber: 2,
            setTotal: 3,
            recordedText: "80 kg × 8 · RPE 7")
    }

    func exercise(named name: String, in context: ModelContext) -> Exercise? {
        let descriptor = FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.name == name })
        return (try? context.fetch(descriptor))?.first
    }

    func liveSession(in context: ModelContext) -> WorkoutSession? {
        try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.originDevice == "screenshot-catalog-live" },
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)])).first
    }

    func sampleSession(in context: ModelContext) -> WorkoutSession? {
        try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.isLogged },
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)])).first
    }

    func sampleCardio(in context: ModelContext) -> CardioWorkout? {
        try? context.fetch(FetchDescriptor<CardioWorkout>(
            sortBy: [SortDescriptor(\CardioWorkout.start, order: .reverse)])).first
    }

    func customRoutines(in context: ModelContext) -> [CustomRoutine] {
        (try? CustomRoutineStore.all(in: context)) ?? []
    }

    func customYogaRoutines(in context: ModelContext) -> [CustomYogaRoutine] {
        (try? CustomYogaRoutineStore.all(in: context)) ?? []
    }

    private func populateDynamicFixtures(in context: ModelContext) {
        if customRoutineID == nil {
            customRoutineID = customRoutines(in: context).first?.id
        }
        if let row = try? context.fetch(FetchDescriptor<ScheduledWorkout>(
            sortBy: [SortDescriptor(\ScheduledWorkout.scheduledDate)])).first(where: {
                $0.title == "Upper Strength" && $0.deletedAt == nil
            }) {
            plannedWorkoutID = row.id
            editRecordID = row.id
            editTitle = row.title
            editPayloadData = row.payloadData
            editPayloadVersion = row.payloadVersion
            editScheduledDate = row.scheduledDate
            editDurationMinutes = row.durationMinutes
            editRepeatWeekdays = row.repeatWeekdays
        }

        if coachInsight == nil, let citation = CitationRegistry.all.first {
            coachInsight = Insight(
                id: "catalog-volume-insight",
                kind: .volume,
                group: .chest,
                title: "Chest volume is behind this week",
                message: "Three more direct chest sets would bring this week's volume into the productive range.",
                detail: "Weekly set targets translate training frequency and volume into a simple progress check. Direct sets count once and indirect sets count half.",
                citation: citation,
                severity: .attention,
                action: .addGapsToPlan(deficits: [.chest: 3]))
        }

        if coachDecision == nil {
            let primary = CoachSession(
                id: "catalog-strength",
                kind: .strength,
                title: "Upper Body Strength",
                subtitle: "8 reps · 3 sets",
                durationMinutes: 45,
                exercises: [
                    CoachSession.RecommendedExercise(name: "Bench Press", primaryMuscles: ["chest"],
                                                     sets: 3, repsLow: 8, repsHigh: 8, loadKg: 80, rir: 2),
                    CoachSession.RecommendedExercise(name: "Overhead Press", primaryMuscles: ["shoulders"],
                                                     sets: 3, repsLow: 8, repsHigh: 8, loadKg: 50, rir: 2),
                    CoachSession.RecommendedExercise(name: "Barbell Row", primaryMuscles: ["middle_back"],
                                                     sets: 3, repsLow: 10, repsHigh: 10, loadKg: 60, rir: 2)
                ],
                launchPayload: .strengthPlan("catalog-strength"))
            let walk = CoachSession(
                id: "catalog-walk",
                kind: .easyAerobic,
                title: "Easy Aerobic Walk",
                subtitle: "20 min · conversational pace",
                durationMinutes: 20,
                modality: .walk,
                intensity: .easy,
                launchPayload: .cardio(type: CardioType.walk.rawValue, durationMinutes: 20))
            let recovery = CoachSession(
                id: "catalog-recovery",
                kind: .recovery,
                title: "Recovery Session",
                subtitle: "10 min · mobility",
                durationMinutes: 10,
                launchPayload: .recovery)
            coachDecision = CoachDecision(
                id: "catalog-decision",
                generatedAt: Date(),
                primary: primary,
                alternatives: [walk, recovery],
                weeklyBalance: .empty,
                confidence: .high,
                citationIds: Array(CitationRegistry.all.prefix(2).map(\.id)),
                planAdherence: .planAhead)
        }

        if muscleHistory == nil {
            let sessions = (try? WorkoutRepository.allSessions(context)) ?? []
            let now = Date()
            let start = Calendar.current.date(byAdding: .day, value: -6, to: now) ?? now
            let histories = HomeMuscleHistoryPresenter.make(sessions: sessions, since: start, now: now)
            muscleHistory = histories.max { $0.creditedSets < $1.creditedSets }
        }

        if volumeRows.isEmpty {
            volumeRows = HomeDashboardPresenter.volumeRows(
                setsByGroup: [.chest: 10, .middleBack: 8, .shoulders: 6, .biceps: 5,
                              .triceps: 4, .quadriceps: 3, .hamstrings: 2, .glutes: 2],
                tracked: Set(MuscleGroup.defaultTracked))
        }
    }

    // MARK: - One-time seeds

    private func seedCustomExercise(in context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.isCustom }))
        guard existing.isEmpty else { return }
        _ = try WorkoutRepository.createCustomExercise(
            named: "Cladiron Landmine Press",
            category: .push,
            primaryMuscles: [MuscleGroup.chest.rawValue, MuscleGroup.shoulders.rawValue],
            secondaryMuscles: [MuscleGroup.triceps.rawValue],
            instructions: ["Press the bar overhead at an angle while bracing your core."],
            in: context)
    }

    private func seedCustomRoutine(in context: ModelContext) throws {
        guard (try? CustomRoutineStore.all(in: context))?.isEmpty ?? true else { return }
        let items = [
            PlanItem(id: 0, movement: "Bench Press", reps: 8, targetSets: 3),
            PlanItem(id: 1, movement: "Overhead Press", reps: 8, targetSets: 3),
            PlanItem(id: 2, movement: "Barbell Row", reps: 10, targetSets: 3)
        ]
        let plan = CustomRoutineFactory.makePlan(name: "Upper Push", items: items)
        let data = try CustomRoutineCodec.encode(plan)
        let now = Date()
        context.insert(CustomRoutine(
            name: plan.name,
            exerciseCount: items.count,
            payloadData: data,
            createdAt: now,
            updatedAt: now,
            originDevice: "screenshot-catalog"))
        try context.save()
    }

    private func seedScheduledWorkouts(in context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<ScheduledWorkout>())
        guard existing.isEmpty else { return }
        let calendar = Calendar.current
        let now = Date()
        let strengthDate = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now) ?? now
        let strengthPayload = try ScheduledWorkoutStore.encode(editablePlan)
        try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Upper Strength",
                payloadData: strengthPayload,
                scheduledDate: strengthDate,
                durationMinutes: 45,
                repeatWeekdays: [2, 4, 6],
                timeZoneIdentifier: calendar.timeZone.identifier),
            in: context, now: now, originDevice: "screenshot-catalog", calendar: calendar)

        let cardioDate = calendar.date(byAdding: .day, value: 1, to: strengthDate) ?? now
        let cardioPayload = try ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run")
        try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Easy Run",
                payloadData: cardioPayload,
                scheduledDate: cardioDate,
                durationMinutes: 30,
                timeZoneIdentifier: calendar.timeZone.identifier),
            in: context, now: now, originDevice: "screenshot-catalog", calendar: calendar)
    }

    private func seedAssessments(in context: ModelContext) throws {
        guard (try? context.fetch(FetchDescriptor<Assessment>()))?.isEmpty ?? true else { return }
        let now = Date()
        let samples: [(AssessmentKind, String?, [Double])] = [
            (.e1RM, "Bench Press", [80, 82.5, 85]),
            (.pushupMax, nil, [22, 27, 31]),
            (.plankHold, nil, [60, 75, 90]),
            (.vo2maxField, nil, [42, 44, 46])
        ]
        for (kind, exercise, values) in samples {
            for (index, value) in values.enumerated() {
                let date = Calendar.current.date(byAdding: .day, value: -(values.count - 1 - index) * 14,
                                                 to: now) ?? now
                context.insert(Assessment(
                    date: date,
                    kind: kind,
                    value: value,
                    inputWeight: kind == .e1RM ? value : 0,
                    inputReps: kind == .e1RM ? 5 : 0,
                    exerciseName: exercise,
                    protocolName: kind == .e1RM ? "Epley" : nil,
                    updatedAt: date,
                    originDevice: "screenshot-catalog"))
            }
        }
    }

    private func seedReadiness(in context: ModelContext) throws {
        guard (try? context.fetch(FetchDescriptor<ReadinessEntry>()))?.isEmpty ?? true else { return }
        let now = Date()
        let samples: [(Int, Int, Int, Int)] = [
            (4, 4, 4, 4), (3, 3, 3, 3), (2, 2, 3, 2)
        ]
        for (index, values) in samples.enumerated() {
            let date = Calendar.current.date(byAdding: .day, value: -index, to: now) ?? now
            context.insert(ReadinessEntry(
                date: date,
                muscleSoreness: values.0,
                fatigueEnergy: values.1,
                sleepQuality: values.2,
                stressMood: values.3,
                hasPainOrIllnessConcern: false,
                updatedAt: date))
        }
    }

    private func seedMindfulness(in context: ModelContext) throws {
        guard (try? context.fetch(FetchDescriptor<MindfulnessSession>()))?.isEmpty ?? true else { return }
        let now = Date()
        for index in 0..<2 {
            let start = Calendar.current.date(byAdding: .day, value: -(index + 1), to: now) ?? now
            context.insert(MindfulnessSession(
                kind: .yoga,
                start: start,
                endedAt: start.addingTimeInterval(900),
                plannedDurationSeconds: 900,
                practiceSeconds: 880,
                routineID: "catalog-yoga-session",
                routineTitle: index == 0 ? "Morning Mobility" : "Evening Wind-Down",
                completedSteps: 5,
                totalSteps: 5,
                isLogged: true,
                updatedAt: start))
        }
    }

    private func seedExclusion(in context: ModelContext) throws {
        guard (try? context.fetch(FetchDescriptor<ExerciseSuggestionExclusion>()))?.isEmpty ?? true else { return }
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        guard let exercise = exercises.first(where: {
            $0.name.caseInsensitiveCompare("Barbell Deadlift") == .orderedSame
        }) ?? exercises.first else { return }
        context.insert(ExerciseSuggestionExclusion(
            exerciseKey: ExerciseSuggestionExclusionKey.forExercise(exercise),
            exerciseNameSnapshot: exercise.name,
            reason: .personalPreference,
            createdAt: Date(),
            updatedAt: Date(),
            originDevice: "screenshot-catalog"))
    }

    private func seedLiveSession(in context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.originDevice == "screenshot-catalog-live" }))
        guard existing.isEmpty else { return }
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        func exercise(_ needle: String) -> Exercise? {
            exercises.first { $0.name.caseInsensitiveCompare(needle) == .orderedSame }
                ?? exercises.first { $0.name.localizedCaseInsensitiveContains(needle) }
        }
        guard let bench = exercise("Bench Press"),
              let press = exercise("Overhead Press"),
              let row = exercise("Barbell Row") else { return }
        let now = Date()
        let session = WorkoutSession(
            title: "Upper Strength",
            date: now.addingTimeInterval(-720),
            endedAt: now,
            isLogged: true,
            updatedAt: now,
            originDevice: "screenshot-catalog-live")
        session.plannedExerciseNames = [bench.name, press.name, row.name]
        context.insert(session)
        session.setPlannedPrescriptionsPreservingExerciseNames([
            PlannedExercisePrescription(
                exerciseName: bench.name,
                sets: (0..<3).map { _ in PlannedSetPrescription(targetReps: 8, targetWeightKg: 80) }),
            PlannedExercisePrescription(
                exerciseName: press.name,
                sets: (0..<3).map { _ in PlannedSetPrescription(targetReps: 8, targetWeightKg: 50) }),
            PlannedExercisePrescription(
                exerciseName: row.name,
                sets: (0..<3).map { _ in PlannedSetPrescription(targetReps: 10, targetWeightKg: 60) })
        ])
        let logged: [(Exercise, Double, Int)] = [
            (bench, 80, 8), (bench, 80, 8),
            (press, 50, 8), (press, 50, 7),
            (row, 60, 10)
        ]
        for (index, entry) in logged.enumerated() {
            let set = SetEntry(
                weight: entry.1,
                reps: entry.2,
                order: index,
                rpe: 7.5,
                completedAt: now.addingTimeInterval(Double(index) * 120 - 600),
                originDevice: "screenshot-catalog-live",
                session: session,
                exercise: entry.0,
                exerciseNameSnapshot: entry.0.name)
            context.insert(set)
        }
        try context.save()
    }

    // MARK: - Yoga

    private func isYogaScreen(_ screen: PhoneScreenshotScreen) -> Bool {
        switch screen {
        case .calendarYogaPickerView, .yogaStartView, .yogaHomeView,
             .yogaRoutineDetailView,
             .customYogaRoutineDetailView, .yogaRoutinePlayerView,
             .yogaSessionSummaryView, .yogaRoutineBuilderView,
             .yogaRoutineBuilderStartChoiceView, .yogaPosePickerView,
             .yogaRoutineInfoView, .yogaPoseInfoView, .customYogaPoseEditView:
            return true
        default:
            return false
        }
    }

    /// The App Store pictures show yoga in their own language.
    private static var yogaLocale: String {
        PhoneStorePicture.requested == nil ? "en" : Locale.current.identifier
    }

    private func loadYogaIfNeeded(in context: ModelContext) async {
        if yogaCatalog == nil {
            if let catalog = try? await YogaCatalogCache.shared.catalog() {
                yogaCatalog = catalog
                yogaPlan = YogaRoutinePlanBuilder.plans(catalog: catalog, locale: Self.yogaLocale).first
                if let plan = yogaPlan, let step = plan.steps.first {
                    yogaPose = step.pose
                } else {
                    yogaPose = catalog.poses.values
                        .sorted { $0.englishName < $1.englishName }.first
                }
            }
        }
        guard let catalog = yogaCatalog else { return }
        if customYogaRoutineID == nil, customYogaRoutines(in: context).isEmpty {
            let poses = catalog.poses.values
                .sorted { $0.englishName < $1.englishName }
                .prefix(4)
            let payload = CustomYogaRoutinePayload(
                title: "Morning Mobility",
                summary: "A gentle full-body wake-up flow.",
                level: "beginner",
                steps: poses.map {
                    CustomYogaRoutineStep(
                        poseID: $0.id,
                        holdSeconds: max(20, $0.defaultHoldSeconds),
                        side: "none",
                        cue: "",
                        section: "Warm-up")
                })
            if let row = try? CustomYogaRoutineStore.create(
                payload, originDevice: "screenshot-catalog", in: context) {
                customYogaRoutineID = row.id
            }
        } else if customYogaRoutineID == nil {
            customYogaRoutineID = customYogaRoutines(in: context).first?.id
        }
        if ((try? context.fetch(FetchDescriptor<CustomYogaPose>(
            predicate: #Predicate { $0.deletedAt == nil }))) ?? []).isEmpty {
            _ = try? CustomYogaPoseStore.create(
                name: "Chair Flow",
                sanskritName: "Utkatasana Flow",
                details: "A gentle seated-to-standing transition.",
                defaultHoldSeconds: 30,
                originDevice: "screenshot-catalog",
                in: context)
        }
    }
}
#endif
