import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// A triathlon recorded on the phone: swim, T1, bike, T2 and run, one after
/// another. Every sport is saved as its own workout the moment it ends.
struct RaceRecordView: View {
    let setup: PhoneRaceSetup
    let estimatedIntensity: EstimatedCardioIntensity?
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(\.rootTabSelection) private var rootTabSelection

    @State var race: MultisportRace
    @State var recorder: CardioRecorder?
    @State var poolLengths = 0
    @State var phoneSessionID: UUID?
    @State private var showCountdown = false
    @State private var didAppear = false
    @State private var locked = false
    @State private var confirmingEnd = false

    init(setup: PhoneRaceSetup, estimatedIntensity: EstimatedCardioIntensity? = nil,
         onSaved: @escaping (CardioWorkout) -> Void = { _ in }) {
        self.setup = setup
        self.estimatedIntensity = estimatedIntensity
        self.onSaved = onSaved
        _race = State(initialValue: setup.race)
    }

    var body: some View {
        Group {
            if showCountdown {
                PreWorkoutCountdownView(
                    seconds: settings.preWorkoutCountdown,
                    soundsEnabled: settings.workoutSounds,
                    onStart: { showCountdown = false; beginLeg() },
                    onCancel: close)
            } else if race.isFinished {
                RaceSummaryView(race: race, unit: settings.distanceUnit) {
                    rootTabSelection.wrappedValue = .home
                    close()
                }
            } else {
                live
            }
        }
        .cadenceFont(.body)
        .foregroundStyle(CadenceTheme.textPrimary)
        .background(CadenceTheme.background.ignoresSafeArea())
        .keepAwake(!race.isFinished)
        .background(PhoneCardioTickTicker { recorder?.tick(); phoneTick() })
        .interactiveDismissDisabled()
        .onAppear {
            model.phoneCardioHasLiveView = true
            guard !didAppear else { return }
            didAppear = true
            model.location.requestAuthorization()
            model.location.warmUp()
            if settings.preWorkoutCountdown > 0 { showCountdown = true } else { beginLeg() }
        }
        .onDisappear { model.phoneCardioHasLiveView = false }
    }

    private var live: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                topBar
                if let recorder, let type = race.currentType {
                    RaceLegView(race: race, type: type, recorder: recorder, location: model.location,
                                poolLengths: $poolLengths, unit: settings.distanceUnit)
                } else {
                    transition
                }
                if !race.legs.isEmpty { RaceResultRows(result: race.result, race: race, unit: settings.distanceUnit) }
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .allowsHitTesting(!locked)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                if locked {
                    OutdoorUnlockBar { Haptics.selection(); locked = false }
                } else {
                    nextButton
                }
            }
        }
        .confirmationDialog("End the race here?", isPresented: $confirmingEnd, titleVisibility: .visible) {
            Button("End race", role: .destructive) { endRace() }
                .accessibilityIdentifier("race.endConfirm")
            Button("Keep going", role: .cancel) {}
        } message: { Text("The sports you finished are already saved.") }
    }

    private var topBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: MultisportResult.name(race.kind)).cadenceFont(.bodySemibold)
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    Text("Total \(Format.duration(raceSeconds(at: timeline.date)))")
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .monospacedDigit()
                }
                .accessibilityIdentifier("race.total")
            }
            Spacer(minLength: 8)
            CadenceCircleButton(systemImage: "lock.open", label: "Lock screen",
                                accessibilityIdentifier: "race.lock") {
                Haptics.selection()
                locked = true
            }
            CadenceCircleButton(systemImage: "stop.fill", label: "End race",
                                accessibilityIdentifier: "race.end") { confirmingEnd = true }
        }
    }

    private var transition: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Transition \(race.legs.count)")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                RedesignLiveMetric(
                    title: LocalizedStringKey("T\(race.legs.count)"),
                    value: Format.duration(max(0, timeline.date.timeIntervalSince(race.legs.last?.end ?? timeline.date))),
                    tint: CadenceTheme.time, identifier: "race.transition")
            }
        }
    }

    private var nextButton: some View {
        Group {
            if recorder != nil {
                CadencePrimaryButton(title: finishTitle, tint: CadenceTheme.accent) { finishLeg() }
                    .accessibilityIdentifier("race.finishLeg")
            } else if let type = race.currentType {
                CadencePrimaryButton(title: startTitle(type), tint: CadenceTheme.accent) { beginLeg() }
                    .accessibilityIdentifier("race.startLeg")
            }
        }
    }

    /// What ends the sport on screen: the change to the next one, or the race.
    private var finishTitle: LocalizedStringKey {
        race.nextType == nil ? "Finish race" : LocalizedStringKey("Next: T\(race.legs.count + 1)")
    }

    private func startTitle(_ type: CardioType) -> LocalizedStringKey {
        switch type {
        case .swim: return "Start swim"
        case .cycle: return "Start cycle"
        default: return "Start run"
        }
    }

    private func raceSeconds(at date: Date) -> TimeInterval {
        guard let start = race.legs.first?.start ?? race.legStart else { return 0 }
        return max(0, date.timeIntervalSince(start))
    }
}

