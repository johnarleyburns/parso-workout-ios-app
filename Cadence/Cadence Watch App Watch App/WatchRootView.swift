import SwiftUI
import SwiftData
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchRootView: View {
    @Environment(WatchWorkoutManager.self) var watchManager
    @Environment(AppSettings.self) var watchAppSettings
    @Environment(\.modelContext) var context
    /// Only unfinished Watch sessions; the launcher needs one resumable row.
    /// Keep the predicate small so SwiftData's macro type-checks quickly.
    @Query(filter: #Predicate<WorkoutSession> { $0.endedAt == nil },
           sort: \WorkoutSession.date, order: .reverse)
    private var resumableSessions: [WorkoutSession]

    @State var cardioLocation: WorkoutConfigurationSpec.Location = .outdoor
    @AppStorage("watch.swim.poolLength") var cardioLapLength: Double = 25
    @State var plannedSwimSpec: WorkoutConfigurationSpec?
    @State var plannedSwimOccurrence: WatchScheduledOccurrenceProvenance?
    @State var cardioStartError: String?
    @State var activeCardioKind: WorkoutConfigurationSpec.CardioKind?
    @State var activeCardioSpec: WorkoutConfigurationSpec?
    @State var activeIntervalSession: ActiveIntervalSession? = nil
    @State private var plannedStrengthSession: WatchSync.TodayPlan.Session?
    @State private var resumingSession: WorkoutSession?
    @State private var confirmDiscardResume = false
    @State private var startingQuickLift = false
    @State var screenshotStrength = false
    @State var screenshotHowTo = false
    #if DEBUG
    @State var screenshotCatalogScreen: WatchScreenshotScreen? = WatchScreenshotSupport.interfaceScreen
    #endif
    @State private var launcherPage = 0
    @State private var homeSelection = WatchHomeWorkoutSelection.persisted()
    @State var showingAllCardio = false
    @Query(sort: \CardioWorkout.start, order: .reverse) var cardioWorkouts: [CardioWorkout]
    /// Bumped on every `returnToHome()` call so nested views with their own
    /// local navigation-gating state (e.g. `WatchSentWorkoutsSection`) can
    /// reset it too, regardless of how deep they are.
    @State private var homeResetToken = 0
    private let launchRequests = WatchLaunchRequests.shared

    /// Every strength-launch path that ends in a full return to Home calls
    /// this instead of `@Environment(\.dismiss)`, whose destination otherwise
    /// depends on launch depth (direct from Home vs. via a setup/preview
    /// screen vs. via a previous-workout detail screen).
    private func returnToHome() {
        activeIntervalSession = nil
        activeCardioKind = nil
        activeCardioSpec = nil
        resumingSession = nil
        startingQuickLift = false
        plannedStrengthSession = nil
        plannedSwimSpec = nil
        plannedSwimOccurrence = nil
        launcherPage = 0
        homeSelection.dismissStart()
        homeResetToken += 1
    }
    var body: some View {
        Group {
            if watchManager.needsInitialHealthAuthorization && !WatchScreenshotSupport.isScreenshotLaunch
                && !watchManager.isActive && !watchManager.isMonitoring {
                WatchHealthAuthorizationView()
            } else if watchManager.isPhoneOwnedWorkoutActive {
                WatchPhoneWorkoutView()
            } else if let activeIntervalSession {
                WatchIntervalView(plan: activeIntervalSession.plan,
                                  kind: activeIntervalSession.kind,
                                  type: activeIntervalSession.type,
                                  spec: activeIntervalSession.spec,
                                  scheduledOccurrence: activeIntervalSession.scheduledOccurrence) {
                    returnToHome()
                }
            } else if let activeCardioKind, let activeCardioSpec {
                WatchCardioSessionView(kind: activeCardioKind, spec: activeCardioSpec) {
                    returnToHome()
                }
            } else if screenshotStrength {
                screenshotStrengthDestination
            } else if screenshotHowTo {
                NavigationStack {
                    WatchSuggestedExerciseInfoView(name: "Bench Press")
                }
            } else {
                launcher
            }
        }
        .task {
            WatchMindfulnessSync.shared.flush()
            applyScreenshotRoute(in: context)
            watchManager.applyCustomExercisesInBackground(container: context.container)
            #if DEBUG
            await runScreenshotCatalogIfNeeded()
            #endif
        }
        .onChange(of: watchManager.customExercisesUpdatedAt) { _, _ in
            // Stored in the background; skipped when the phone replays an unchanged list.
            watchManager.applyCustomExercisesInBackground(container: context.container)
        }
        .onChange(of: watchManager.activeSwimSpec, initial: true) { _, spec in
            guard let spec, activeCardioKind == nil, watchManager.phoneRequestID == nil,
                  watchManager.phoneLaunchPendingSince == nil else { return }
            activeCardioKind = .swim
            activeCardioSpec = spec
        }
        .onOpenURL { launchRequests.handle($0) }
        .onChange(of: launchRequests.pendingStart, initial: true) { _, style in
            guard style != nil, !watchManager.isActive, activeIntervalSession == nil, activeCardioKind == nil,
                  let style = launchRequests.consumeStart() else { return }
            handleStartRequest(style)
        }
        .sheet(isPresented: Binding(get: { plannedSwimSpec != nil }, set: { if !$0 { plannedSwimSpec = nil } }),
               onDismiss: { plannedSwimOccurrence = nil }) {
            if let planned = plannedSwimSpec {
                WatchCardioSetupView(kind: .swim, location: $cardioLocation, lapLength: $cardioLapLength,
                                     unit: watchAppSettings.unit,
                                     plannedDurationSeconds: planned.plannedDurationSeconds,
                                     targetZone: planned.targetZone) { spec in
                    if spec.trainingMode == .intervals {
                        let plan = IntervalProtocolCatalog.option(id: spec.intervalProtocolID).plan
                        activeIntervalSession = ActiveIntervalSession(
                            plan: plan, kind: CardioType.swim.displayName,
                            type: .swim, spec: spec,
                            scheduledOccurrence: plannedSwimOccurrence)
                    } else {
                        startConfiguredCardio(.swim, spec: spec,
                                              scheduledOccurrence: plannedSwimOccurrence)
                    }
                    plannedSwimSpec = nil
                    plannedSwimOccurrence = nil
                }
            }
        }
        .alert("Swim could not start", isPresented: Binding(get: { cardioStartError != nil }, set: { if !$0 { cardioStartError = nil } })) {
            Button("OK", role: .cancel) { cardioStartError = nil }
        } message: { Text(cardioStartError ?? "") }
        .accessibilityIdentifier("watch.root")
        .overlay {
            #if DEBUG
            if let screen = screenshotCatalogScreen, screen != .watchRootView {
                WatchScreenshotCatalogView(screen: screen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.ignoresSafeArea())
            }
            #endif
        }
    }

    /// D-W5 / A2 — Start from the Action Button or the Smart Stack: an unfinished workout resumes
    /// first (nothing is ever silently discarded), then today's plan, then a quick lift.
    private func handleStartRequest(_ style: CladironWorkoutStyle) {
        if let resume = resumableStrengthSession {
            resumingSession = resume
            return
        }
        if style == .todaysPlan {
            switch WatchTodayRecommendations.startDecision(for: watchManager.todayPlan) {
            case .launch(let row):
                startRecommendation(row)
                return
            case .choose:
                // Both are planned: Today shows both rows; the user picks one deliberately.
                return
            case .none:
                break
            }
        }
        startingQuickLift = true
    }

    /// Watch redesign §5 T1–T4 — Today: one hero (resume / today's plan / rest day), two tiles
    /// (Lift · Cardio), settings behind ⚙︎. Double Tap = the hero's primary action.
    private var launcher: some View {
        NavigationStack {
            // Page 1 is Today; swipe left for This Week (HIG: peer pages in a page-style TabView).
            TabView(selection: $launcherPage) {
                launcherList
                    .tag(0)
                WatchWeekView(summary: watchManager.weekSummary, overlays: watchManager.weekLocalOverlays, currentWeekKey: WatchWorkoutManager.currentWeekKey(), isActive: launcherPage == 1)
                    .tag(1)
                WatchMuscleCoverageView(summary: watchManager.weekSummary, isActive: launcherPage == 2)
                    .tag(2)
                WatchMyWorkoutsView(plan: watchManager.todayPlan,
                                    pendingCardioCompletions: watchManager.pendingCardioCompletions,
                                    cardioHistoryRevision: watchManager.cardioHistoryRevision,
                                    distanceUnit: watchAppSettings.distanceUnit,
                                    isActive: launcherPage == 3,
                                    onStartSentCardio: startPlannedCardio)
                    .tag(3)
            }
            .tabViewStyle(.page)
            .navigationTitle(WatchHomeChrome.navigationTitle)
            .task(id: sessionOwnership) {
                if case .endNow(let startedAt) = sessionOwnership {
                    watchManager.endAbandonedSession(startedAt: startedAt)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { WatchSettingsView() } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel(Text("Settings"))
                        .accessibilityIdentifier("watch.settings")
                }
            }
            .navigationDestination(isPresented: Binding(get: { plannedStrengthSession != nil },
                                                        set: { if !$0 { plannedStrengthSession = nil } })) {
                plannedStrengthDestination
            }
            .navigationDestination(item: $resumingSession) { session in WatchStrengthView(resuming: session) }
            .navigationDestination(isPresented: $startingQuickLift) { WatchStrengthView(title: "Strength") }
            .alert("Discard this workout?", isPresented: $confirmDiscardResume) {
                Button("Discard", role: .destructive) {
                    if let resume = resumableStrengthSession { discardResumable(resume) }
                }
                .accessibilityIdentifier("watch.resumeStrength.delete")
                Button("Keep", role: .cancel) {}
            } message: {
                Text("The sets logged on this watch are removed.")
            }
        }
        // A workout replaces the launcher with a root-level session view. When
        // it finishes, SwiftUI can restore the old NavigationStack path and
        // re-show the cardio setup screen; a new identity guarantees Home.
        .id(homeResetToken)
        .environment(\.watchReturnToHome, returnToHome)
        .environment(\.watchHomeResetToken, homeResetToken)
    }

    private var launcherList: some View {
        List {
            if needsHealthAccess && !WatchScreenshotSupport.isScreenshotLaunch {
                Button {
                    Task { _ = await watchManager.requestWorkoutAuthorization() }
                } label: {
                    Label("Health access needed. Tap to enable.", systemImage: "exclamationmark.triangle.fill")
                        .font(WatchType.caption).foregroundStyle(WatchTone.attention)
                }
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("healthWarningRow")
            }
            WatchSessionOwnershipCard(verdict: sessionOwnership)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            if resumableStrengthSession != nil {
                heroCard
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } else {
                homeWorkoutChoiceRows(selection: $homeSelection,
                                      recentCardio: recentCardioTypes)
            }
            NavigationLink {
                WatchYogaHomeView()
            } label: {
                Label("Yoga", systemImage: "figure.yoga")
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(.purple)
                    .frame(minHeight: 44, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 5)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.purple.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
            .accessibilityIdentifier("watch.yoga.entry")
        }
        .modifier(WatchCompactHomeList())
        .modifier(WatchHomeStartNavigation(
            selection: $homeSelection,
            quickLiftDestination: { AnyView(WatchStrengthView(title: "Strength", skipsWarmup: true)) },
            quickCardioDestination: { AnyView(WatchQuickCardioStartView { startConfiguredCardio(.other, spec: WorkoutConfigurationSpec(for: "other")) }) },
            cardioDestination: { AnyView(cardioSetupView(for: $0)) },
            suggestedCardioDestination: { AnyView(WatchCardioSuggestReviewView(onStart: { startSuggestedCardio($0) })) }))
        .sheet(isPresented: $showingAllCardio) {
            WatchAllCardioPicker { option in
                showingAllCardio = false
                homeSelection.selectAndStart(option)
                homeSelection.persist()
            }
        }
    }

    private func startRecommendation(_ row: WatchTodayRecommendations.Row) {
        switch row.modality {
        case .strength: plannedStrengthSession = row.session
        case .cardio: startPlannedCardio(row.session)
        }
    }

    @ViewBuilder
    private var heroCard: some View {
        let rows = WatchTodayRecommendations.visibleRows(for: watchManager.todayPlan,
                                                         hasResume: resumableStrengthSession != nil)
        if rows.isEmpty {
            heroContent
        } else {
            VStack(spacing: 6) {
                ForEach(rows) { row in WatchRecommendationRow(row: row) { startRecommendation(row) } }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("watch.todayHero")
        }
    }

    @ViewBuilder
    private var heroContent: some View {
        switch hero {
        case .resume(let title, let detail, let startedAt):
            heroContainer(colors: [Color(red: 0.35, green: 0.23, blue: 0.06), Color(red: 0.12, green: 0.08, blue: 0.02)]) {
                Text("Unfinished · \(startedAt, style: .relative) ago").font(WatchType.captionBold).foregroundStyle(WatchTone.gold)
                Text(title).font(WatchType.bodyBold)
                Text(detail).font(WatchType.caption).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: 6) {
                    Button("Resume") { resumingSession = resumableStrengthSession }
                        .buttonStyle(WatchPillStyle(kind: .light, small: true))
                        .handGestureShortcut(.primaryAction)
                        .accessibilityIdentifier("watch.resumeStrength")
                    Button("Discard…") { confirmDiscardResume = true }
                        .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                }
            }
        case .planned(_, let title, let exercises, let minutes, let advice):
            heroContainer(colors: [Color(red: 0.08, green: 0.35, blue: 0.2), Color(red: 0.04, green: 0.12, blue: 0.08)]) {
                Text("Today · \(title)").font(WatchType.captionBold).foregroundStyle(WatchTone.accent)
                Text(exercises.prefix(5).joined(separator: " · ")).font(WatchType.bodySemibold).lineLimit(3)
                if let minutes {
                    (Text("\(exercises.count) exercises") + Text(verbatim: " · ~") + Text("\(minutes) min")).font(WatchType.caption).foregroundStyle(.secondary)
                }
                if let advice { WatchCoachLineView(line: advice) }
                Button { plannedStrengthSession = watchManager.todayPlan?.sessions.first(where: \.isStrength) } label: { Label("Start", systemImage: "play.fill") }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.startPlanned")
            }
        case .plannedCardio(let sessionID, let title, let detail, let advice):
            heroContainer(colors: [Color(red: 0.05, green: 0.25, blue: 0.3), Color(red: 0.02, green: 0.08, blue: 0.1)]) {
                Text("Today").font(WatchType.captionBold).foregroundStyle(.teal)
                Text(title).font(WatchType.bodyBold)
                if !detail.isEmpty { Text(detail).font(WatchType.caption).foregroundStyle(.secondary) }
                if let advice { WatchCoachLineView(line: advice) }
                Button {
                    if let session = watchManager.todayPlan?.sessions.first(where: { $0.id == sessionID }) {
                        startPlannedCardio(session)
                    }
                } label: { Label("Start", systemImage: "play.fill") }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.startPlannedCardio")
            }
        case .restDay(let advice):
            heroContainer(gradient: WatchTone.restGradient) {
                Label("Rest day", systemImage: "bed.double.fill").font(WatchType.bodyBold)
                if let advice { WatchCoachLineView(line: advice) }
                Text("Recovery supports progress.").font(WatchType.caption).foregroundStyle(.secondary)
                Button("Start another workout") { startingQuickLift = true }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    .accessibilityHint(Text("Choose strength or cardio"))
                    .accessibilityIdentifier("watch.rest.startAnother")
            }
        case .unplanned:
            EmptyView()

        }
    }

    private func heroContainer<Content: View>(colors: [Color], @ViewBuilder _ content: () -> Content) -> some View {
        heroContainer(gradient: LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing), content)
    }

    private func heroContainer<Content: View>(gradient: LinearGradient, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4, content: content)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("watch.todayHero")
    }

    @ViewBuilder
    private var plannedStrengthDestination: some View {
        if let session = plannedStrengthSession {
            WatchStrengthView(
                title: session.label.isEmpty ? "Strength" : session.label,
                plannedExerciseNames: session.exerciseNames,
                repLadder: session.repLadder,
                planPayload: session.planPayload,
                plannedDurationSeconds: session.durationMinutes.map { TimeInterval($0 * 60) },
                scheduledWorkoutID: session.scheduledWorkoutID,
                occurrenceDayKey: session.occurrenceDayKey)
        }
    }

    var resumableStrengthSession: WorkoutSession? {
        resumableSessions.first(where: \.isResumable)
    }
}
