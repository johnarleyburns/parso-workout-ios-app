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

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var customKm = ""
    @State private var preWorkoutCountdown: Int
    @State private var gpsHighAccuracy: Bool
    @State private var autoPause: Bool
    @State private var useHR: Bool
    @State private var indoors = true
    @State private var selectedGoalMeters: Double?
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)

    private let presets: [(label: String, meters: Double)] = [
        ("5K", 5000), ("10K", 10000), (String(localized: "Half Marathon"), 21097), (String(localized: "Marathon"), 42195),
    ]

    init(type: CardioType,
         recommendation: CoachSession? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil,
         onStart: @escaping (Double?, Bool, CardioTrainingMode, String) -> Void) {
        self.type = type
        self.recommendation = recommendation
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        self.onStart = onStart
        let ws = WorkoutSettings.default
        self._preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        self._gpsHighAccuracy = State(initialValue: ws.gpsHighAccuracy)
        self._autoPause = State(initialValue: ws.autoPause)
        self._useHR = State(initialValue: ws.useHRMonitoring)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let recommendation {
                    Section("Personalized cardio") {
                        Text(recommendation.title).font(CadenceType.bodySemibold)
                        Text(recommendation.subtitle).foregroundStyle(.secondary)
                        CoachSourcesLink(citationIds: recommendation.citationIds,
                                         identifier: "goal.recommendation.science")
                    }
                }
                Section {
                    if !scheduleOnly {
                        Button {
                            saveAndStart()
                        } label: {
                            Label("Start \(type.displayName)", systemImage: "play.fill")
                                .font(CadenceType.bodySemibold)
                                .frame(maxWidth: .infinity)
                        }
                        .cadenceGlassButton(prominent: true, tint: .green)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .accessibilityIdentifier("goal.none")
                        .listRowBackground(Color.clear)
                        .accessibilityHint(mode == .steady
                                           ? "Starts steady state \(type.displayName)"
                                           : "Starts \(interval.title) intervals for \(type.displayName)")
                    }

                    Menu {
                        Button("Indoors") { indoors = true }
                            .accessibilityIdentifier("goal.indoors")
                        Button("Outdoors — use GPS") { indoors = false }
                            .accessibilityIdentifier("goal.outdoors")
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
                        .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("goal.indoorsOutdoors")
                    .listRowBackground(Color.clear)
                }
                CardioModeSelectionView(mode: $mode, interval: $interval)
                Section {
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
                if !indoors {
                    Section("Distance goal") {
                        ForEach(presets, id: \.label) { preset in
                            Button {
                                selectedGoalMeters = preset.meters
                            } label: {
                                HStack {
                                    Text(preset.label)
                                    Spacer()
                                    if selectedGoalMeters == preset.meters {
                                        Image(systemName: "checkmark").foregroundStyle(.tint)
                                    }
                                    Text(Format.distance(preset.meters)).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityIdentifier("goal.preset.\(preset.label)")
                        }
                    }
                    Section("Custom (km)") {
                        HStack {
                            TextField("e.g. 7.5", text: $customKm)
                                .keyboardType(.decimalPad)
                                .accessibilityIdentifier("goal.customKm")
                            Button("Use") {
                                let km = Double(customKm.replacingOccurrences(of: ",", with: "."))
                                selectedGoalMeters = (km ?? 0) > 0 ? (km! * 1000) : nil
                            }
                            .disabled((Double(customKm.replacingOccurrences(of: ",", with: ".")) ?? 0) <= 0)
                            .accessibilityIdentifier("goal.customStart")
                        }
                    }
                }
                Section {
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("goal.countdown")
                }
                if !indoors {
                    Section {
                        Toggle("High-accuracy GPS", isOn: $gpsHighAccuracy)
                            .accessibilityIdentifier("goal.gpsHighAccuracy")
                        Toggle("Auto-pause inactive cardio", isOn: $autoPause)
                            .accessibilityIdentifier("goal.autoPause")
                    } header: {
                        Text("GPS")
                    } footer: {
                        Text("Pauses after 10 minutes without movement, heart-rate effort, or a tap. If you don't resume within 30 more minutes, the workout ends at that point, excluding the paused time. Manual pauses never end automatically; planned interval rests never pause.")
                    }
                }
                Section {
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("goal.hrToggle")
                } footer: {
                    Text("Connect a Bluetooth chest strap before the workout starts.")
                }
            }
            .navigationTitle("\(type.displayName) goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }.accessibilityIdentifier("goal.cancel")
                }
            }
            .onAppear { loadSettings() }
        }
    }

    private var scheduleTitle: String {
        if mode == .intervals {
            return "\(type.displayName) · \(interval.title)"
        }
        return type.displayName
    }

    private var schedulePayloadData: Data {
        (try? ScheduledWorkoutStore.encode(cardioType: type, title: scheduleTitle)) ?? Data()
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
            warmupMinutes: settings.lastCardioSettings.warmupMinutes,
            cooldownMinutes: settings.lastCardioSettings.cooldownMinutes,
            useHRMonitoring: useHR
        )
        settings.lastCardioSettings = ws
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.gpsHighAccuracy = gpsHighAccuracy
        settings.autoPause = autoPause
        settings.useHRMonitoring = useHR

        dismiss()
        onStart(indoors ? nil : selectedGoalMeters, indoors, mode, interval.protocolID)
    }
}