/// The sport being done now: big numbers, then the map or the length counter.
private struct RaceLegView: View {
    let race: MultisportRace
    let type: CardioType
    let recorder: CardioRecorder
    let location: LocationTracker
    @Binding var poolLengths: Int
    let unit: DistanceUnitPreference

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label { Text(verbatim: type.displayName) } icon: { Image(systemName: type.enduranceSymbol) }
                .cadenceFont(.title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("race.leg")
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let elapsed = recorder.movingSeconds(at: timeline.date)
                let average = CardioMath.paceSecPerKm(distanceMeters: meters, seconds: elapsed)
                let pace = recorder.currentPace ?? average
                OutdoorMetricBoard(metrics: RedesignCardioLivePresenter.metrics(from: CardioLiveMetricPresenter.metrics(
                    type: type, indoor: false, elapsed: elapsed, distanceMeters: meters,
                    paceSecPerKm: pace, speedMetersPerSecond: pace.map { 1_000 / $0 },
                    heartRateBPM: recorder.currentBPM, splitSecPer500m: nil)), idPrefix: "race")
            }
            if let pool = poolMeters {
                HStack(spacing: CadenceTheme.bottomBarGap) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(poolLengths) lengths").cadenceFont(.bodySemibold).monospacedDigit()
                        Text(verbatim: WatchSwimSetup.poolName(pool)).foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("race.lengths")
                    Spacer(minLength: 8)
                    CadenceCircleButton(systemImage: "minus", label: "Remove a length", isEnabled: poolLengths > 0,
                                        accessibilityIdentifier: "race.length.remove") { poolLengths -= 1 }
                    CadenceCircleButton(systemImage: "plus", label: "Add a length",
                                        accessibilityIdentifier: "race.length.add") {
                        Haptics.selection()
                        poolLengths += 1
                    }
                }
            } else {
                OutdoorRouteMapView(location: location, recorder: recorder)
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity)
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                    .accessibilityIdentifier("race.map")
            }
        }
    }

    private var poolMeters: Double? { type == .swim ? race.poolLengthMeters : nil }
    private var meters: Double { poolMeters.map { Double(poolLengths) * $0 } ?? recorder.distanceMeters }
}

/// Finished sports and changes, in order.
struct RaceResultRows: View {
    let result: MultisportResult
    let race: MultisportRace
    let unit: DistanceUnitPreference

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(result.rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    switch row {
                    case .leg(let leg):
                        Text(verbatim: leg.type.displayName)
                        Spacer(minLength: 8)
                        if leg.meters > 0 {
                            Text(verbatim: distance(leg)).foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Text(verbatim: Format.duration(leg.seconds)).cadenceFont(.bodySemibold)
                    case .transition(let number, let seconds):
                        Text(verbatim: "T\(number)")
                        Spacer(minLength: 8)
                        Text(verbatim: Format.duration(seconds))
                    }
                }
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.card, in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius, style: .continuous))
        .accessibilityIdentifier("race.rows")
    }

    private func distance(_ leg: MultisportRace.Leg) -> String {
        leg.type == .swim
            ? DistanceFormat.swimDistance(leg.meters, yards: DistanceFormat.usesYards(
                poolLengthMeters: race.poolLengthMeters, unit: unit))
            : DistanceFormat.distance(leg.meters, unit: unit)
    }
}

/// Total first, then every sport with T1 and T2.
private struct RaceSummaryView: View {
    let race: MultisportRace
    let unit: DistanceUnitPreference
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                Text(verbatim: MultisportResult.name(race.kind))
                    .cadenceFont(.title)
                    .accessibilityAddTraits(.isHeader)
                RedesignLiveMetric(title: "Total", value: Format.duration(race.result.totalSeconds),
                                   tint: CadenceTheme.time, identifier: "race.summary.total")
                if !race.legs.isEmpty { RaceResultRows(result: race.result, race: race, unit: unit) }
                Text("Every sport is in your history with its own route and heart rate.")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                CadencePrimaryButton(title: "Done", tint: CadenceTheme.accent, action: onDone)
                    .accessibilityIdentifier("race.done")
            }
        }
    }
}
