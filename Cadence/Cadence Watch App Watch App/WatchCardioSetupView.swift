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
    @State var helpPresented = false
    @State private var stage: Stage = .chooser
    @State private var mode: CardioTrainingMode = .steady
    @State private var selectedProtocolID = IntervalProtocolCatalog.fallbackID
    @State private var infoOption: IntervalProtocolOption?
    @State private var showingOptions = false
    @State private var goalDurationSeconds: Int?
    @State private var goalZone: Int?
    @State private var didLoadGoals = false
    @State private var didConfigureStage = false

    enum Stage { case chooser, setup, protocols, intervalReview }

    var gpsOn: Bool {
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
        .watchScreenTitle(ticker: displayName, showsBack: false)
        .sheet(isPresented: $showingOptions) {
            optionsSheet
        }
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
        .sheet(item: $infoOption) { option in
            NavigationStack {
                WatchIntervalInfoView(
                    option: option,
                    actionTitle: option.id == selectedProtocolID
                        ? String(localized: "Change") : String(localized: "Select"),
                    onAction: {
                        selectInterval(option)
                        infoOption = nil
                    })
            }
        }
    }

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
                            ForEach(WatchSwimSetup.poolLengths, id: \.self) { poolLengthButton($0) }
                        }
                    }
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.cardio.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
                .buttonStyle(.watchTap)
                .accessibilityLabel(Text("Training mode"))
                .accessibilityValue(Text(modeTitle(mode)))
                .accessibilityIdentifier("watch.cardio.mode")

                if usesGPSOption {
                    Button {
                        WatchHaptics.tap()
                        setGpsOn(!gpsOn)
                    } label: {
                        WatchTitleSubtitleCard(title: "GPS", subtitle: gpsOn ? "On" : "Off")
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityLabel(Text("GPS"))
                    .accessibilityValue(Text(gpsOn ? "On" : "Off"))
                    .accessibilityIdentifier("watch.cardio.gps")
                }

                Button {
                    WatchHaptics.tap()
                    showingOptions = true
                } label: {
                    Label("Details", systemImage: "slider.horizontal.3")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .accessibilityLabel(Text("Details"))
                .accessibilityIdentifier("watch.cardio.setup.options")

                startButton(title: buttonTitle) { start(mode: .steady) }
                    .accessibilityIdentifier("watch.cardio.start")

                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.cardio.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var optionsSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if kind == .swim { swimOptions }
                    if kind == .cycle {
                        NavigationLink {
                            WatchCardioSuggestReviewView(onStart: { suggestion in
                                start(suggestion: suggestion)
                            })
                        } label: {
                            WatchTitleSubtitleCard(title: "Personalized",
                                                   subtitle: "Cardio plan",
                                                   showsChevron: true)
                        }
                        .buttonStyle(.watchTap)
                        .accessibilityIdentifier("watch.cardio.personalized")
                    }
                    NavigationLink {
                        WatchWorkoutViewsView(kind: kind)
                    } label: {
                        WatchTitleSubtitleCard(title: "\(displayName) views", showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.cardio.workoutViews")
                    WatchCardioGoalOptions(
                        goalDurationSeconds: $goalDurationSeconds,
                        goalZone: $goalZone)
                    WatchBackButton { showingOptions = false }
                        .accessibilityIdentifier("watch.cardio.details.dismiss")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .background(WatchTone.canvas.ignoresSafeArea())
            .watchScreenTitle("Details")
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
                    Button {
                        WatchHaptics.tap()
                        infoOption = option
                    } label: {
                        WatchTitleSubtitleCard(
                            title: option.title,
                            subtitle: option.subtitle,
                            fill: option.id == selectedProtocolID ? WatchTone.accentSoft : WatchTone.surface,
                            showsChevron: true,
                            titleColor: option.id == selectedProtocolID ? WatchTone.accent : WatchTone.primary)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.interval.preset.\(option.id)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.cardio.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    private func selectInterval(_ option: IntervalProtocolOption) {
        WatchHaptics.tap()
        selectedProtocolID = option.id
        watchSettings.lastIntervalProtocolID = option.id
        stage = .intervalReview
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
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.cardio.interval.change")

                startButton(title: "Start") { start(mode: .intervals) }
                    .accessibilityIdentifier("watch.cardio.start")

                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.cardio.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
            lapLength = WatchSwimSetup.supported(lapLength)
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
