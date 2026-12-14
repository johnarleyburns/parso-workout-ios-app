import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct TimerCardioSetup: Identifiable {
    let id = UUID()
    let type: CardioType
    let suggestedMinutes: Int?
}

struct TimerCardioSetupView: View {
    let type: CardioType
    var suggestedMinutes: Int? = nil
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var started = false
    @State private var preWorkoutCountdown: Int
    @State private var useHR: Bool
    @State private var indoors = true
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)
    @State private var intervalPlan: IntervalPlan?

    init(type: CardioType, suggestedMinutes: Int? = nil,
         onSaved: @escaping (CardioWorkout) -> Void = { _ in }) {
        self.type = type
        self.suggestedMinutes = suggestedMinutes
        self.onSaved = onSaved
        let ws = WorkoutSettings.default
        self._preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        self._useHR = State(initialValue: ws.useHRMonitoring)
    }

    var body: some View {
        if let intervalPlan {
            IntervalView(plan: intervalPlan, saveType: type,
                         captureHR: settings.useHRMonitoring,
                         onSaved: onSaved)
        } else if started {
            RecordCardioView(initialType: type, tracksGPS: type.usesGPS ? !indoors : nil,
                             captureHR: settings.useHRMonitoring, onSaved: onSaved)
        } else {
            setupScreen
        }
    }

    private var setupScreen: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: type.symbol).scaledSystemFont(64, relativeTo: .largeTitle).foregroundStyle(.tint)
                Text(type.displayName).font(CadenceType.title)

                if let suggestedMinutes {
                    Label("Coach suggests \(suggestedMinutes) min", systemImage: "clock")
                        .font(CadenceType.body).foregroundStyle(.secondary)
                        .accessibilityIdentifier("timerCardio.suggested")
                }

                CardioModeCompactPicker(mode: $mode, interval: $interval)

                HStack {
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("timerCardio.countdown")
                }

                HStack {
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("timerCardio.hrToggle")
                }

                Button {
                    saveAndStart()
                } label: {
                    Label(mode == .intervals ? "Start \(interval.title)" : "Start \(type.displayName)",
                          systemImage: "play.fill")
                        .font(CadenceType.title).frame(maxWidth: .infinity, minHeight: 56)
                }
                .cadenceGlassButton(prominent: true, tint: .green)
                .accessibilityIdentifier("timerCardio.start")


                if type.usesGPS {
                    Menu {
                        Button("Indoors") { indoors = true }
                            .accessibilityIdentifier("timerCardio.indoors")
                        Button("Outdoors — use GPS") { indoors = false }
                            .accessibilityIdentifier("timerCardio.outdoors")
                    } label: {
                        HStack {
                            Label("Indoors/Outdoors", systemImage: indoors ? "house.fill" : "location.fill")
                            Spacer()
                            Text(indoors ? "Indoors" : "Outdoors")
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(CadenceType.captionSemibold)
                                .foregroundStyle(.secondary)
                        }
                        .font(CadenceType.bodySemibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("timerCardio.indoorsOutdoors")
                }

                Spacer()
            }
            .padding()
            .navigationTitle("\(type.displayName) setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }.accessibilityIdentifier("timerCardio.cancel")
                }
            }
            .onAppear { loadSettings() }
        }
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
            warmupMinutes: settings.lastCardioSettings.warmupMinutes,
            cooldownMinutes: settings.lastCardioSettings.cooldownMinutes,
            useHRMonitoring: useHR
        )
        settings.lastCardioSettings = ws
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.useHRMonitoring = useHR
        if mode == .intervals {
            settings.lastIntervalProtocolID = interval.protocolID
            intervalPlan = interval.plan
        } else {
            started = true
        }
    }
}
