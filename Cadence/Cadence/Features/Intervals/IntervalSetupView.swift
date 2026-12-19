import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct IntervalSetupView: View {
    let type: WorkoutType
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?
    let onSelect: (IntervalPlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var selectedID: String = ""
    @State private var infoPreset: Preset?

    // Custom builder params.
    @State private var rounds: Int
    @State private var workSec: Int
    @State private var restSec: Int
    @State private var warmupMin = 5
    @State private var cooldownMin = 5

    // Settings from lastIntervalSettings
    @State private var preWorkoutCountdown: Int
    @State private var intervalColorBlind: Bool
    @State private var spokenCues: Bool
    @State private var useHR: Bool

    init(type: WorkoutType,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil,
         onSelect: @escaping (IntervalPlan) -> Void) {
        self.type = type
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        self.onSelect = onSelect
        if type == .boxing {
            let defaults = BoxingIntervalPolicy.phoneDefaults
            _rounds = State(initialValue: defaults.rounds)
            _workSec = State(initialValue: defaults.workSeconds)
            _restSec = State(initialValue: defaults.restSeconds)
        } else {
            _rounds = State(initialValue: 8)
            _workSec = State(initialValue: 30)
            _restSec = State(initialValue: 30)
        }
        let ws = WorkoutSettings.default
        _preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        _intervalColorBlind = State(initialValue: ws.intervalColorBlind)
        _spokenCues = State(initialValue: ws.spokenCues)
        _useHR = State(initialValue: ws.useHRMonitoring)
    }

    private struct Preset: Identifiable { let id: String; let title: String; let subtitle: String; let description: String; let citationIds: [String]; let make: () -> IntervalPlan }

    private var presets: [Preset] {
        if type == .boxing { return [] }
        return [
            Preset(id: "tabata", title: String(localized: "Tabata"), subtitle: CadenceWorkoutFeatures.HIITProtocol.tabata.subtitle,
                   description: String(localized: "Developed by Prof. Izumi Tabata for Olympic speed skaters. 20 s of all-out work alternates with 10 s of rest across 8 rounds — just 4 minutes of high-intensity intervals that improve both anaerobic capacity and VO₂max."),
                   citationIds: ["tabata1996"]) { .tabata() },
            Preset(id: "norwegian", title: String(localized: "Norwegian 4×4"), subtitle: CadenceWorkoutFeatures.HIITProtocol.norwegian4x4.subtitle,
                   description: String(localized: "Four 4-minute work intervals at ~90–95 % HRmax separated by 3-minute active recovery periods. This protocol is one of the best-researched methods for improving VO₂max in healthy adults."),
                   citationIds: ["hiitVo2max"]) { .norwegian4x4() },
            Preset(id: "gibala", title: String(localized: "Gibala"), subtitle: CadenceWorkoutFeatures.HIITProtocol.gibala.subtitle,
                   description: String(localized: "Named after Martin Gibala's sprint-interval research. 60 s of hard work alternates with 60 s of recovery for 8 rounds, totalling ~20 min. Produces metabolic adaptations comparable to much longer moderate-intensity training."),
                   citationIds: ["gibala2006"]) { .gibala() },
            Preset(id: "sit", title: "SIT (Wingate)", subtitle: CadenceWorkoutFeatures.HIITProtocol.sit.subtitle,
                   description: String(localized: "Four 30 s all-out Wingate sprints with 4-minute passive recovery per round. Sprint-interval training (SIT) is a potent but demanding protocol — best reserved for experienced exercisers comfortable with maximal effort."),
                   citationIds: ["wingateTest", "slothSIT2013"]) { .sit() },
            Preset(id: "ten", title: "10-20-30", subtitle: CadenceWorkoutFeatures.HIITProtocol.tenTwentyThirty.subtitle,
                   description: "30 s low / 20 s moderate / 10 s sprint — 5 cycles per set across 3 sets with recovery between. This stepping pattern reduced training volume by ~50 % while improving 5 km race performance and cardiovascular health markers.",
                   citationIds: ["gunnarsson1020302012"]) { .tenTwentyThirty() },
            Preset(id: "rehit", title: "REHIT", subtitle: CadenceWorkoutFeatures.HIITProtocol.rehit.subtitle,
                   description: String(localized: "Reduced-Exertion HIIT — just 2 all-out 20 s sprints in a single 10-minute session. One of the lowest time-commitment protocols shown to improve insulin sensitivity and VO₂max in previously inactive adults."),
                   citationIds: ["metcalfeREHIT2012"]) { .rehit() },
            Preset(id: "gillen", title: "Gillen", subtitle: CadenceWorkoutFeatures.HIITProtocol.gillen.subtitle,
                   description: String(localized: "Stationary bicycle sprint-interval training (SIT): 2 min easy warm-up, three 20 s all-out sprints with 2 min easy recovery, then a 3 min cool-down — 10 minutes total. In a small trial of previously sedentary young men training three times a week for 12 weeks, it improved VO₂peak and cardiometabolic health similarly to moderate continuous cycling despite far less exercise time. All-out effort: opt-in, not for unprepared users, and distinct from REHIT."),
                   citationIds: ["gillenSIT2016"]) { .gillen() },
        ]
    }

    private func customPlan() -> IntervalPlan {
        if type == .boxing {
            return BoxingIntervalPolicy.plan(rounds: rounds, workSeconds: workSec,
                                             restSeconds: restSec,
                                             warmupMinutes: warmupMin,
                                             cooldownMinutes: cooldownMin)
        }
        return .custom(name: "HIIT",
                       warmup: TimeInterval(warmupMin * 60), rounds: rounds,
                       work: TimeInterval(workSec), rest: TimeInterval(restSec),
                       cooldown: TimeInterval(cooldownMin * 60))
    }
    private var customSubtitle: String {
        let minutes = max(1, Int((customPlan().totalDuration / 60).rounded()))
        return "~ \(minutes) min"
    }
    func selectedPlan() -> IntervalPlan {
        if type == .boxing { return customPlan() }
        if selectedID == "custom" { return customPlan() }
        return (presets.first { $0.id == selectedID } ?? presets[0]).make()
    }

    var body: some View {
        NavigationStack {
            List {
                if type == .hiit {
                    Section("Presets") {
                        ForEach(presets) { p in
                            row(p.id, p.title, p.subtitle)
                        }
                    }
                }
                Section(sectionTitle) {
                    Stepper("Rounds: \(rounds)", value: $rounds, in: BoxingIntervalPolicy.roundRange)
                        .accessibilityIdentifier("interval.custom.rounds")
                    Stepper("Fighting: \(formatMinSec(workSec))", value: $workSec, in: BoxingIntervalPolicy.workRange, step: stepSize)
                    Stepper("Rest: \(restSec) sec", value: $restSec, in: BoxingIntervalPolicy.restRange, step: stepSize)
                    Stepper("Warm-up: \(warmupMin) min", value: $warmupMin, in: 0...20)
                    Stepper("Cool-down: \(cooldownMin) min", value: $cooldownMin, in: 0...20)
                    if type == .hiit {
                        rowLabel("custom", String(localized: "Custom"), customSubtitle)
                    }
                }

                Section {
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("interval.countdown")
                }

                Section {
                    Toggle("Color-blind palette", isOn: $intervalColorBlind)
                        .accessibilityIdentifier("interval.colorBlind")
                    Toggle("Spoken announcements", isOn: $spokenCues)
                        .accessibilityIdentifier("interval.spokenCues")
                } header: {
                    Text("Display & Audio")
                }

                Section {
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("interval.hrToggle")
                } footer: {
                    Text("Connect a Bluetooth chest strap before the workout starts.")
                        .foregroundStyle(CadenceTheme.textSecondary)
                }

                Section {
                    ScheduleWorkoutSection(
                        title: scheduleTitle,
                        payloadData: schedulePayloadData,
                        payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                        defaultDurationMinutes: scheduleDefaultMinutes,
                        hasDurationEstimate: selectedPlan().totalDuration > 0,
                        initialDate: scheduleOnly ? initialScheduleDate : nil,
                        forcedOn: scheduleOnly,
                        onSaved: scheduleOnly ? { onScheduled?() } : nil)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !scheduleOnly {
                    CadenceBottomBar {
                        CadenceActionButton(title: String(localized: "START"),
                                            systemImage: "play.fill") {
                            saveAndStart()
                        }
                        .accessibilityIdentifier("interval.start")
                    }
                }
            }
            .navigationTitle(type.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $infoPreset) { preset in
                IntervalPresetInfoView(
                    title: preset.title,
                    subtitle: preset.subtitle,
                    description: preset.description,
                    citationIds: preset.citationIds,
                    plan: preset.make(),
                    onClose: { infoPreset = nil })
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }.accessibilityIdentifier("interval.cancel")
                }
            }
            .onAppear {
                loadSettings()
                if selectedID.isEmpty, !presets.isEmpty { selectedID = presets[0].id }
            }
        }
    }

    private func loadSettings() {
        let ws = settings.lastIntervalSettings
        preWorkoutCountdown = ws.preWorkoutCountdown
        intervalColorBlind = ws.intervalColorBlind
        spokenCues = ws.spokenCues
        useHR = ws.useHRMonitoring
    }

    private func saveAndStart() {
        let ws = WorkoutSettings(
            restSeconds: settings.lastIntervalSettings.restSeconds,
            autoStartRest: settings.lastIntervalSettings.autoStartRest,
            preWorkoutCountdown: preWorkoutCountdown,
            autoEndOnIdle: settings.lastIntervalSettings.autoEndOnIdle,
            idleTimeoutMinutes: settings.lastIntervalSettings.idleTimeoutMinutes,
            plateRounding: settings.lastIntervalSettings.plateRounding,
            gpsHighAccuracy: settings.lastIntervalSettings.gpsHighAccuracy,
            autoPause: settings.lastIntervalSettings.autoPause,
            intervalColorBlind: intervalColorBlind,
            spokenCues: spokenCues,
            warmupMinutes: warmupMin,
            cooldownMinutes: cooldownMin,
            useHRMonitoring: useHR
        )
        settings.lastIntervalSettings = ws
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.intervalColorBlind = intervalColorBlind
        settings.spokenCues = spokenCues
        settings.useHRMonitoring = useHR

        onSelect(selectedPlan())
        dismiss()
    }

    private var sectionTitle: String { type == .boxing ? String(localized: "Details") : String(localized: "Custom") }
    private var stepSize: Int { type == .boxing ? BoxingIntervalPolicy.phoneStepSeconds : 5 }

    private func formatMinSec(_ totalSec: Int) -> String {
        "\(totalSec / 60):\(String(format: "%02d", totalSec % 60))"
    }

    private func row(_ id: String, _ title: String, _ subtitle: String) -> some View {
        let selected = selectedID == id
        return HStack(spacing: CadenceTheme.rowGap) {
            Button { selectedID = id } label: {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("interval.preset.\(id)")
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let preset = presets.first(where: { $0.id == id }) {
                Button {
                    infoPreset = preset
                } label: {
                    Image(systemName: "info.circle")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("About \(preset.title)")
            }
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selected ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, selected ? 12 : 0)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(CadenceTheme.accent.opacity(0.12))
            }
        }
    }

    private func rowLabel(_ id: String, _ title: String, _ subtitle: String) -> some View {
        let selected = selectedID == id
        return Button { selectedID = id } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(subtitle)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("interval.preset.\(id)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}

struct IntervalLaunch: Identifiable {
    let id = UUID()
    let plan: IntervalPlan
    let saveType: CardioType
    var captureHR: Bool = false
    var usesGPS: Bool = false
    var goalMeters: Double?
    var customTitle: String?
    /// Reopened minimized session: keep the authoritative GPS/HR recorder.
    var recorder: CadencePhoneFeatures.CardioRecorder?
}
