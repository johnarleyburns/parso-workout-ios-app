import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct TimerCardioSetup: Identifiable {
    let id = UUID()
    let type: CardioType
    let suggestedMinutes: Int?
    var suggestion: CardioSuggestion? = nil
}

struct TimerCardioSetupView: View {
    let type: CardioType
    var suggestedMinutes: Int? = nil
    var suggestion: CardioSuggestion? = nil
    var scheduleOnly: Bool = false
    var initialScheduleDate: Date = Date()
    var onScheduled: (() -> Void)? = nil
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var started = false
    @State private var startedSwim = false
    @State private var preWorkoutCountdown: Int
    @State private var useHR: Bool
    @State private var indoors = true
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)
    @State private var intervalPlan: IntervalPlan?
    @State private var selectedType: CardioType
    @State private var customTitle: String?
    @State private var warmupEnabled = false
    @State private var cooldownEnabled = false
    @State private var warmupMinutes: Int
    @State private var cooldownMinutes: Int
    @State private var showingActivities = false
    @State private var showingCustomActivity = false
    @State private var showingHR = false
    @State private var showingWarmup = false
    @State private var showingCooldown = false
    @State private var showingOptions = false
    @State private var estimatedIntensity: EstimatedCardioIntensity?
    @State private var hrConnected = false

    init(type: CardioType, suggestedMinutes: Int? = nil,
         suggestion: CardioSuggestion? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil,
         onSaved: @escaping (CardioWorkout) -> Void = { _ in }) {
        self.type = type
        self.suggestedMinutes = suggestedMinutes
        self.suggestion = suggestion
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        self.onSaved = onSaved
        let ws = WorkoutSettings.default
        _preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        _useHR = State(initialValue: ws.useHRMonitoring)
        _selectedType = State(initialValue: type)
        _indoors = State(initialValue: !type.usesGPS)
        _warmupMinutes = State(initialValue: max(1, suggestion?.warmupMinutes ?? ws.warmupMinutes))
        _cooldownMinutes = State(initialValue: max(1, suggestion?.cooldownMinutes ?? ws.cooldownMinutes))
    }

    var body: some View {
        if let intervalPlan {
            IntervalView(plan: intervalPlan,
                         saveType: intervalPlan.name == "Boxing" ? .boxing : selectedType,
                         captureHR: settings.useHRMonitoring,
                         customTitle: customTitle,
                         estimatedIntensity: estimatedIntensity,
                         onSaved: onSaved)
        } else if startedSwim {
            SwimRecordView(estimatedIntensity: estimatedIntensity, onSaved: onSaved)
        } else if started {
            RecordCardioView(initialType: selectedType,
                             tracksGPS: selectedType.usesGPS ? !indoors : nil,
                             customTitle: customTitle,
                             captureHR: settings.useHRMonitoring,
                             estimatedIntensity: estimatedIntensity,
                             warmupMinutes: warmupEnabled ? warmupMinutes : 0,
                             cooldownMinutes: cooldownEnabled ? cooldownMinutes : 0,
                             onSaved: onSaved)
        } else {
            setupScreen
        }
    }

    private var hero: RedesignCardioStartHero {
        RedesignCardioStartPresenter.hero(
            type: selectedType, suggestion: suggestion, suggestedMinutes: suggestedMinutes)
    }

    private var setupScreen: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    HStack {
                        CadenceCircleButton(systemImage: "chevron.down", label: "Close",
                                            accessibilityIdentifier: "timerCardio.cancel") {
                            dismiss()
                        }
                        Spacer(minLength: 0)
                        CadenceCircleButton(systemImage: "slider.horizontal.3", label: "Options",
                                            accessibilityIdentifier: "timerCardio.options") {
                            showingOptions = true
                        }
                    }
                    Text("Cardio")
                        .cadenceFont(.screenTitle)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("timerCardio.title")
                    RedesignHeroCard(
                        title: hero.title,
                        detail: hero.detail,
                        rationale: hero.rationale,
                        citationIDs: suggestion?.citationIDs ?? [],
                        tint: CadenceTheme.cardio,
                        showsAction: false,
                        isPlain: true,
                        action: saveAndStart)
                    CardioModeCompactPicker(mode: $mode, interval: $interval)
                    if scheduleOnly {
                        scheduleSection
                    }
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
                    .accessibilityIdentifier("timerCardio.start")
                    .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingOptions) { optionsSheet }
            .onAppear { loadSettings() }
        }
        .accessibilityIdentifier("timerCardio.screen")
    }

    private var rowsCard: some View {
        RedesignGroupedCard {
            RedesignValueRow(
                title: "Activity",
                value: activityValue,
                showsChevron: !scheduleOnly,
                identifier: "timerCardio.activity") {
                    showingActivities = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Warm-up",
                value: RedesignCardioStartPresenter.phaseValue(
                    enabled: warmupEnabled, minutes: warmupMinutes),
                identifier: "timerCardio.warmup") {
                    showingWarmup = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Cool-down",
                value: RedesignCardioStartPresenter.phaseValue(
                    enabled: cooldownEnabled, minutes: cooldownMinutes),
                identifier: "timerCardio.cooldown") {
                    showingCooldown = true
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Heart rate",
                value: hrConnected ? String(localized: "Connected")
                                   : String(localized: "Connect"),
                identifier: "timerCardio.heartRate") {
                    showingHR = true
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
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("timerCardio.countdown")
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("timerCardio.hrToggle")
                }
                if selectedType.usesGPS {
                    Section {
                        Menu {
                            Button("Indoors") { indoors = true }
                                .accessibilityIdentifier("timerCardio.indoors")
                            Button("Outdoors — use GPS") { indoors = false }
                                .accessibilityIdentifier("timerCardio.outdoors")
                        } label: {
                            HStack {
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
                        .accessibilityIdentifier("timerCardio.indoorsOutdoors")
                    }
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
            .sheet(isPresented: $showingHR) {
                HRConnectView(workoutType: selectedType,
                              showsIntensityEstimate: true) { hasHR, estimate in
                    hrConnected = hasHR
                    if hasHR { useHR = true }
                    if let estimate { estimatedIntensity = estimate }
                    showingHR = false
                }
            }
            .sheet(isPresented: $showingWarmup) {
                CardioPhaseDurationSheet(title: "Warm-up",
                                         isEnabled: $warmupEnabled,
                                         minutes: $warmupMinutes,
                                         onClose: { showingWarmup = false })
            }
            .sheet(isPresented: $showingCooldown) {
                CardioPhaseDurationSheet(title: "Cool-down",
                                         isEnabled: $cooldownEnabled,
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
        return (suggestion?.durationMinutes ?? suggestedMinutes ?? 0) > 0
    }

    private var scheduleDefaultMinutes: Int {
        if mode == .intervals {
            return ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: interval.plan)
        }
        return ScheduledWorkoutDefaults.minutes(
            estimate: suggestion?.durationMinutes ?? suggestedMinutes)
    }

    private func loadSettings() {
        let ws = settings.lastCardioSettings
        preWorkoutCountdown = ws.preWorkoutCountdown
        useHR = ws.useHRMonitoring
        interval = settings.cardioIntervalSelection
    }

    private func saveAndStart() {
        let ws = WorkoutSettings(
            restSeconds: settings.lastCardioSettings.restSeconds,
            autoStartRest: settings.lastCardioSettings.autoStartRest,
            preWorkoutCountdown: preWorkoutCountdown,
            autoEndOnIdle: settings.lastCardioSettings.autoEndOnIdle,
            idleTimeoutMinutes: settings.lastCardioSettings.idleTimeoutMinutes,
            plateRounding: settings.lastCardioSettings.plateRounding,
            gpsHighAccuracy: settings.lastCardioSettings.gpsHighAccuracy,
            autoPause: settings.lastCardioSettings.autoPause,
            intervalColorBlind: settings.lastCardioSettings.intervalColorBlind,
            spokenCues: settings.lastCardioSettings.spokenCues,
            warmupMinutes: warmupMinutes,
            cooldownMinutes: cooldownMinutes,
            useHRMonitoring: useHR
        )
        settings.lastCardioSettings = ws
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.useHRMonitoring = useHR
        if mode == .intervals {
            settings.lastIntervalProtocolID = interval.protocolID
            intervalPlan = interval.plan
        } else if selectedType == .swim {
            startedSwim = true
        } else {
            started = true
        }
    }
}
