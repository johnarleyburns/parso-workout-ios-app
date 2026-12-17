import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchCardioSetupView: View {
    let kind: WorkoutConfigurationSpec.CardioKind
    @Binding var location: WorkoutConfigurationSpec.Location
    @Binding var lapLength: Double
    let unit: MeasurementUnitPreference
    var plannedDurationSeconds: Int? = nil
    var targetZone: Int? = nil
    var initialStage: Stage = .chooser
    var initialProtocolID: String = IntervalProtocolCatalog.fallbackID
    let onStart: (WorkoutConfigurationSpec) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var watchSettings
    @State private var helpPresented = false
    @State private var stage: Stage = .chooser
    @State private var mode: CardioTrainingMode = .steady
    @State private var selectedProtocolID = IntervalProtocolCatalog.fallbackID
    @State private var showingIntervalInfo = false
    @State private var goalDurationSeconds: Int?
    @State private var goalZone: Int?
    @State private var didLoadGoals = false
    @State private var didConfigureStage = false

    enum Stage { case chooser, setup, protocols, intervalReview }

    private var gpsOn: Bool {
        switch location {
        case .outdoor, .openWater: return true
        case .indoor, .pool: return false
        }
    }

    private func setGpsOn(_ on: Bool) {
        location = on ? .outdoor : .indoor
    }

    private var selectedOption: IntervalProtocolOption {
        IntervalProtocolCatalog.option(id: selectedProtocolID)
    }

    var body: some View {
        Group {
            switch stage {
            case .chooser: chooserContent
            case .setup: steadySetupContent
            case .protocols: protocolListContent
            case .intervalReview: intervalReviewContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(displayName)
        .onAppear {
            if !didConfigureStage {
                didConfigureStage = true
                stage = initialStage
                selectedProtocolID = initialProtocolID
                if initialStage == .setup { mode = .steady }
                if initialStage == .intervalReview || initialStage == .protocols {
                    mode = .intervals
                }
            }
            if !didLoadGoals {
                goalDurationSeconds = plannedDurationSeconds
                goalZone = targetZone
                didLoadGoals = true
            }
            normalizeLocationForKind()
        }
        .sheet(isPresented: $helpPresented) { WatchSwimHelpView() }
        .sheet(isPresented: $showingIntervalInfo) {
            NavigationStack { WatchIntervalInfoView(option: selectedOption) }
        }
    }

    // MARK: Mode chooser

    private var chooserContent: some View {
        ScrollView {
            VStack(spacing: 8) {
                WatchCardioModeChooser(
                    onSteady: {
                        mode = .steady
                        stage = .setup
                    },
                    onIntervals: {
                        mode = .intervals
                        stage = .protocols
                    })
                if kind == .swim {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pool length")
                            .watchCaptionSemibold()
                            .foregroundStyle(WatchTone.secondary)
                        HStack(spacing: 4) {
                            poolLengthButton(25)
                            poolLengthButton(50)
                        }
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    // MARK: Steady setup

    private var steadySetupContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    WatchHaptics.tap()
                    stage = .chooser
                } label: {
                    WatchTitleSubtitleCard(title: modeTitle(mode), showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Training mode"))
                .accessibilityValue(Text(modeTitle(mode)))
                .accessibilityIdentifier("watch.cardio.mode")

                if kind == .swim {
                    swimOptions
                } else if usesGPSOption {
                    Button {
                        WatchHaptics.tap()
                        setGpsOn(!gpsOn)
                    } label: {
                        WatchTitleSubtitleCard(title: "GPS", subtitle: gpsOn ? "On" : "Off")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("GPS"))
                    .accessibilityValue(Text(gpsOn ? "On" : "Off"))
                    .accessibilityIdentifier("watch.cardio.gps")
                }

                startButton(title: buttonTitle) { start(mode: .steady) }
                    .accessibilityIdentifier("watch.cardio.start")
                NavigationLink {
                    WatchWorkoutViewsView(kind: kind)
                } label: {
                    WatchTitleSubtitleCard(title: "\(displayName) views", showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.cardio.workoutViews")
                if kind == .cycle {
                    NavigationLink {
                        WatchCardioSuggestReviewView(onStart: { suggestion in
                            start(suggestion: suggestion)
                        })
                    } label: {
                        WatchTitleSubtitleCard(title: "Personalized", subtitle: "Cardio plan", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watch.cardio.personalized")
                }
                WatchCardioGoalOptions(
                    goalDurationSeconds: $goalDurationSeconds,
                    goalZone: $goalZone)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    private var usesGPSOption: Bool {
        switch kind {
        case .run, .walk, .cycle, .rowing: return true
        default: return false
        }
    }

    // MARK: Interval protocol list + review

    private var protocolListContent: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(IntervalProtocolCatalog.all) { option in
                    HStack(spacing: 4) {
                        Button {
                            WatchHaptics.tap()
                            selectedProtocolID = option.id
                            watchSettings.lastIntervalProtocolID = option.id
                            stage = .intervalReview
                        } label: {
                            WatchTitleSubtitleCard(
                                title: option.title,
                                subtitle: option.subtitle,
                                fill: option.id == selectedProtocolID ? WatchTone.accentSoft : WatchTone.surface,
                                showsChevron: option.id != selectedProtocolID,
                                titleColor: option.id == selectedProtocolID ? WatchTone.accent : WatchTone.primary
)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("watch.interval.preset.\(option.id)")
                        Button {
                            selectedProtocolID = option.id
                            showingIntervalInfo = true
                        } label: {
                            Image(systemName: "info.circle")
                                .watchBodySemibold()
                                .foregroundStyle(WatchTone.secondary)
                                .frame(width: 32, minHeight: 48)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("About \(option.title)"))
                        .accessibilityIdentifier("watch.interval.info.\(option.id)")
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    private var intervalReviewContent: some View {
        ScrollView {
            VStack(spacing: 8) {
                Button {
                    WatchHaptics.tap()
                    stage = .protocols
                } label: {
                    WatchTitleSubtitleCard(
                        title: selectedOption.title,
                        subtitle: "\(selectedOption.plan.workRounds) rounds",
                        showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.cardio.interval.change")

                WatchTitleSubtitleCard(
                    title: "Warm-up",
                    subtitle: "\(watchSettings.warmupMinutes) min")
                    .accessibilityIdentifier("watch.cardio.interval.warmup")

                startButton(title: "Start") { start(mode: .intervals) }
                    .accessibilityIdentifier("watch.cardio.start")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    private func startButton(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .watchBodyBold()
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(WatchPillStyle(kind: .primary))
        .accessibilityLabel(Text(title))
    }

    private func start(suggestion: CardioSuggestion) {
        let spec: WorkoutConfigurationSpec
        if let protocolID = suggestion.protocolID {
            spec = WorkoutConfigurationSpec(
                kind: kind, location: resolvedLocation,
                plannedDurationSeconds: suggestion.durationMinutes * 60,
                trainingMode: .intervals, intervalProtocolID: protocolID)
        } else {
            let zone: Int? = suggestion.intensity == .easy ? 2
                : (suggestion.intensity == .moderate ? 3 : nil)
            spec = WorkoutConfigurationSpec(
                kind: kind, location: resolvedLocation,
                plannedDurationSeconds: suggestion.durationMinutes * 60,
                targetZone: zone, trainingMode: .steady)
        }
        onStart(spec)
        dismiss()
    }

    private func start(mode: CardioTrainingMode) {
        let spec = WorkoutConfigurationSpec(
            kind: kind, location: resolvedLocation,
            plannedDurationSeconds: goalDurationSeconds,
            targetZone: goalZone,
            trainingMode: mode,
            intervalProtocolID: mode == .intervals ? selectedProtocolID : nil)
        if mode == .intervals {
            watchSettings.lastIntervalProtocolID = selectedProtocolID
        }
        onStart(spec)
        dismiss()
    }

    private func modeTitle(_ style: CardioTrainingMode) -> String {
        switch style {
        case .steady: return String(localized: "Steady state")
        case .intervals: return String(localized: "Intervals")
        }
    }

    // MARK: Swim + goals

    private var swimOptions: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !gpsOn {
                Text("Pool length")
                    .watchCaptionSemibold()
                HStack(spacing: 4) {
                    poolLengthButton(25)
                    poolLengthButton(50)
                }
            }
            Text("Water lock starts automatically. Hold the Digital Crown to unlock.")
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Water lock & screen help") { helpPresented = true }
                .watchCaptionSemibold()
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
        }
    }

    private func poolLengthButton(_ meters: Double) -> some View {
        Button {
            lapLength = meters
            location = .pool(lapLength: meters)
        } label: {
            Text("\(Int(meters)) m")
                .watchCaptionSemibold()
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(lapLength == meters ? WatchTone.accentSoft : WatchTone.surface,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(lapLength == meters ? WatchTone.accent : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(Int(meters)) meter pool"))
        .accessibilityAddTraits(lapLength == meters ? .isSelected : [])
    }

    private var displayName: String {
        switch kind {
        case .run: return String(localized: "Run")
        case .walk: return String(localized: "Walk")
        case .cycle: return String(localized: "Cycle")
        case .swim: return String(localized: "Swim")
        case .rowing: return String(localized: "Row")
        case .boxing: return String(localized: "Boxing")
        case .hiit: return String(localized: "Intervals")
        case .elliptical: return String(localized: "Elliptical")
        case .stairClimber: return String(localized: "Stairs")
        case .other: return String(localized: "Custom Cardio")
        default: return String(localized: "Setup")
        }
    }

    private var buttonTitle: LocalizedStringKey {
        switch kind {
        case .run: return "Start run"
        case .walk: return "Start walk"
        case .cycle: return "Start cycle"
        case .swim: return "Start swim"
        case .rowing: return "Start row"
        case .boxing: return "Start boxing"
        default: return "Start"
        }
    }

    private var resolvedLocation: WorkoutConfigurationSpec.Location {
        switch kind {
        case .run, .walk, .cycle, .rowing:
            if gpsOn { return .outdoor } else { return .indoor }
        case .swim:
            return WatchSwimSetup.configuration(mode: gpsOn ? .openWater : .lapPool,
                                               poolLength: lapLength).location
        default:
            return .indoor
        }
    }

    private func normalizeLocationForKind() {
        switch kind {
        case .run, .walk, .cycle, .rowing:
            if case .pool = location { location = .outdoor }
            if case .openWater = location { location = .outdoor }
        case .swim:
            lapLength = lapLength == 50 ? 50 : 25
            switch location {
            case .pool:
                location = .pool(lapLength: lapLength)
            case .openWater:
                break
            case .indoor, .outdoor:
                location = .pool(lapLength: lapLength)
            }
        default:
            location = .indoor
        }
    }
}
