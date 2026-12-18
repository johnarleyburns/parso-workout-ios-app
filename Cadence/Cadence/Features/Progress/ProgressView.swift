import SwiftUI
import SwiftData
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
private struct ProgressSessionSignature: Equatable {
    let id: UUID; let date: Date
    let updatedAt: Date
    let deletedAt: Date?
}
struct ProgressPreparedSnapshot: Sendable {
    let strength: StrengthProgressChartData
    let prEvents: [PREvent]
}
/// Shell: owns navigation, the question picker, and *which data owner* is
/// instantiated. My Workouts owns a bounded paged fetch; only analytics routes
/// hold the all-history queries.
struct TrainingProgressView: View {
    @Environment(\.modelContext) private var modelContext
    @State var path = NavigationPath()
    @State private var questionSelection = ProgressQuestionSelection.persisted()

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                switch ProgressDataOwner.owner(for: questionSelection.selected) {
                case .pagedHistory:
                    ProgressAnalyticsView(path: $path, questionSelection: questionSelection)
                case .observations, .analytics:
                    // Observations moved to Home's Yoga band; the legacy owner
                    // case remains only so old persisted selections cannot trap
                    // Progress on an empty screen.
                    ProgressAnalyticsView(path: $path, questionSelection: questionSelection)
                }
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ProgressSectionMenuButton(selection: $questionSelection)
                }
            }
            .navigationDestination(for: AssessmentKind.self) { AssessmentDetailView(kind: $0) }
            .navigationDestination(for: HistorySummaryRoute.self) { route in
                historyDestination(route)
            }
        }
        .onChange(of: questionSelection) { _, selection in
            selection.persist()
        }
        .accessibilityIdentifier("progress")
    }

    @ViewBuilder
    private func historyDestination(_ route: HistorySummaryRoute) -> some View {
        switch route {
        case .strength(let id):
            if let session = session(id) {
                WorkoutSummaryView(data: .from(session: session),
                                   onEdit: { path.append(HistorySummaryRoute.strengthFocused(id, nil)) },
                                   repairSession: session,
                                   onEditCardioMinutes: { mod, vig in
                                       try ManualCardioMinutesSaver.save(
                                           session: session, moderate: mod, vigorous: vig,
                                           persist: { try modelContext.save() }).get()
                                   })
            } else {
                MissingWorkoutRouteView()
            }
        case .strengthFocused(let id, let exerciseID):
            if let session = session(id) {
                SessionView(session: session, initiallyExpandedExerciseID: exerciseID)
            } else {
                MissingWorkoutRouteView()
            }
        case .cardio(let id):
            if let workout = cardioWorkout(id) {
                CardioDetailView(workout: workout)
            } else {
                MissingWorkoutRouteView()
            }
        }
    }

    private func session(_ id: UUID) -> WorkoutSession? {
        var d = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return try? modelContext.fetch(d).first
    }

    private func cardioWorkout(_ id: UUID) -> CardioWorkout? {
        var d = FetchDescriptor<CardioWorkout>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return try? modelContext.fetch(d).first
    }
}

