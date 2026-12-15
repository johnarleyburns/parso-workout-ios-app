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
            _rounds = State(initialValue: 8)
            _workSec = State(initialValue: 180)
            _restSec = State(initialValue: 60)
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
        .custom(name: type == .boxing ? "Boxing" : "HIIT",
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
            VStack(spacing: 0) {
                List {
                    if type == .hiit {
                        Section("Presets") {
                            ForEach(presets) { p in
                                row(p.id, p.title, p.subtitle)
                            }
                        }
                    }
                    Section(sectionTitle) {
                        Stepper("Warm-up: \(warmupMin) min", value: $warmupMin, in: 0...20)
                        Stepper("Rounds: \(rounds)", value: $rounds, in: 1...30)
                            .accessibilityIdentifier("interval.custom.rounds")
                        Stepper("Fighting: \(formatMinSec(workSec))", value: $workSec, in: 10...600, step: stepSize)
                        Stepper("Rest: \(restSec) sec", value: $restSec, in: 0...300, step: stepSize)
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

                if !scheduleOnly {
                    Button {
                        saveAndStart()
                    } label: {
                        Label("START", systemImage: "play.fill")
                            .font(CadenceType.title)
                            .frame(maxWidth: .infinity)
                    }
                    .cadenceGlassButton(prominent: true, tint: .green)
                    .padding()
                    .accessibilityIdentifier("interval.start")
                }
            }
            .navigationTitle(type.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $infoPreset) { preset in
                presetInfoView(preset)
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
    private var stepSize: Int { type == .boxing ? 30 : 5 }

    private func formatMinSec(_ totalSec: Int) -> String {
        "\(totalSec / 60):\(String(format: "%02d", totalSec % 60))"
    }

    private func row(_ id: String, _ title: String, _ subtitle: String) -> some View {
        Button { selectedID = id } label: { rowContent(id, title, subtitle) }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("interval.preset.\(id)")
    }

    private func rowContent(_ id: String, _ title: String, _ subtitle: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(CadenceType.bodySemibold)
                Text(subtitle).font(CadenceType.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let preset = presets.first(where: { $0.id == id }) {
                Button {
                    infoPreset = preset
                } label: {
                    Image(systemName: "info.circle")
                        .font(CadenceType.body)
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("About \(preset.title)")
            }
            Image(systemName: selectedID == id ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selectedID == id ? Color.accentColor : Color.secondary)
        }
    }

    @ViewBuilder
    private func presetInfoView(_ preset: Preset) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(preset.title)
                        .font(CadenceType.title)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(preset.subtitle)
                        .font(CadenceType.title)
                        .foregroundStyle(.secondary)

                    Text(preset.description)
                        .font(CadenceType.body)

                    intervalOutline(preset.make())

                    if !preset.citationIds.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("The science")
                                .font(CadenceType.bodySemibold)
                                .padding(.top, 8)

                            CoachSourcesLink(citationIds: preset.citationIds,
                                             identifier: "interval.science")
                        }
                    }

                    Spacer()
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { infoPreset = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// Shows the exact sequence the interval runner will execute. This is
    /// intentionally driven by the expanded `IntervalPlan`, rather than a
    /// compact rounds/work/rest summary, so every work and recovery phase is
    /// visible before the user starts.
    private func intervalOutline(_ plan: IntervalPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Outline")
                .font(CadenceType.bodySemibold)
            Text("Every phase, in order")
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(plan.phases) { phase in
                    HStack(spacing: 10) {
                        Image(systemName: phaseSymbol(for: phase.kind))
                            .foregroundStyle(phaseTint(for: phase.kind))
                            .frame(width: 22)
                            .accessibilityHidden(true)
                        Text(phase.label)
                            .font(CadenceType.body)
                        Spacer(minLength: 8)
                        Text(outlineDuration(phase.duration))
                            .font(CadenceType.bodySemibold.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("interval.info.outline.phase.\(phase.id)")
                    if phase.id != plan.phases.last?.id {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        }
        .accessibilityIdentifier("interval.info.outline")
    }

    private func outlineDuration(_ seconds: TimeInterval) -> String {
        let rounded = Int(seconds.rounded())
        return rounded < 60 ? String(localized: "\(rounded) sec") : Format.duration(seconds)
    }

    private func phaseSymbol(for kind: IntervalPhaseKind) -> String {
        switch kind {
        case .warmup: return "figure.walk"
        case .work: return "bolt.fill"
        case .rest: return "pause.fill"
        case .cooldown: return "figure.cooldown"
        }
    }

    private func phaseTint(for kind: IntervalPhaseKind) -> Color {
        switch kind {
        case .warmup: return .orange
        case .work: return .red
        case .rest: return .blue
        case .cooldown: return .green
        }
    }

    private func rowLabel(_ id: String, _ title: String, _ subtitle: String) -> some View {
        Button { selectedID = id } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(CadenceType.bodySemibold)
                    Text(subtitle).font(CadenceType.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: selectedID == id ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedID == id ? Color.accentColor : Color.secondary)
            }
        }
        .foregroundStyle(.primary)
        .accessibilityIdentifier("interval.preset.\(id)")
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
