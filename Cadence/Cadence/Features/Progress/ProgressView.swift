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
private struct ProgressPreparedSnapshot: Sendable {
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
                case .observations:
                    ProgressObservationsView()
                case .analytics:
                    ProgressAnalyticsView(path: $path, questionSelection: questionSelection)
                }
            }
            .background { CadenceGlassBackdrop(tint: .blue) }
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
    @Environment(ActiveWorkoutModel.self) private var active
    @Environment(AppSettings.self) var settings
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \Assessment.date, order: .forward) var allAssessments: [Assessment]
    @Query(sort: \ReadinessEntry.date, order: .reverse) private var readinessEntries: [ReadinessEntry]
    @Binding var path: NavigationPath
    let questionSelection: ProgressQuestionSelection
    @State var preparedStrengthData: StrengthProgressChartData?
    @State var preparedPREvents: [PREvent] = []
    @State var preparedFacts: TrainingFacts?
    @State var selectedStrengthNames = ProgressStrengthSelection.persisted().selectedNames
    @State private var addLiftPlan: EditablePlan?
    @State private var readinessPresented = false
    var activeSessions: [WorkoutSession] { sessions.filter { $0.deletedAt == nil } }
    var facts: TrainingFacts? { preparedFacts }

    private var progressSignature: [ProgressSessionSignature] {
        sessions.map { ProgressSessionSignature(id: $0.id, date: $0.date,
                                                 updatedAt: $0.updatedAt,
                                                 deletedAt: $0.deletedAt) }
    }

    /// App Store captures skip the live coach strip: Foundation Models is
    /// intentionally unavailable in the simulator, and an "unavailable"
    /// placeholder must never ship in marketing screenshots.
    private var hidesCoachSaysForScreenshot: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotNoCoachSays")
        #else
        false
        #endif
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !hidesCoachSaysForScreenshot {
                    CoachSaysView(context: progressCoachSaysContext,
                                  cachePolicy: .daily,
                                  isReady: progressCoachSaysReady)
                        .padding(.top, 20)
                }
                ProgressQuestionContentView(selection: questionSelection,
                                            sessions: activeSessions,
                                            detailContent: { progressQuestionContent(for: $0) })
            }
            .padding(.horizontal)
            .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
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

    private func prepareProgressData() async {
        let inputs = activeSessions.map { session in
            StrengthProgressSessionInput(
                date: session.date,
                deleted: session.deletedAt != nil,
                sets: session.orderedSets.compactMap { set in
                    guard let name = set.resolvedExerciseName else { return nil }
                    return StrengthProgressSetInput(exerciseName: name,
                                                    completedAt: set.completedAt,
                                                    weightKg: set.effectiveLoadKg,
                                                    reps: set.reps,
                                                    isWarmup: set.isWarmup,
                                                    isOwnerSet: set.isOwnerSet)
                })
        }
        let prSamples = inputs.flatMap { session in
            session.sets.filter { $0.isOwnerSet }.map {
                ExerciseSetSample(exerciseName: $0.exerciseName,
                                  sample: SetSample(weight: $0.weightKg,
                                                    reps: $0.reps,
                                                    date: $0.completedAt,
                                                    isWarmup: $0.isWarmup))
            }
        }
        let formula = settings.formula
        let rule = settings.prRule
        let prepared = await Task.detached(priority: .userInitiated) {
            ProgressPreparedSnapshot(
                strength: StrengthProgress.chartData(from: inputs, formula: formula, prRule: rule),
                prEvents: PRTimeline.events(sets: prSamples, rule: rule, formula: formula))
        }.value
        guard !Task.isCancelled else { return }
        preparedStrengthData = prepared.strength
        preparedPREvents = prepared.prEvents
        // The slower insight facts are prepared once per history snapshot. The
        // chart and PR tabs never depend on this work, so they remain responsive
        // even while the secondary reports are being refreshed.
        await Task.yield()
        preparedFacts = TrainingFacts.make(sessions: activeSessions,
                                           assessments: allAssessments,
                                           goal: settings.trainingGoal,
                                           experience: settings.experienceLevel,
                                           formula: formula)
    }
    @ViewBuilder
    private func progressQuestionContent(for question: ProgressQuestion) -> some View {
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
                HStack(spacing: 12) {
                    Image(systemName: todayReadiness == nil ? "heart.text.square" : "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(todayReadiness == nil ? .orange : .green)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(todayReadiness == nil ? "How are you feeling?" : "Today's readiness")
                            .font(.headline)
                        Text(todayReadiness.map { ReadinessCheckInPresenter.summary(for: $0) }
                             ?? "Optional context for the coach")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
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
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(compact ? .subheadline.weight(.semibold) : .headline)
            if let subtitle {
                Text(subtitle).font(.caption).foregroundStyle(.secondary).padding(.bottom, 10)
            } else {
                Color.clear.frame(height: compact ? 6 : 10)
            }
            content()
            if let citation {
                Divider().padding(.top, 12).padding(.bottom, 8)
                CitationLink(citation: citation, compact: true)
            }
        }
        // `equalHeight` fills the row so side-by-side cards match the taller one.
        .frame(maxWidth: .infinity, maxHeight: equalHeight ? .infinity : nil, alignment: .leading)
        .cadenceCard()
    }

    func emptyNote(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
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
                .font(.caption2).padding(.top, 5)
                Text(ProgressPresenter.intensityRead(i, goal: settings.trainingGoal))
                    .font(.caption).foregroundStyle(.secondary).padding(.top, 8)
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
                    Text(String(format: "%.1f", rir)).font(.title2.weight(.semibold))
                    Text(" RIR").font(.caption).foregroundStyle(.secondary)
                }
                Text(ProgressPresenter.effortRead(rir, goal: settings.trainingGoal))
                    .font(.caption2).foregroundStyle(.secondary).padding(.top, 3)
            } else {
                emptyNote(String(localized: "Log RPE on your sets to track how close to failure you train."))
            }
        }
        .accessibilityIdentifier("progress.effortCard")
    }
}
