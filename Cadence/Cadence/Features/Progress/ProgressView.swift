import SwiftUI
import SwiftData
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ProgressSessionSignature: Equatable, Sendable {
    let id: UUID; let date: Date
    let updatedAt: Date
    let deletedAt: Date?
}

struct ProgressPreparedSnapshot: Sendable {
    let strength: StrengthProgressChartData
    let prEvents: [PREvent]
    let weeklySummary: HomeWeeklyIntentSnapshot
    let consistencySummary: String
}

enum ProgressDetailRoute: Hashable {
    case strength, records, consistency, weeklyVolume, muscles, tests, history, endurance
}

/// Shell: owns navigation and the question-selection persistence; the
/// analytics owner holds the paged/all-history prepared data.
struct TrainingProgressView: View {
    @Environment(\.modelContext) private var modelContext
    @State var path = NavigationPath()
    @State private var questionSelection = ProgressQuestionSelection.persisted()
    @State private var settingsPresented = false

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                switch ProgressDataOwner.owner(for: questionSelection.selected) {
                case .pagedHistory, .observations, .analytics:
                    ProgressAnalyticsView(path: $path,
                                          questionSelection: $questionSelection)
                }
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "clock.arrow.circlepath",
                                        label: "History",
                                        accessibilityIdentifier: "progress.history") {
                        Haptics.selection()
                        path.append(ProgressDetailRoute.history)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceCircleButton(systemImage: "slider.horizontal.3",
                                        label: "Settings",
                                        accessibilityIdentifier: "progress.settings") {
                        Haptics.selection()
                        settingsPresented = true
                    }
                }
            }
            .navigationDestination(for: AssessmentKind.self) { AssessmentDetailView(kind: $0) }
            .navigationDestination(for: HistorySummaryRoute.self) { route in
                historyDestination(route)
            }
            .sheet(isPresented: $settingsPresented) {
                NavigationStack { SettingsView() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .cadenceShowProgressMuscles)) { _ in
            // Deep link from This week › Muscle balance. Do not duplicate the
            // detail if the user is already there.
            if path.isEmpty {
                path.append(ProgressDetailRoute.muscles)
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
        case .yoga(let id):
            YogaHistorySummaryView(sessionID: id)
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

/// Analytics data owner: holds the all-history projections; executes the
/// settled work off-main. Body renders the redesigned Progress root (SPEC
/// §4.11): this-week rings and one row per section.
struct ProgressAnalyticsView: View {
    @Environment(\.modelContext) var modelContext
    @Environment(\.cadenceModelContainer) var cadenceModelContainer
    @Environment(ActiveWorkoutModel.self) var active
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(\.rootTabSelection) var rootTabSelection
    @State var progressHistory = ProgressHistorySnapshot.empty
    @State var todayReadiness: ReadinessEntry?
    @State var progressHistoryGeneration = UUID()
    @State var progressSignature: [ProgressSessionSignature]?
    @Binding var path: NavigationPath
    @Binding var questionSelection: ProgressQuestionSelection
    @State var preparedStrengthData: StrengthProgressChartData?
    @State var preparedPREvents: [PREvent] = []
    @State var preparedFacts: TrainingFacts?
    @State var preparedMuscleHistory: [HomeMuscleHistory] = []
    @State var preparedWeeklySummary: HomeWeeklyIntentSnapshot?
    @State var preparedConsistencySummary = ""
    @State var selectedStrengthNames = ProgressStrengthSelection.persisted().selectedNames
    @State var addLiftPlan: EditablePlan?
    @State var readinessPresented = false
    var facts: TrainingFacts? { preparedFacts }

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    progressWeeklyHeader
                    progressSectionRowsCard
                }
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .navigationDestination(for: ProgressDetailRoute.self) { route in
            progressDetailDestination(route)
        }
        .task(id: progressSignature) {
            guard progressSignature != nil else { return }
            await prepareProgressData()
        }
        .task { reloadProgressRecords() }
        .onReceive(NotificationCenter.default.publisher(for: .workoutHistoryChanged)) { _ in
            reloadProgressRecords()
        }
        .onReceive(NotificationCenter.default.publisher(for: .assessmentHistoryChanged)) { _ in
            reloadProgressRecords()
        }
        .onReceive(NotificationCenter.default.publisher(for: .readinessCheckInChanged)) { _ in
            reloadProgressRecords()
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
    private var progressSectionRowsCard: some View {
        VStack(spacing: 0) {
            let rows = progressRootRows
            ForEach(rows) { row in
                progressRootRow(title: row.title, value: row.value,
                                identifier: row.accessibilityIdentifier) {
                    if let route = progressDetailRoute(for: row.section) { path.append(route) }
                }
                Divider().padding(.leading, CadenceTheme.cardInset)
            }
            // Runs, rides and swims have a page of their own.
            progressRootRow(title: String(localized: "Distance and races"), value: nil,
                            identifier: "progress.endurance") {
                path.append(ProgressDetailRoute.endurance)
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("progress.sections")
    }

    private func progressRootRow(title: String, value: String?, identifier: String,
                                 open: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            open()
        } label: {
            HStack(spacing: 8) {
                Text(verbatim: title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let value, !value.isEmpty {
                    Text(verbatim: value)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var progressRootRows: [RedesignProgressSectionRow] {
        let volumeRows = progressVolumeRows
        let goal = settings.coachSchedulePreferences.weeklySetsPerMuscleGoal
        let strengthSeries = preparedStrengthData?.series.first {
            selectedStrengthNames.isEmpty || selectedStrengthNames.contains($0.exercise)
        }
        return RedesignProgressPresenter.rows(
            strength: RedesignProgressPresenter.strengthHeadline(
                series: strengthSeries, unit: settings.unit)?.deltaText,
            records: RedesignProgressPresenter.recordsValue(
                events: preparedPREvents, now: Date()),
            muscles: RedesignProgressPresenter.muscleBehindText(
                rows: volumeRows, goal: goal),
            tests: RedesignProgressPresenter.testsValue(
                dueForRetest: preparedFacts?.assessmentsDueForRetest ?? []))
    }

    var progressVolumeRows: [HomeDashboardState.VolumeRow] {
        HomeDashboardPresenter.volumeRows(
            setsByGroup: preparedFacts?.weeklySetsByGroup ?? [:],
            tracked: settings.coachSchedulePreferences.trackedMuscleGroups)
    }

    private func progressDetailRoute(for section: RedesignProgressSection)
        -> ProgressDetailRoute? {
        switch section {
        case .strength: return .strength
        case .records: return .records
        case .consistency: return .consistency
        case .weeklyVolume: return .weeklyVolume
        case .muscles: return .muscles
        case .tests: return .tests
        }
    }
}

/// Detail-screen "…" menu that reuses the existing section picker.
struct ProgressDetailSectionMenu: View {
    @State private var selection: ProgressQuestionSelection
    let marksSelection: Bool
    let onSelect: (ProgressQuestion) -> Void

    init(current: ProgressQuestion?, onSelect: @escaping (ProgressQuestion) -> Void) {
        let resolved = current ?? .strengthOverTime
        _selection = State(initialValue: ProgressQuestionSelection(selected: resolved))
        marksSelection = current != nil
        self.onSelect = onSelect
    }

    var body: some View {
        ProgressSectionMenuButton(selection: $selection,
                                  marksSelection: marksSelection)
            .onChange(of: selection) { _, newValue in
                onSelect(newValue.selected)
            }
    }
}
