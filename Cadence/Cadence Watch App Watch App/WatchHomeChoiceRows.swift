import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Value-only projection of one recent cardio row, so the mapping rule stays
/// testable without touching SwiftData models on the Watch render path.
struct WatchRecentCardioSample: Sendable {
    let type: WorkoutType?
    let isDeleted: Bool
}

enum WatchRecentCardioMapping {
    /// Newest first, de-duplicated, matching the phone's recent-cardio menu.
    static func types(from workouts: [WatchRecentCardioSample]) -> [WorkoutType] {
        var seen = Set<WorkoutType>()
        var recent: [WorkoutType] = []
        for workout in workouts where !workout.isDeleted {
            guard let type = workout.type, type != .other,
                  seen.insert(type).inserted else { continue }
            recent.append(type)
            if recent.count == HomeRecentCardioChoices.visibleLimit { break }
        }
        return recent
    }
}

extension WatchRootView {
    /// Strength, concrete recent cardio rows, Yoga, then More. The generic
    /// "Cardio" and top-level "Intervals" shortcuts are intentionally absent:
    /// every concrete cardio row opens its setup screen where Steady state or
    /// Intervals is chosen. Only presentation is reordered; destinations,
    /// payloads and callbacks stay in the root.
    @ViewBuilder
    func homeWorkoutChoiceRows<Yoga: View>(
        selection: Binding<WatchHomeWorkoutSelection>,
        recentCardio: [WorkoutType],
        @ViewBuilder yogaRow: @escaping () -> Yoga
    ) -> some View {
        let items = launcherItems(recentCardio: recentCardio)
        ForEach(items) { item in
            switch item.kind {
            case .choice(let option):
                choiceRow(option, selection: selection)
            case .more:
                moreCardioRow
            case .yoga:
                yogaRow()
            }
        }
    }

    private func launcherItems(recentCardio: [WorkoutType]) -> [WatchLauncherItem] {
        let base = HomeStartList.rows(recentCardio: recentCardio)
        var recentChoiceByType: [WorkoutType: HomeWorkoutStartChoice] = [:]
        for row in base {
            if case .choice(let option) = row,
               case .cardio(let type) = option, type != .hiit {
                recentChoiceByType[type] = option
            }
        }
        var items: [WatchLauncherItem] = []
        var seen = Set<String>()
        func append(_ item: WatchLauncherItem) {
            guard seen.insert(item.destinationKey).inserted else { return }
            items.append(item)
        }
        let strength = HomeWorkoutStartChoice.strength(.quick)
        append(WatchLauncherItem(kind: .choice(strength), destinationKey: strength.id))
        // Cladiron Watch v4 Today order: Strength, Run, Walk, Yoga,
        // Cycle, Swim, Boxing, Row, then All Cardio. Routines is its own
        // top-level pager face, not a Home row. Concrete cardio rows still
        // open the Steady state / Intervals chooser; there is no generic
        // Cardio or top-level Intervals row.
        let sports: [WorkoutType] = [.run, .walk, .cycle, .swim, .boxing, .rowing]
        for type in sports {
            if type == .cycle {
                append(WatchLauncherItem(kind: .yoga, destinationKey: "yoga.navigation"))
            }
            let option = recentChoiceByType[type] ?? .cardio(type)
            append(WatchLauncherItem(kind: .choice(option), destinationKey: option.id))
        }
        for row in base {
            switch row {
            case .choice(let option):
                switch option {
                case .strength(.quick), .cardio:
                    continue
                case .quickCardio, .suggestedCardio, .strength:
                    // Coach's Pick lives inside the Strength chooser; Cardio
                    // and Intervals are modes inside each concrete cardio row.
                    continue
                }
            case .more:
                append(WatchLauncherItem(kind: .more, destinationKey: "more.cardio"))
            }
        }
        return items
    }

    @ViewBuilder
    private func choiceRow(_ option: HomeWorkoutStartChoice,
                           selection: Binding<WatchHomeWorkoutSelection>) -> some View {
        Button {
            WatchHaptics.tap()
            selection.wrappedValue.selectAndStart(option)
            selection.wrappedValue.persist()
        } label: {
            WatchLauncherRowLabel(
                title: LocalizedStringKey(option.title),
                symbol: launcherSymbol(for: option),
                tint: tint(for: option),
                fill: launcherFill(for: option),
                showsDisclosure: true)
        }
        .buttonStyle(.watchTap)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier("watch.workoutChoice.\(option.id)")
        .accessibilityHint(Text("Starts or opens \(option.title)"))
    }

