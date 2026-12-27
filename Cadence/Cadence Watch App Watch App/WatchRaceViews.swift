import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Keeps the race through a restart of the app.
enum WatchRaceStore {
    private static let key = "watch.multisportRace"
    static func load() -> MultisportRace? {
        guard let race = UserDefaults.standard.data(forKey: key).flatMap({ try? JSONDecoder().decode(MultisportRace.self, from: $0) }),
              let latest = race.legStart ?? race.legs.last?.end, Date().timeIntervalSince(latest) < 12 * 3_600 else { return nil }
        return race
    }
    static func save(_ race: MultisportRace?) {
        UserDefaults.standard.set(race.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}

extension WatchWorkoutManager {
    /// Starts recording the current leg. False when another workout has the Watch.
    func beginRaceLeg() -> Bool {
        guard let race, let type = race.currentType else { return false }
        guard beginCardioWorkout(type: type.rawValue, cardioType: type, spec: race.spec(for: type)) else {
            finishCardioSession(save: false)
            return false
        }
        self.race?.beginLeg(at: cardioSessionStart ?? Date())
        return true
    }

    /// Saves the leg that just ended and moves on to the transition.
    func finishRaceLeg(_ summary: SavedWorkoutSummary) {
        guard let type = race?.currentType else { return }
        enqueueCardioCompletion(type: type, summary: summary)
        finishCardioSession(save: true)
        race?.finishLeg(at: summary.endedAt, meters: summary.distanceMeters)
    }
}

extension CardioType {
    var raceVerb: LocalizedStringKey {
        switch self {
        case .swim: return "Start swim"
        case .cycle: return "Start cycle"
        default: return "Start run"
        }
    }
    var raceSymbol: String {
        switch self {
        case .swim: return "figure.pool.swim"
        case .cycle: return "figure.outdoor.cycle"
        default: return "figure.run"
        }
    }
}

struct WatchRaceSetupView: View {
    let onStart: () -> Void
    @Environment(WatchWorkoutManager.self) private var manager
    @Environment(\.dismiss) private var dismiss
    @AppStorage("watch.race.kind") private var kindRaw = MultisportRaceKind.triathlon.rawValue
    /// 0 is open water.
    @AppStorage("watch.race.pool") private var pool = 0.0
    @State private var isBusy = false

    private var kind: MultisportRaceKind { MultisportRaceKind(rawValue: kindRaw) ?? .triathlon }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(MultisportRaceKind.allCases) { option in
                    choice(MultisportResult.name(option), isOn: kind == option) { kindRaw = option.rawValue }
                        .accessibilityIdentifier("watch.race.kind.\(option.rawValue)")
                }
                if kind.legs.contains(.swim) {
                    Text("Swim in").watchCaptionSemibold().foregroundStyle(WatchTone.secondary)
                    choice(String(localized: "Open water"), isOn: pool == 0) { pool = 0 }
                    ForEach(WatchSwimSetup.poolLengths, id: \.self) { length in
                        choice(WatchSwimSetup.poolName(length), isOn: abs(pool - length) < 0.1) { pool = length }
                    }
                }
                Text("Each sport is saved as its own workout. Tap Next when one ends, and the Watch times the change until you start the next.")
                    .watchCaption().foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if isBusy {
                    Text("Another workout is already using the watch. Finish it first.")
                        .watchCaption().foregroundStyle(WatchTone.heart)
                }
                WatchStrapRow()
                Button(kind.legs[0].raceVerb, action: start)
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.race.start")
                WatchBackButton { dismiss() }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Triathlon", showsBack: false)
    }

    private func choice(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            WatchTitleSubtitleCard(title: title, fill: isOn ? WatchTone.accentSoft : WatchTone.surface)
        }
        .buttonStyle(.watchTap)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func start() {
        manager.race = MultisportRace(kind: kind, poolLengthMeters: kind.legs.contains(.swim) && pool > 0 ? pool : nil)
        if manager.beginRaceLeg() { onStart() } else {
            manager.race = nil
            isBusy = true
        }
    }
}

/// The race from the first leg to the result.
struct WatchRaceView: View {
    let onDone: () -> Void
    @Environment(WatchWorkoutManager.self) private var manager
    @Environment(AppSettings.self) private var settings
    @State private var couldNotStart = false
    @State private var confirmEnd = false

