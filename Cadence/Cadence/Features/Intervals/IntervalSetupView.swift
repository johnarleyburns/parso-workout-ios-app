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

    @Environment(\.dismiss) var dismiss
    @Environment(AppSettings.self) private var settings
    @State var selectedID: String = ""
    @State var infoPreset: Preset?
    @State var screen: Screen

    // Custom / boxing builder params (read by IntervalSetupView+Chrome).
    @State var rounds: Int
    @State var workSec: Int
    @State var restSec: Int
    @State var warmupMin = 5
    @State var cooldownMin = 5

    // Settings from lastIntervalSettings
    @State private var preWorkoutCountdown: Int
    @State private var intervalColorBlind: Bool
    @State private var spokenCues: Bool
    @State private var useHR: Bool
    @State var showingOptions = false

    enum Screen: Equatable {
        case picker
        case boxing
        case custom
    }

    enum EditorField: String, Identifiable, Hashable {
        case rounds, round, rest, warmup, cooldown
        var id: String { rawValue }
    }
    @State var editingField: EditorField?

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
            _screen = State(initialValue: .boxing)
        } else {
            _rounds = State(initialValue: 8)
            _workSec = State(initialValue: 30)
            _restSec = State(initialValue: 30)
            _screen = State(initialValue: .picker)
        }
        let ws = WorkoutSettings.default
        _preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        _intervalColorBlind = State(initialValue: ws.intervalColorBlind)
        _spokenCues = State(initialValue: ws.spokenCues)
        _useHR = State(initialValue: ws.useHRMonitoring)
    }

    struct Preset: Identifiable {
        let id: String; let title: String; let subtitle: String
        let description: String; let citationIds: [String]
        let make: () -> IntervalPlan
    }

    var presets: [Preset] {
        if type == .boxing { return [] }
        return [
            Preset(id: "tabata", title: String(localized: "Tabata"),
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.tabata.subtitle,
                   description: String(localized: "Developed by Prof. Izumi Tabata for Olympic speed skaters. 20 s of all-out work alternates with 10 s of rest across 8 rounds — just 4 minutes of high-intensity intervals that improve both anaerobic capacity and VO₂max."),
                   citationIds: ["tabata1996"]) { .tabata() },
            Preset(id: "norwegian", title: String(localized: "Norwegian 4×4"),
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.norwegian4x4.subtitle,
                   description: String(localized: "Four 4-minute work intervals at ~90–95 % HRmax separated by 3-minute active recovery periods. This protocol is one of the best-researched methods for improving VO₂max in healthy adults."),
                   citationIds: ["hiitVo2max"]) { .norwegian4x4() },
            Preset(id: "gibala", title: String(localized: "Gibala"),
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.gibala.subtitle,
                   description: String(localized: "Named after Martin Gibala's sprint-interval research. 60 s of hard work alternates with 60 s of recovery for 8 rounds, totalling ~20 min. Produces metabolic adaptations comparable to much longer moderate-intensity training."),
                   citationIds: ["gibala2006"]) { .gibala() },
            Preset(id: "sit", title: "SIT (Wingate)",
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.sit.subtitle,
                   description: String(localized: "Four 30 s all-out Wingate sprints with 4-minute passive recovery per round. Sprint-interval training (SIT) is a potent but demanding protocol — best reserved for experienced exercisers comfortable with maximal effort."),
                   citationIds: ["wingateTest", "slothSIT2013"]) { .sit() },
            Preset(id: "rehit", title: "REHIT",
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.rehit.subtitle,
                   description: String(localized: "Reduced-Exertion HIIT — just 2 all-out 20 s sprints in a single 10-minute session. One of the lowest time-commitment protocols shown to improve insulin sensitivity and VO₂max in previously inactive adults."),
                   citationIds: ["metcalfeREHIT2012"]) { .rehit() },
            Preset(id: "ten", title: "10-20-30",
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.tenTwentyThirty.subtitle,
                   description: "30 s low / 20 s moderate / 10 s sprint — 5 cycles per set across 3 sets with recovery between. This stepping pattern reduced training volume by ~50 % while improving 5 km race performance and cardiovascular health markers.",
                   citationIds: ["gunnarsson1020302012"]) { .tenTwentyThirty() },
            Preset(id: "gillen", title: "Gillen",
                   subtitle: CadenceWorkoutFeatures.HIITProtocol.gillen.subtitle,
                   description: String(localized: "Stationary bicycle sprint-interval training (SIT): 2 min easy warm-up, three 20 s all-out sprints with 2 min easy recovery, then a 3 min cool-down — 10 minutes total. In a small trial of previously sedentary young men training three times a week for 12 weeks, it improved VO₂peak and cardiometabolic health similarly to moderate continuous cycling despite far less exercise time. All-out effort: opt-in, not for unprepared users, and distinct from REHIT."),
                   citationIds: ["gillenSIT2016"]) { .gillen() }
        ]
    }

    private func boxingPlan() -> IntervalPlan {
        BoxingIntervalPolicy.plan(rounds: rounds, workSeconds: workSec,
                                  restSeconds: restSec,
                                  warmupMinutes: warmupMin,
                                  cooldownMinutes: cooldownMin)
    }

    private func customPlan() -> IntervalPlan {
        if type == .boxing { return boxingPlan() }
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
        switch screen {
        case .boxing: return boxingPlan()
        case .custom: return customPlan()
        case .picker:
            if selectedID == "custom" { return customPlan() }
            return (presets.first { $0.id == selectedID } ?? presets[0]).make()
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    topBar
                    titleBlock
                    switch screen {
                    case .picker:
                        protocolList
                    case .boxing:
                        editorList(mode: .boxing)
                    case .custom:
                        editorList(mode: .custom)
                    }
                    if scheduleOnly {
                        scheduleSection
                    } else if !scheduleOnly {
                        EmptyView()
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !scheduleOnly {
                    CadenceBottomBar {
                        CadencePrimaryButton(
                            title: "Start",
                            tint: CadenceTheme.accent) {
                            saveAndStart()
                        }
                        .accessibilityIdentifier("interval.start")
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $infoPreset) { preset in
                IntervalPresetInfoView(
                    title: preset.title,
                    subtitle: preset.subtitle,
                    description: preset.description,
                    citationIds: preset.citationIds,
                    plan: preset.make(),
                    onClose: { infoPreset = nil })
            }
            .sheet(item: $editingField) { field in
                editorSheet(for: field)
            }
            .sheet(isPresented: $showingOptions) { optionsSheet }
            .onAppear {
                loadSettings()
                if selectedID.isEmpty, !presets.isEmpty { selectedID = presets[0].id }
            }
        }
    }

    private var scheduleSection: some View {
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

    private var optionsSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Get-ready countdown: \(preWorkoutCountdown > 0 ? "\(preWorkoutCountdown)s" : "off")",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("interval.countdown")
                    Toggle("Color-blind palette", isOn: $intervalColorBlind)
                        .accessibilityIdentifier("interval.colorBlind")
                    Toggle("Spoken announcements", isOn: $spokenCues)
                        .accessibilityIdentifier("interval.spokenCues")
                    Toggle("Use HR monitoring", isOn: $useHR)
                        .accessibilityIdentifier("interval.hrToggle")
                } header: {
                    Text("Display & Audio")
                } footer: {
                    Text("Connect a Bluetooth chest strap before the workout starts.")
                        .foregroundStyle(CadenceTheme.textSecondary)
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
        }
    }


    private func loadSettings() {
        let ws = settings.lastIntervalSettings
        preWorkoutCountdown = settings.preWorkoutCountdown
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
