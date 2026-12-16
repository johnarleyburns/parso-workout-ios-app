import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private struct HomeStartWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// P054 launch shortcuts: Strength, Cardio, Intervals and Yoga in a 2 × 2
/// equal tile grid (one column below 320 pt usable content width or at
/// accessibility Dynamic Type sizes). Every tile opens its existing selection
/// or setup flow and never starts a workout directly.
struct HomeWorkoutStartControls: View {
    let onQuickLift: () -> Void
    let onQuickCardio: () -> Void
    let onIntervals: () -> Void
    let onYoga: () -> Void
    let onSuggested: () -> Void
    let onCardio: (WorkoutType) -> Void
    let onCustomCardio: (String, Bool, CardioTrainingMode, String) -> Void
    let onSuggestedCardio: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingCustomCardio = false
    @State private var showingAllCardio = false
    @State private var usableWidth: CGFloat = .infinity
    @Query(sort: \CardioWorkout.start, order: .reverse) private var cardioWorkouts: [CardioWorkout]

    private enum LaunchTile: String, CaseIterable, Identifiable {
        case strength, cardio, intervals, yoga

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .strength: return "Strength"
            case .cardio: return "Cardio"
            case .intervals: return "Intervals"
            case .yoga: return "Yoga"
            }
        }

        var symbol: String {
            switch self {
            case .strength: return "dumbbell.fill"
            case .cardio: return "bolt.heart.fill"
            case .intervals: return "timer"
            case .yoga: return "figure.yoga"
            }
        }

        var accessibilityIdentifier: String {
            switch self {
            case .strength: return "home.start.strength.quick"
            case .cardio: return "home.start.cardio.quick"
            case .intervals: return "home.start.intervals"
            case .yoga: return "home.start.yoga"
            }
        }
    }

    /// The three most recently logged cardio types, newest first, deduplicated.
    private var recentCardio: [WorkoutType] {
        let logged = cardioWorkouts
            .filter { $0.deletedAt == nil }
            .compactMap { WorkoutType(cardioType: $0.typeValue) }
            .filter { $0 != .other }
        return HomeRecentCardioChoices.recent(logged)
    }

    private var rows: [HomeStartRow] { HomeStartList.rows(recentCardio: recentCardio) }
    private var recentChoices: [HomeWorkoutStartChoice] {
        rows.compactMap { row in
            guard case .choice(let choice) = row,
                  choice != .strength(.quick), choice != .quickCardio else { return nil }
            return choice
        }
    }

    private var columnCount: Int {
        dynamicTypeSize.isAccessibilitySize || usableWidth < 320 ? 1 : 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            Text("Start a Workout")
                .cadenceFont(.bodySemibold)
                .padding(.bottom, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                     count: columnCount),
                      alignment: .leading,
                      spacing: 12) {
                ForEach(LaunchTile.allCases) { tile in
                    launchTile(tile)
                }
            }
            recentCardioMenu
            moreRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: HomeStartWidthKey.self, value: proxy.size.width)
            }
        }
        .onPreferenceChange(HomeStartWidthKey.self) { width in
            if width > 0 { usableWidth = width }
        }
        .sheet(isPresented: $showingAllCardio) {
            NavigationStack {
                List(HomeStartList.moreChoices(), id: \.id) { option in
                    Button {
                        Haptics.selection()
                        showingAllCardio = false
                        start(option)
                    } label: {
                        Label(LocalizedStringKey(option.title), systemImage: option.symbol)
                    }
                }
                .navigationTitle("All Cardio")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { showingAllCardio = false }
                    }
                }
            }
            .accessibilityIdentifier("home.start.moreList")
        }
        .sheet(isPresented: $showingCustomCardio) {
            NavigationStack {
                OtherCardioEntryView { description, gps, mode, protocolID in
                    showingCustomCardio = false
                    onCustomCardio(description, gps, mode, protocolID)
                }
            }
        }
        .accessibilityIdentifier("home.start.workoutList")
    }

    private func launchTile(_ tile: LaunchTile) -> some View {
        Button {
            Haptics.selection()
            switch tile {
            case .strength: onQuickLift()
            case .cardio: onQuickCardio()
            case .intervals: onIntervals()
            case .yoga: onYoga()
            }
        } label: {
            VStack(spacing: CadenceTheme.cardContentGap) {
                Image(systemName: tile.symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .accessibilityHidden(true)
                Text(tile.title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: max(88, CadenceTheme.rowMinHeight), alignment: .center)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .padding(.vertical, 12)
            .background(CadenceTheme.cardBackground,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                    .strokeBorder(CadenceTheme.separator, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(tile.accessibilityIdentifier)
        .accessibilityLabel(Text(tile.title))
    }

    private var recentCardioMenu: some View {
        Menu {
            ForEach(recentChoices) { choice in
                Button {
                    Haptics.selection()
                    start(choice)
                } label: {
                    Label(LocalizedStringKey(choice.title), systemImage: choice.symbol)
                }
            }
            Divider()
            Button {
                Haptics.selection()
                showingAllCardio = true
            } label: {
                Label("All cardio", systemImage: "ellipsis.circle")
            }
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                Text("Recent: \(recentChoices.map(\.title).joined(separator: " · "))")
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .background(CadenceTheme.cardBackground,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("home.start.recentCardio")
        .accessibilityHint("Shows recent cardio and the full cardio catalog")
    }

    private var moreRow: some View {
        Button {
            Haptics.selection()
            showingAllCardio = true
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                Text("More…")
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .background(CadenceTheme.cardBackground,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.start.more")
        .accessibilityHint("Shows every cardio workout")
    }

    private func start(_ option: HomeWorkoutStartChoice) {
        switch option {
        case .strength(.quick):
            onQuickLift()
        case .strength(.suggested):
            onSuggested()
        case .quickCardio:
            onQuickCardio()
        case .cardio(.other):
            showingCustomCardio = true
        case .cardio(let type):
            onCardio(type)
        case .suggestedCardio:
            onSuggestedCardio()
        }
    }
}

struct HomePreviousStrengthWorkouts: View {
    @State private var selectedPlan: EditablePlan?
    let onStart: (EditablePlan) -> Void
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    var body: some View {
        List {
            let previous = Array(sessions.lazy.filter(\.countsAsStrengthHistory).prefix(20))
            if previous.isEmpty { Text("No previous strength workouts yet.") }
            ForEach(previous) { session in
                Button { selectedPlan = .from(session: session) } label: {
                    VStack(alignment: .leading) {
                        Text(session.title.isEmpty ? "Workout" : session.title)
                        Text(session.date.formatted(date: .abbreviated, time: .omitted)).cadenceFont(.caption)
                    }
                }
            }
        }
        .navigationTitle("Previous")
        .sheet(item: $selectedPlan) { plan in
            NavigationStack {
                WorkoutPlanEditor(plan: plan, onStart: onStart)
            }
        }
    }
}
