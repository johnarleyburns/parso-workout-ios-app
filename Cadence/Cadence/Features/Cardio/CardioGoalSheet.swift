import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
struct CardioGoalSheet: View {
    let type: CardioType
    let recommendation: CoachSession?
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?
    let onStart: (_ goalMeters: Double?, _ indoors: Bool,
                  _ mode: CardioTrainingMode, _ intervalProtocolID: String) -> Void
    /// Redesigned start handoff carrying the edited selection (type, custom
    /// title, interval plan, optional warm-up/cool-down durations).
    let onStartSelection: ((_ type: CardioType, _ customTitle: String?,
                            _ goalMeters: Double?, _ indoors: Bool,
                            _ mode: CardioTrainingMode,
                            _ interval: CardioIntervalSelection,
                            _ warmupMinutes: Int, _ cooldownMinutes: Int,
                            _ estimatedIntensity: EstimatedCardioIntensity?) -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var selectedType: CardioType
    @State private var selectedGoalMeters: Double?
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)
    @State private var preWorkoutCountdown: Int
    @State private var gpsHighAccuracy: Bool
    @State private var autoPause: Bool
    @State private var useHR: Bool
    @State private var indoors: Bool
    @State private var warmupEnabled = false
    @State private var cooldownEnabled = false
    @State private var warmupMinutes: Int
    @State private var cooldownMinutes: Int
    @State private var customTitle: String?
    @State private var estimatedIntensity: EstimatedCardioIntensity?
    @State private var hrConnected = false
    @State private var showingActivities = false
    @State private var showingGoal = false
    @State private var showingHR = false
    @State private var showingOptions = false
    @State private var showingWarmup = false
    @State private var showingCooldown = false
    @State private var showingCustomActivity = false
    init(type: CardioType,
         recommendation: CoachSession? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil,
         onStartSelection: ((_ type: CardioType, _ customTitle: String?,
                             _ goalMeters: Double?, _ indoors: Bool,
                             _ mode: CardioTrainingMode,
                             _ interval: CardioIntervalSelection,
                             _ warmupMinutes: Int, _ cooldownMinutes: Int,
                             _ estimatedIntensity: EstimatedCardioIntensity?) -> Void)? = nil,
         onStart: @escaping (Double?, Bool, CardioTrainingMode, String) -> Void) {
        self.type = type
        self.recommendation = recommendation
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        self.onStartSelection = onStartSelection
        self.onStart = onStart
        let ws = WorkoutSettings.default
        _selectedType = State(initialValue: type)
        _preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        _gpsHighAccuracy = State(initialValue: ws.gpsHighAccuracy)
        _autoPause = State(initialValue: ws.autoPause)
        _useHR = State(initialValue: ws.useHRMonitoring)
        _indoors = State(initialValue: !type.usesGPS)
        _warmupMinutes = State(initialValue: max(1, ws.warmupMinutes))
        _cooldownMinutes = State(initialValue: max(1, ws.cooldownMinutes))
    }
    private var usesGPS: Bool { selectedType.usesGPS }
    private var hero: RedesignCardioStartHero {
        if let recommendation {
            let title = recommendation.title
            let detail = recommendation.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            return RedesignCardioStartHero(
                title: title.isEmpty
                    ? RedesignCardioStartPresenter.activityTitle(for: selectedType)
                    : title,
                detail: detail.isEmpty ? nil : detail,
                rationale: nil)
        }
        return RedesignCardioStartPresenter.hero(
            type: selectedType, suggestion: nil, suggestedMinutes: nil)
    }
    private var heroCitationIDs: [String] {
        recommendation?.citationIds ?? []
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    topBar
                    Text("Cardio")
                        .cadenceFont(.screenTitle)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("cardioStart.title")
                    RedesignHeroCard(
                        title: hero.title, detail: hero.detail, rationale: hero.rationale,
                        citationIDs: heroCitationIDs,
                        tint: CadenceTheme.cardio, showsAction: false, isPlain: true,
                        action: saveAndStart)
                    CardioModeSelectionView(mode: $mode, interval: $interval)
                    if scheduleOnly { scheduleSection }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !scheduleOnly {
                    CadencePrimaryButton(title: "Start", tint: CadenceTheme.cardio) {
                        Haptics.selection()
                        saveAndStart()
                    }
                    .accessibilityIdentifier("cardioStart.start")
                    .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingOptions) { optionsSheet }
            .onAppear { loadSettings() }
        }
        .accessibilityIdentifier("cardioStart.screen")
    }
    private var topBar: some View {
        HStack {
            CadenceCircleButton(systemImage: "chevron.down", label: "Close",
                                accessibilityIdentifier: "cardioStart.close") {
                dismiss()
            }
            Spacer(minLength: 0)
            CadenceCircleButton(systemImage: "slider.horizontal.3", label: "Options",
                                accessibilityIdentifier: "cardioStart.options") {
                showingOptions = true
            }
        }
    }
    private var rowsCard: some View {
        RedesignGroupedCard {
            RedesignValueRow(
                title: "Activity",
                value: activityValue,
                showsChevron: !scheduleOnly,
                identifier: "cardioStart.activity") {
                    showingActivities = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Warm-up",
                value: RedesignCardioStartPresenter.phaseValue(
                    enabled: warmupEnabled, minutes: warmupMinutes),
                identifier: "cardioStart.warmup") {
                    showingWarmup = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Cool-down",
                value: RedesignCardioStartPresenter.phaseValue(
                    enabled: cooldownEnabled, minutes: cooldownMinutes),
                identifier: "cardioStart.cooldown") {
                    showingCooldown = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Heart rate",
                value: hrConnected ? String(localized: "Connected")
                                   : String(localized: "Connect"),
                identifier: "cardioStart.heartRate") {
                    showingHR = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Goal",
                value: RedesignCardioStartPresenter.goalValue(
                    meters: indoors ? nil : selectedGoalMeters),
                identifier: "cardioStart.goal") {
                    showingGoal = true
                }
        }
    }
    private var activityValue: String {
        if selectedType == .other, let customTitle, !customTitle.isEmpty {
            return customTitle
        }
        return RedesignCardioStartPresenter.activityValue(
            type: selectedType, indoor: indoors)
    }
    @ViewBuilder
    private var scheduleSection: some View {
        ScheduleWorkoutSection(
            title: scheduleTitle,
            payloadData: schedulePayloadData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            defaultDurationMinutes: scheduleDefaultMinutes,
            hasDurationEstimate: hasScheduleEstimate,
            initialDate: scheduleOnly ? initialScheduleDate : nil,
            forcedOn: scheduleOnly,
            onSaved: scheduleOnly ? { onScheduled?() } : nil)
    }
    private var optionsSheet: some View {
        NavigationStack {
            Form {
                Section {
                    rowsCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section {
                    if usesGPS {
                        Menu {
                            Button("Indoors") { indoors = true }
                                .accessibilityIdentifier("goal.indoors")
                            Button("Outdoors — use GPS") { indoors = false }
                                .accessibilityIdentifier("goal.outdoors")
                        } label: {
                            HStack(spacing: CadenceTheme.rowTextGap) {
                                Label("Indoors/Outdoors",
                                      systemImage: indoors ? "house.fill" : "location.fill")
                                Spacer(minLength: 8)
                                Text(indoors ? "Indoors" : "Outdoors")
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                Image(systemName: "chevron.up.chevron.down")
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .accessibilityHidden(true)
                            }
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        }
                        .cadenceStableMenu()
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("goal.indoorsOutdoors")
                    }
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("goal.countdown")
                }
                if usesGPS && !indoors {
                    Section("GPS") {
                        Toggle("High-accuracy GPS", isOn: $gpsHighAccuracy)
                            .accessibilityIdentifier("goal.gpsHighAccuracy")
                        Toggle("Auto-pause inactive cardio", isOn: $autoPause)
                            .accessibilityIdentifier("goal.autoPause")
                    }
                }
                Section {
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("goal.hrToggle")
                }
                Section {
                    scheduleSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle("Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceCircleButton(systemImage: "chevron.down", label: "Close") {
                        showingOptions = false
                    }
                }
            }
            .sheet(isPresented: $showingActivities) {
                NavigationStack {
                    CardioAllActivitiesView(
                        selectedType: selectedType,
                        onSelect: { type in
                            selectedType = type
                            if !type.usesGPS { indoors = true }
                            showingActivities = false
                        },
                        onCustom: {
                            showingActivities = false
                            Task { @MainActor in
                                await Task.yield()
                                showingCustomActivity = true
                            }
                        },
                        onClose: { showingActivities = false })
                }
            }
            .sheet(isPresented: $showingCustomActivity) {
                NavigationStack {
                    OtherCardioEntryView(onStart: { description, gps, mode, protocolID in
                        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
                        customTitle = trimmed.isEmpty ? nil : trimmed
                        selectedType = .other
                        indoors = !gps
                        self.mode = mode
                        interval.select(protocolID)
                        showingCustomActivity = false
                    })
                }
            }
            .sheet(isPresented: $showingGoal) {
                CardioGoalPickerView(type: selectedType, selectedGoalMeters: $selectedGoalMeters,
                                     onClose: { showingGoal = false })
            }
            .sheet(isPresented: $showingHR) {
                HRConnectView(workoutType: selectedType,
                              showsIntensityEstimate: true) { hasHR, estimate in
                    hrConnected = hasHR
                    if hasHR { useHR = true }
                    estimatedIntensity = hasHR ? nil : estimate
                    showingHR = false
                }
            }
            .sheet(isPresented: $showingWarmup) {
                CardioPhaseDurationSheet(title: "Warm-up", isEnabled: $warmupEnabled,
                                         minutes: $warmupMinutes,
                                         onClose: { showingWarmup = false })
            }
            .sheet(isPresented: $showingCooldown) {
                CardioPhaseDurationSheet(title: "Cool-down", isEnabled: $cooldownEnabled,
                                         minutes: $cooldownMinutes,
                                         onClose: { showingCooldown = false })
            }
        }
    }
    private var scheduleTitle: String {
        let base: String
        if selectedType == .other, let customTitle, !customTitle.isEmpty {
            base = customTitle
        } else {
            base = RedesignCardioStartPresenter.activityTitle(for: selectedType)
        }
        if mode == .intervals {
            return "\(base) · \(interval.title)"
        }
        return base
    }
    private var schedulePayloadData: Data {
        (try? ScheduledWorkoutStore.encode(cardioType: selectedType,
                                           title: scheduleTitle)) ?? Data()
    }
    private var hasScheduleEstimate: Bool {
        if mode == .intervals { return interval.plan.totalDuration > 0 }
        return (recommendation?.durationMinutes ?? 0) > 0
    }
    private var scheduleDefaultMinutes: Int {
        if mode == .intervals {
            return ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: interval.plan)
        }
        return ScheduledWorkoutDefaults.minutes(estimate: recommendation?.durationMinutes)
    }
    private func loadSettings() {
        let ws = settings.lastCardioSettings
        preWorkoutCountdown = ws.preWorkoutCountdown
        gpsHighAccuracy = ws.gpsHighAccuracy
        autoPause = ws.autoPause
        useHR = ws.useHRMonitoring
        interval = settings.cardioIntervalSelection
        warmupMinutes = max(1, ws.warmupMinutes)
        cooldownMinutes = max(1, ws.cooldownMinutes)
    }
    private func saveAndStart() {
        let ws = WorkoutSettings(
            restSeconds: settings.lastCardioSettings.restSeconds,
            autoStartRest: settings.lastCardioSettings.autoStartRest,
            preWorkoutCountdown: preWorkoutCountdown,
            autoEndOnIdle: settings.lastCardioSettings.autoEndOnIdle,
            idleTimeoutMinutes: settings.lastCardioSettings.idleTimeoutMinutes,
            plateRounding: settings.lastCardioSettings.plateRounding,
            gpsHighAccuracy: gpsHighAccuracy,
            autoPause: autoPause,
            intervalColorBlind: settings.lastCardioSettings.intervalColorBlind,
            spokenCues: settings.lastCardioSettings.spokenCues,
            warmupMinutes: warmupMinutes,
            cooldownMinutes: cooldownMinutes,
            useHRMonitoring: useHR
        )
        settings.lastCardioSettings = ws
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.gpsHighAccuracy = gpsHighAccuracy
        settings.autoPause = autoPause
        settings.useHRMonitoring = useHR
        let goal = (usesGPS && !indoors) ? selectedGoalMeters : nil
        let warmup = warmupEnabled ? warmupMinutes : 0
        let cooldown = cooldownEnabled ? cooldownMinutes : 0
        dismiss()
        if let onStartSelection {
            onStartSelection(selectedType, customTitle, goal, indoors, mode,
                             interval, warmup, cooldown, estimatedIntensity)
        } else {
            onStart(goal, indoors, mode, interval.protocolID)
        }
    }
}