/// Analytics data owner: holds the all-history queries; never instantiated
/// while My Workouts is selected.
struct ProgressAnalyticsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.cadenceModelContainer) var cadenceModelContainer
    @Environment(ActiveWorkoutModel.self) private var active
    @Environment(AppSettings.self) var settings
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    // Read by the weekly header extension in ProgressView+WeeklyProgress.swift,
    // which lives in another file and therefore cannot see `private` members.
    @Query(sort: \CardioWorkout.start, order: .reverse) var cardio: [CardioWorkout]
    @Query(sort: \MindfulnessSession.start, order: .reverse)
    var mindfulnessSessions: [MindfulnessSession]
    @Query(sort: \Assessment.date, order: .forward) var allAssessments: [Assessment]
    @Query(sort: \ReadinessEntry.date, order: .reverse) private var readinessEntries: [ReadinessEntry]
    @Binding var path: NavigationPath
    let questionSelection: ProgressQuestionSelection
    @State var preparedStrengthData: StrengthProgressChartData?
    @State var preparedPREvents: [PREvent] = []
    @State var preparedFacts: TrainingFacts?
    @State var preparedMuscleHistory: [HomeMuscleHistory] = []
    @State var selectedStrengthNames = ProgressStrengthSelection.persisted().selectedNames
    @State private var addLiftPlan: EditablePlan?
    @State private var readinessPresented = false
    var activeSessions: [WorkoutSession] { sessions.filter { $0.deletedAt == nil } }
    var facts: TrainingFacts? { preparedFacts }

    var consistencySummary: String {
        let calendar = Calendar.current
        let now = Date()
        let end = calendar.date(byAdding: .day, value: 1,
                                to: calendar.startOfDay(for: now)) ?? now
        let rawStart = calendar.date(byAdding: .day, value: -7 * 17, to: end) ?? end
        let start = calendar.dateInterval(of: .weekOfYear, for: rawStart)?.start
            ?? calendar.startOfDay(for: rawStart)
        return ConsistencyHeatmapPresenter.display(
            sessionDates: activeSessions.map(\.date),
            range: DateInterval(start: start, end: end),
            calendar: calendar).summary
    }

    private var progressSignature: [ProgressSessionSignature] {
        sessions.map { ProgressSessionSignature(id: $0.id, date: $0.date,
                                                 updatedAt: $0.updatedAt,
                                                 deletedAt: $0.deletedAt) }
    }

    @ViewBuilder
    var progressSummaryColumn: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            progressWeeklyHeader
            if let facts = preparedFacts {
                ProgressThisWeekCard(
                    rows: HomeDashboardPresenter.volumeRows(
                        setsByGroup: facts.weeklySetsByGroup,
                        tracked: settings.coachSchedulePreferences.trackedMuscleGroups),
                    experience: settings.experienceLevel,
                    consistencySummary: consistencySummary,
                    muscleHistory: preparedMuscleHistory,
                    unit: settings.unit,
                    setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        CadenceAdaptivePage { layout in
            ScrollView {
                Group {
                    if layout.columns == 2, let leadingWidth = layout.leadingWidth {
                        HStack(alignment: .top, spacing: layout.columnGap) {
                            progressSummaryColumn
                                .frame(width: leadingWidth, alignment: .topLeading)
                            progressDetailColumn
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                            progressSummaryColumn
                            progressDetailColumn
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
            }
        }
        .task(id: progressSignature) {
            await prepareProgressData()
        }
        .onChange(of: selectedStrengthNames) { _, names in
            ProgressStrengthSelection(selectedNames: names).persist()
        }
        .sheet(item: $addLiftPlan) { plan in
            NavigationStack {
                WorkoutPlanEditor(plan: plan) { startedPlan in
                    startAddedPlan(startedPlan)
                }
            }
        }
        .sheet(isPresented: $readinessPresented) {
            ReadinessCheckInView(existing: todayReadiness)
        }
    }

    @ViewBuilder
    func progressQuestionContent(for question: ProgressQuestion) -> some View {
        switch question {
        case .strengthOverTime:
            strengthCard
        case .tests:
            VStack(alignment: .leading, spacing: 10) {
                NavigationLink { TestsView() } label: {
                    Label("Perform a Test…", systemImage: "checkmark.seal")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("progress.performTest")
                testResultsCard
            }
        case .personalRecords:
            PRTimelineView(events: preparedPREvents)
        case .intensity:
            intensityCard
        case .effort:
            effortCard
        case .readiness:
            readinessCard
        case .consistency:
            EmptyView()
        case .workoutHistory, .observations:
            EmptyView()
        }
    }

    var todayReadiness: ReadinessEntry? {
        let calendar = Calendar.current
        return readinessEntries.first { calendar.isDateInToday($0.date) }
    }

    private var readinessCard: some View {
        card(title: "Readiness", subtitle: "Optional check-in for your coach", tint: .orange) {
            Button {
                readinessPresented = true
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: todayReadiness == nil ? "heart.text.square" : "checkmark.circle.fill")
                        .cadenceFont(.title)
                        .foregroundStyle(todayReadiness == nil ? CadenceTheme.warning : CadenceTheme.success)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(todayReadiness == nil ? "How are you feeling?" : "Today's readiness")
                            .cadenceFont(.bodySemibold)
                        Text(todayReadiness.map { ReadinessCheckInPresenter.summary(for: $0) }
                             ?? "Optional context for the coach")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(CadenceTheme.textTertiary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("progress.readiness")
        }
    }

    @ViewBuilder
    func card<Content: View>(title: String, subtitle: String? = nil,
                                     citation: Citation? = nil, compact: Bool = false,
                                     tint: Color? = nil, equalHeight: Bool = false,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(title).cadenceFont(.bodySemibold)
            if let subtitle {
                Text(subtitle).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            content()
            if let citation {
                Divider().padding(.top, 8)
                CitationLink(citation: citation, compact: true)
            }
        }
        // `equalHeight` fills the row so side-by-side cards match the taller one.
        .frame(maxWidth: .infinity, maxHeight: equalHeight ? .infinity : nil, alignment: .leading)
        .cadenceCard()
    }

    func emptyNote(_ text: String) -> some View {
        Text(text).cadenceFont(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Lifts

    @ViewBuilder private var strengthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let preparedStrengthData {
                ProgressStrengthChartView(data: preparedStrengthData,
                                          unit: settings.unit,
                                          selectedNames: $selectedStrengthNames,
                                          onAddLift: addLift)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 110)
                    .accessibilityLabel("Preparing lifts chart")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }

    private func addLift(_ name: String) {
        addLiftPlan = EditablePlan(
            title: String(localized: "\(name) plan"),
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [EditableExercise(name: name,
                                         sets: [EditableSet(targetReps: 5, targetWeight: nil)],
                                         notes: "")])
    }

    private func startAddedPlan(_ plan: EditablePlan) {
        guard active.strengthSession == nil else {
            addLiftPlan = nil
            return
        }
        do {
            let session = try WorkoutRepository.startSession(
                from: plan.unifiedSession(),
                athlete: AthleteExecutionSnapshot(),
                exerciseNameByKey: Dictionary(plan.exercises.map {
                    (ExerciseLibrary.template(matching: $0.name)?.sourceExerciseID
                        ?? ExerciseLibrary.lookupKey($0.name), $0.name)
                }, uniquingKeysWith: { first, _ in first }),
                in: modelContext)
            plan.apply(to: session)
            try modelContext.save()
            addLiftPlan = nil
            _ = active.startStrength(session)
        } catch {
            addLiftPlan = nil
        }
    }

    // MARK: - §4 Load intensity

    @ViewBuilder private var intensityCard: some View {
        card(title: String(localized: "Load intensity"),
             subtitle: "vs. your goal \u{2014} \(settings.trainingGoal.displayName.lowercased())",
             citation: CitationRegistry.schoenfeld2021, tint: .blue) {
            if let i = facts?.intensity, i.sampleCount > 0 {
                GeometryReader { geo in
                    let w = geo.size.width
                    HStack(spacing: 0) {
                        Rectangle().fill(Color.blue.opacity(0.25)).frame(width: w * CGFloat(i.heavy))
                        Rectangle().fill(Color.green.opacity(0.25)).frame(width: w * CGFloat(i.moderate))
                        Rectangle().fill(Color.gray.opacity(0.20)).frame(width: w * CGFloat(i.light))
                    }
                }
                .frame(height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
                HStack {
                    Text("heavy \(pct(i.heavy))").foregroundStyle(.blue)
                    Spacer(); Text("moderate \(pct(i.moderate))").foregroundStyle(.green)
                    Spacer(); Text("light \(pct(i.light))").foregroundStyle(.secondary)
                }
                .cadenceFont(.caption).padding(.top, 5)
                Text(ProgressPresenter.intensityRead(i, goal: settings.trainingGoal))
                    .cadenceFont(.caption).foregroundStyle(.secondary).padding(.top, 8)
            } else {
                emptyNote(String(localized: "Log the weight on your sets and we'll show how your work splits across heavy, moderate, and light loads \u{2014} and whether that matches your goal's rep range."))
            }
        }
    }

    private func pct(_ f: Double) -> String { "\(Int((f * 100).rounded()))%" }

    // MARK: - §5 Effort + Frequency

    @ViewBuilder private var effortCard: some View {
        card(title: String(localized: "Effort"), citation: CitationRegistry.rpeAutoregulation, compact: true, tint: .orange, equalHeight: true) {
            if let rir = facts?.avgRIR {
                HStack(spacing: 0) {
                    Text(String(format: "%.1f", rir)).cadenceFont(.title)
                    Text(" RIR").cadenceFont(.caption).foregroundStyle(.secondary)
                }
                Text(ProgressPresenter.effortRead(rir, goal: settings.trainingGoal))
                    .cadenceFont(.caption).foregroundStyle(.secondary).padding(.top, 3)
            } else {
                emptyNote(String(localized: "Log RPE on your sets to track how close to failure you train."))
            }
        }
        .accessibilityIdentifier("progress.effortCard")
    }
}
