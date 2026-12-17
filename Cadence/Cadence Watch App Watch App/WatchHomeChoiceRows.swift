import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchRootView {
    /// Newest first, de-duplicated, matching the phone's recent-cardio menu.
    /// Stop after filling the three visible slots so a long history isn't
    /// filtered/mapped on every Home body evaluation.
    var recentCardioTypes: [WorkoutType] {
        var seen = Set<WorkoutType>()
        var recent: [WorkoutType] = []
        for workout in cardioWorkouts where workout.deletedAt == nil {
            guard let type = WorkoutType(cardioType: workout.typeValue), type != .other,
                  seen.insert(type).inserted else { continue }
            recent.append(type)
            if recent.count == HomeRecentCardioChoices.visibleLimit { break }
        }
        return recent
    }

    /// Strength, Cardio, Intervals, Yoga, current recent activity rows, then
    /// the remaining presentation rows (including More). Only presentation is
    /// reordered; destinations, payloads and callbacks stay in the root.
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
            case .intervals:
                intervalsRow
            case .yoga:
                yogaRow()
            }
        }
    }

    private func launcherItems(recentCardio: [WorkoutType]) -> [WatchLauncherItem] {
        let base = HomeStartList.rows(recentCardio: recentCardio)
        var items: [WatchLauncherItem] = []
        var seen = Set<String>()
        func append(_ item: WatchLauncherItem) {
            guard seen.insert(item.destinationKey).inserted else { return }
            items.append(item)
        }
        for row in base {
            guard case .choice(let option) = row else { continue }
            if case .strength(_) = option { append(WatchLauncherItem(kind: .choice(option), destinationKey: option.id)) }
        }
        for row in base {
            guard case .choice(let option) = row, option == .quickCardio else { continue }
            append(WatchLauncherItem(kind: .choice(option), destinationKey: option.id))
        }
        append(WatchLauncherItem(kind: .intervals, destinationKey: "intervals.hiit"))
        append(WatchLauncherItem(kind: .yoga, destinationKey: "yoga.navigation"))
        for row in base {
            guard case .choice(let option) = row else { continue }
            switch option {
            case .strength(_), .quickCardio, .suggestedCardio:
                continue
            case .cardio(let type):
                if type == .hiit { continue }
                append(WatchLauncherItem(kind: .choice(option), destinationKey: option.id))
            }
        }
        for row in base {
            switch row {
            case .choice(let option):
                let key = option == .cardio(.hiit) ? "intervals.hiit" : option.id
                append(WatchLauncherItem(kind: .choice(option), destinationKey: key))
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
        .buttonStyle(.plain)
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
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier("watch.workoutChoice.moreCardio")
        .accessibilityHint("Shows every cardio workout")
    }

    private var intervalsRow: some View {
        NavigationLink {
            cardioSetupView(for: .hiit)
        } label: {
            WatchLauncherRowLabel(
                title: "Intervals",
                symbol: "clock",
                tint: WatchTone.intervals,
                fill: WatchTone.intervalsDeep,
                showsDisclosure: true)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier("watch.workoutChoice.intervals")
    }

    private func launcherSymbol(for option: HomeWorkoutStartChoice) -> String {
        switch option {
        case .strength: return "arrow.left.arrow.right"
        case .quickCardio: return "heart.fill"
        case .cardio(.hiit), .cardio(.boxing): return "clock"
        default: return option.symbol
        }
    }

    private func launcherFill(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength, .cardio(.weights): return WatchTone.accentSoft
        case .quickCardio: return WatchTone.cardioDeep
        case .cardio(.hiit), .cardio(.boxing): return WatchTone.intervalsDeep
        default: return WatchTone.surface
        }
    }

    private func tint(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength, .cardio(.weights): return WatchTone.accent
        case .quickCardio: return WatchTone.cardio
        case .suggestedCardio: return WatchTone.gold
        case .cardio(.hiit), .cardio(.boxing): return WatchTone.intervals
        case .cardio(.swim): return .teal
        case .cardio(.rowing): return WatchTone.cardio
        case .cardio(.cycle), .cardio(.elliptical), .cardio(.stairClimber): return .indigo
        case .cardio(.run), .cardio(.walk): return .orange
        case .cardio(.other): return .pink
        }
    }
}

struct WatchLauncherItem: Identifiable {
    enum Kind {
        case choice(HomeWorkoutStartChoice)
        case more
        case intervals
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
                .font(WatchType.body)
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
            Text(title)
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsDisclosure {
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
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
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
    }
}

struct WatchAllCardioPicker: View {
    let onStart: (HomeWorkoutStartChoice) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(HomeStartList.moreChoices(), id: \.id) { option in
                Button {
                    onStart(option)
                    dismiss()
                } label: {
                    Label(LocalizedStringKey(option.title), systemImage: option.symbol)
                        .font(WatchType.body)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.allCardio.\(option.id)")
            }
            .navigationTitle("All Cardio")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("watch.allCardio")
    }
}