    var body: some View {
        if let race = manager.race {
            if race.isFinished {
                summary(race)
            } else if race.legStart != nil, let type = race.currentType {
                let spec = race.spec(for: type)
                WatchCardioSessionView(kind: spec.kind, spec: spec, race: .init(
                    next: race.nextType,
                    save: { manager.finishRaceLeg($0) },
                    end: { manager.race?.end() }), onDone: legStopped)
                    .id(race.legs.count)
                    .task(id: race.legs.count) {
                        // Nothing records this leg: Health was refused, or the app
                        // was restarted and the workout could not be recovered.
                        try? await Task.sleep(for: .seconds(10))
                        guard !Task.isCancelled, !manager.isActive, manager.race?.legStart != nil else { return }
                        manager.race?.cancelLeg()
                        if manager.race?.legs.isEmpty == true { close() }
                    }
            } else if let type = race.currentType {
                transition(race, to: type)
            }
        }
    }

    /// The leg ended by itself: it never started, or it was idle too long.
    private func legStopped() {
        if manager.race?.legs.isEmpty == true { close() } else { manager.race?.end() }
    }

    private func close() {
        manager.race = nil
        onDone()
    }

    private func transition(_ race: MultisportRace, to type: CardioType) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("Transition \(race.legs.count)").watchBodyBold().foregroundStyle(WatchTone.accent)
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    WatchMetricText(text: WatchCardioMetricFormat.shortElapsed(
                        timeline.date.timeIntervalSince(race.legs.last?.end ?? timeline.date)), baseSize: 40)
                }
                .accessibilityIdentifier("watch.race.transition")
                Button {
                    couldNotStart = !manager.beginRaceLeg()
                } label: { Label(type.raceVerb, systemImage: type.raceSymbol) }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.race.startLeg")
                if couldNotStart {
                    Text("Another workout is already using the watch. Finish it first.")
                        .watchCaption().foregroundStyle(WatchTone.heart)
                }
                Button("End race") { confirmEnd = true }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .alert("End the race here?", isPresented: $confirmEnd) {
            Button("End", role: .destructive) { manager.race?.end() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The sports you finished are already saved.") }
    }

    private func summary(_ race: MultisportRace) -> some View {
        let result = race.result
        return ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text(verbatim: MultisportResult.name(race.kind)).watchBodyBold().foregroundStyle(WatchTone.accent)
                WatchMetricText(text: WatchCardioMetricFormat.shortElapsed(result.totalSeconds), baseSize: 36)
                    .accessibilityIdentifier("watch.race.total")
                ForEach(Array(result.rows.enumerated()), id: \.offset) { _, row in
                    switch row {
                    case .leg(let leg):
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: leg.type.displayName).watchBodySemibold()
                                Text(verbatim: distance(leg, race)).watchCaption().foregroundStyle(WatchTone.secondary)
                            }
                            Spacer(minLength: 4)
                            Text(verbatim: WatchCardioMetricFormat.shortElapsed(leg.seconds)).watchBodySemibold().monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    case .transition(let number, let seconds):
                        HStack {
                            Text("Transition \(number)")
                            Spacer(minLength: 4)
                            Text(verbatim: WatchCardioMetricFormat.shortElapsed(seconds)).monospacedDigit()
                        }
                        .watchCaption().foregroundStyle(WatchTone.secondary)
                        .accessibilityElement(children: .combine)
                    }
                }
                Button("Done", action: close)
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.race.done")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Race saved", showsBack: false)
    }

    private func distance(_ leg: MultisportRace.Leg, _ race: MultisportRace) -> String {
        leg.type == .swim
            ? DistanceFormat.swimDistance(leg.meters, yards: DistanceFormat.usesYards(
                poolLengthMeters: race.poolLengthMeters, unit: settings.distanceUnit))
            : DistanceFormat.distance(leg.meters, unit: settings.distanceUnit)
    }
}

/// What a cardio screen does differently while it is one leg of a race.
struct WatchRaceLegActions {
    let next: CardioType?
    let save: (WatchWorkoutManager.SavedWorkoutSummary) -> Void
    let end: () -> Void
}