    private var moreCardioRow: some View {
        Button {
            WatchHaptics.tap()
            showingAllCardio = true
        } label: {
            WatchLauncherRowLabel(
                title: "All Cardio",
                symbol: "ellipsis.circle",
                tint: WatchTone.secondary,
                fill: WatchTone.surface,
                showsDisclosure: true)
        }
        .buttonStyle(.watchTap)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier("watch.workoutChoice.moreCardio")
        .accessibilityHint("Shows every cardio workout")
    }

    private func launcherSymbol(for option: HomeWorkoutStartChoice) -> String {
        switch option {
        case .strength: return "dumbbell.fill"
        case .quickCardio: return "heart.fill"
        case .cardio(.hiit), .cardio(.boxing): return "clock"
        default: return option.symbol
        }
    }

    private func launcherFill(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength, .cardio(.weights): return WatchTone.accentSoft
        case .quickCardio: return WatchTone.cardioDeep
        case .cardio(.run), .cardio(.walk): return WatchTone.intervalsDeep
        case .cardio(.hiit): return WatchTone.intervalsDeep
        default: return WatchTone.surface
        }
    }

    private func tint(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength, .cardio(.weights): return WatchTone.accent
        case .quickCardio: return WatchTone.cardio
        case .suggestedCardio: return WatchTone.gold
        case .cardio(.run), .cardio(.walk), .cardio(.hiit): return WatchTone.intervals
        default: return WatchTone.primary
        }
    }
}

struct WatchLauncherItem: Identifiable {
    enum Kind {
        case choice(HomeWorkoutStartChoice)
        case more
        case yoga
    }

    let kind: Kind
    let destinationKey: String
    var id: String { destinationKey }
}

struct WatchLauncherRowLabel: View {
    let title: LocalizedStringKey
    let symbol: String
    let tint: Color
    var fill: Color = WatchTone.surface
    var showsDisclosure = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .watchBody()
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
            Text(title)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsDisclosure {
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
            }
        }
        .frame(minHeight: 48, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
    }
}

struct WatchYogaLauncherRow: View {
    var body: some View {
        NavigationLink {
            WatchYogaHomeView()
        } label: {
            WatchLauncherRowLabel(
                title: "Yoga",
                symbol: "figure.yoga",
                tint: WatchTone.yoga,
                fill: WatchTone.yogaDeep,
                showsDisclosure: true)
        }
        .buttonStyle(.watchTap)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
    }
}

struct WatchAllCardioPicker: View {
    let onStart: (HomeWorkoutStartChoice) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    WatchRaceSetupView { dismiss() }
                } label: {
                    Label("Triathlon", systemImage: "flag.checkered")
                        .watchBody()
                        .frame(minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("watch.allCardio.race")
                ForEach(HomeStartList.moreChoices(), id: \.id) { option in
                    Button {
                        onStart(option)
                        dismiss()
                    } label: {
                        Label(LocalizedStringKey(option.title), systemImage: option.symbol)
                            .watchBody()
                            .frame(minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.allCardio.\(option.id)")
                }
                WatchBackButton { dismiss() }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watch.allCardio.dismiss")
            }
            .watchScreenTitle("All Cardio", showsBack: false)
        }
        .accessibilityIdentifier("watch.allCardio")
    }
}


extension WatchRootView {
    /// Settings lives at the very bottom of the Home list as a real,
    /// tappable row. The old trailing gear overlay was not receiving taps on
    /// the paged home face.
    var settingsRow: some View {
        NavigationLink { WatchSettingsView() } label: {
            WatchLauncherRowLabel(
                title: "Settings",
                symbol: "gearshape",
                tint: WatchTone.secondary,
                fill: WatchTone.surface,
                showsDisclosure: true)
        }
        .buttonStyle(.watchTap)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityLabel(Text("Settings"))
        .accessibilityIdentifier("watch.settings")
    }

}
