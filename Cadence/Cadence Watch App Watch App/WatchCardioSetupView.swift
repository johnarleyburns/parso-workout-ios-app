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
    let onStart: (WorkoutConfigurationSpec) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var watchSettings
    @State private var helpPresented = false
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)
    @State private var showingIntervalPicker = false
    @State private var showingModePicker = false
    @State private var goalDurationSeconds: Int?
    @State private var goalZone: Int?
    @State private var didLoadGoals = false

    private var gpsOn: Bool {
        switch location {
        case .outdoor, .openWater: return true
        case .indoor, .pool: return false
        }
    }

    private func setGpsOn(_ on: Bool) {
        location = on ? .outdoor : .indoor
    }

    var body: some View {
        ScrollView {
          VStack(alignment: .leading, spacing: 10) {
            workoutStyleButtons
            if mode == .intervals {
                intervalRow
            }

            switch kind {
            case .swim:
                swimOptions
            case .run, .walk, .cycle, .rowing:
                HStack {
                    Text("GPS").font(WatchType.bodyBold)
                    Spacer()
                    Toggle("", isOn: Binding(get: { gpsOn }, set: { setGpsOn($0) }))
                        .labelsHidden()
                        .tint(WatchTone.accent)
                }
                .frame(minHeight: 56)
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(WatchTone.surface))
            default:
                EmptyView()
            }

            goalOptions

            Button {
                let spec = WorkoutConfigurationSpec(
                    kind: kind, location: resolvedLocation,
                    plannedDurationSeconds: goalDurationSeconds,
                    targetZone: goalZone,
                    trainingMode: mode,
                    intervalProtocolID: mode == .intervals ? interval.protocolID : nil)
                if mode == .intervals {
                    watchSettings.lastIntervalProtocolID = interval.protocolID
                }
                onStart(spec)
                dismiss()
            } label: {
                Text(buttonTitle)
                    .font(WatchType.bodyBold)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .accessibilityLabel(Text(buttonTitle))
            .accessibilityIdentifier("watch.cardio.start")
          }
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(displayName)
        .onAppear {
            interval = watchSettings.cardioIntervalSelection
            normalizeLocationForKind()
            if !didLoadGoals {
                goalDurationSeconds = plannedDurationSeconds
                goalZone = targetZone
                didLoadGoals = true
            }
        }
        .sheet(isPresented: $showingIntervalPicker) {
            NavigationStack {
                WatchIntervalPickerView(selectedID: interval.protocolID) { id in
                    interval.select(id)
                    watchSettings.lastIntervalProtocolID = id
                }
            }
        }
        .sheet(isPresented: $showingModePicker) {
            modePickerSheet
        }
    }

    /// Single full-width mode card; tapping opens the Steady state / Intervals chooser.
    private var workoutStyleButtons: some View {
        Button {
            WatchHaptics.tap()
            showingModePicker = true
        } label: {
            WatchConceptAccentTitleText(text: modeTitle(mode))
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(WatchTone.accentSoft))
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Training mode"))
        .accessibilityValue(Text(modeTitle(mode)))
        .accessibilityIdentifier("watch.cardio.mode")
        .accessibilityAddTraits(mode == .intervals ? [] : .isSelected)
    }

    private var modePickerSheet: some View {
        NavigationStack {
            List {
                ForEach(CardioTrainingMode.allCases) { style in
                    Button {
                        WatchHaptics.tap()
                        mode = style
                        if style == .intervals {
                            watchSettings.lastIntervalProtocolID = interval.protocolID
                        }
                        showingModePicker = false
                    } label: {
                        HStack {
                            Text(modeTitle(style))
                            Spacer()
                            if mode == style {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(WatchTone.accent)
                            }
                        }
                    }
                    .buttonStyle(WatchMenuCardButtonStyle(
                        fill: mode == style ? WatchTone.accentSoft : WatchTone.surface,
                        foreground: mode == style ? WatchTone.accent : WatchTone.primary))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watch.cardio.mode.\(style.rawValue)")
                    .accessibilityAddTraits(mode == style ? .isSelected : [])
                }
            }
            .scrollContentBackground(.hidden)
            .background(WatchTone.canvas.ignoresSafeArea())
            .navigationTitle("Training mode")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingModePicker = false }
                        .accessibilityIdentifier("watch.cardio.mode.done")
                }
            }
        }
    }

    private func modeTitle(_ style: CardioTrainingMode) -> String {
        switch style {
        case .steady: return String(localized: "Steady state")
        case .intervals: return String(localized: "Intervals")
        }
    }

    private var intervalRow: some View {
        Button {
            showingIntervalPicker = true
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(interval.title).font(WatchType.captionSemibold)
                    Spacer()
                    Text("Change").font(WatchType.captionSemibold).foregroundStyle(.tint)
                }
                Text(interval.subtitle)
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(WatchTone.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("watch.cardio.interval.change")
    }

    private var swimOptions: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                swimModeButton("Lap Pool", mode: .lapPool)
                swimModeButton("Open Water w/GPS", mode: .openWater)
            }
            .accessibilityIdentifier("watch.swim.mode")
            if !gpsOn {
                Text("Pool length")
                HStack(spacing: 4) {
                    poolLengthButton(25)
                    poolLengthButton(50)
                }
                Text("Laps and distance track automatically. One lap is one pool length; updates can arrive shortly after a turn.")
                    .foregroundStyle(.secondary)
            }
            Text("Water lock starts automatically. Hold the Digital Crown to unlock.")
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Water lock & screen help") { helpPresented = true }
                .font(WatchType.captionSemibold)
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                .sheet(isPresented: $helpPresented) { WatchSwimHelpView() }
        }
        .font(WatchType.caption)
    }

    private var goalOptions: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Goal")
            Text("Duration")
                .foregroundStyle(WatchTone.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                goalButton(Text("None"),
                           selected: goalDurationSeconds == nil,
                           identifier: "watch.cardio.goal.duration.none") {
                    goalDurationSeconds = nil
                }
                ForEach(goalDurationChoices, id: \.self) { minutes in
                    goalButton(Text("\(minutes) min"),
                               selected: goalDurationSeconds == minutes * 60,
                               identifier: "watch.cardio.goal.duration.\(minutes)") {
                        goalDurationSeconds = minutes * 60
                    }
                }
            }
            Text("Zone")
                .foregroundStyle(WatchTone.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                goalButton(Text("None"),
                           selected: goalZone == nil,
                           identifier: "watch.cardio.goal.zone.none") {
                    goalZone = nil
                }
                ForEach(1...5, id: \.self) { zone in
                    goalButton(Text("Zone \(zone)"),
                               selected: goalZone == zone,
                               identifier: "watch.cardio.goal.zone.\(zone)") {
                        goalZone = zone
                    }
                }
            }
        }
        .font(WatchType.captionSemibold)
    }

    private let goalDurationChoices = [15, 30, 45, 60]

    private func goalButton(_ text: Text, selected: Bool,
                            identifier: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            text
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(selected ? WatchTone.accentSoft : WatchTone.surface,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? WatchTone.accent : Color.clear, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func swimModeButton(_ label: LocalizedStringKey, mode: WatchSwimMode) -> some View {
        let selected = (gpsOn ? WatchSwimMode.openWater : .lapPool) == mode
        return Button {
            location = WatchSwimSetup.configuration(mode: mode, poolLength: lapLength).location
        } label: {
            Text(label).font(WatchType.captionSemibold)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? WatchTone.accentSoft : WatchTone.surface,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? WatchTone.accent : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func poolLengthButton(_ meters: Double) -> some View {
        Button {
            lapLength = meters
            location = .pool(lapLength: meters)
        } label: {
            Text("\(Int(meters)) m").font(WatchType.captionSemibold)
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
        case .rowing: return String(localized: "Rowing")
        case .boxing: return String(localized: "Boxing")
        case .hiit: return String(localized: "Intervals")
        case .elliptical: return String(localized: "Elliptical")
        case .stairClimber: return String(localized: "Stairs")
        case .other: return String(localized: "Custom Cardio")
        default: return String(localized: "Setup")
        }
    }

    private var buttonTitle: String {
        switch kind {
        case .run: return String(localized: "Start run")
        case .walk: return String(localized: "Start walk")
        case .cycle: return String(localized: "Start cycle")
        case .swim: return String(localized: "Start swim")
        case .rowing: return String(localized: "Start row")
        case .boxing: return String(localized: "Start boxing")
        case .elliptical, .stairClimber, .other: return String(localized: "Start")
        default: return String(localized: "Start")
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
