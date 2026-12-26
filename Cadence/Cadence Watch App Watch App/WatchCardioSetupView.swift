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
    /// nil opens with what was picked last.
    var initialMode: CardioTrainingMode?
    var initialStage: Stage = .setup
    var initialProtocolID: String?
    let onStart: (WorkoutConfigurationSpec) -> Void

    @Environment(\.dismiss) var dismiss
    @Environment(AppSettings.self) var watchSettings
    @State var helpPresented = false
    @State var stage: Stage = .setup
    @State var mode: CardioTrainingMode = .steady
    @State private var selectedProtocolID = IntervalProtocolCatalog.fallbackID
    @State private var infoOption: IntervalProtocolOption?
    @State var goalDistanceMeters: Double?
    @State var goalDurationSeconds: Int?
    @State var goalZone: Int?
    @State private var didLoadGoals = false
    @State private var didConfigureStage = false

    /// The one page before the workout, and the list its interval row opens.
    enum Stage { case setup, protocols }

    var gpsOn: Bool {
        switch location {
        case .outdoor, .openWater: return true
        case .indoor, .pool: return false
        }
    }

    func setGpsOn(_ on: Bool) {
        location = on ? .outdoor : .indoor
        // Without GPS nothing measures a ride, so its distance goal goes too.
        if kind == .cycle, !on { goalDistanceMeters = nil }
    }

    var selectedOption: IntervalProtocolOption {
        IntervalProtocolCatalog.option(id: selectedProtocolID)
    }

    var body: some View {
        Group {
            switch stage {
            case .setup: setupContent
            case .protocols: protocolListContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: displayName, showsBack: false)
        .onAppear {
            if !didConfigureStage {
                didConfigureStage = true
                stage = initialStage
                selectedProtocolID = initialProtocolID ?? IntervalProtocolCatalog.option(
                    id: watchSettings.lastIntervalProtocolID).id
                // A planned time or zone is a steady workout.
                let isPlanned = plannedDurationSeconds != nil || targetZone != nil
                mode = initialMode ?? (kind == .hiit ? .intervals : isPlanned ? .steady : watchSettings.lastCardioMode)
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

    var usesGPSOption: Bool {
        switch kind {
        case .run, .walk, .cycle, .rowing: return true
        default: return false
        }
    }

    // MARK: Interval protocol list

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
                WatchBackButton { stage = .setup }
                    .accessibilityIdentifier("watch.cardio.interval.back")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
    }

    private func selectInterval(_ option: IntervalProtocolOption) {
        WatchHaptics.tap()
        selectedProtocolID = option.id
        watchSettings.lastIntervalProtocolID = option.id
        stage = .setup
    }

    func startButton(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .watchBodyBold()
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(WatchPillStyle(kind: .primary))
        .accessibilityLabel(Text(title))
    }

    func start(suggestion: CardioSuggestion) {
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

    func start(mode: CardioTrainingMode) {
        let spec = WorkoutConfigurationSpec(
            kind: kind, location: resolvedLocation,
            plannedDurationSeconds: mode == .steady ? goalDurationSeconds : nil,
            targetZone: mode == .steady ? goalZone : nil,
            trainingMode: mode,
            intervalProtocolID: mode == .intervals ? selectedProtocolID : nil,
            plannedDistanceMeters: mode == .steady ? goalDistanceMeters : nil)
        if mode == .intervals {
            watchSettings.lastIntervalProtocolID = selectedProtocolID
        }
        onStart(spec)
        dismiss()
    }

    var displayName: String {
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
        case .dance: return String(localized: "Dance")
        case .other: return String(localized: "Custom Cardio")
        default: return String(localized: "Setup")
        }
    }

    var buttonTitle: LocalizedStringKey {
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
