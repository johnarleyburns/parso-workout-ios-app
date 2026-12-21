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

/// Today's six two-column launch tiles. Each tile opens its existing reviewed
/// setup flow; All activities lists every remaining supported sport once plus
/// custom activity creation. Nothing here starts a recording directly except
/// Strength, which keeps its established Strength start path.
struct HomeWorkoutStartControls: View {
    let recentCardioTypes: [WorkoutType]
    let onQuickLift: () -> Void
    let onRoutines: () -> Void
    let onYoga: () -> Void
    let onSuggested: () -> Void
    let onCardio: (WorkoutType) -> Void
    let onCustomCardio: (String, Bool, CardioTrainingMode, String) -> Void
    let onSuggestedCardio: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingCustomCardio = false
    @State private var showingAllActivities = false
    @State private var usableWidth: CGFloat = .infinity

    private enum LaunchTile: String, CaseIterable, Identifiable {
        case strength, routines, run, walk, yoga, cycle

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .strength: return "Strength"
            case .routines: return "Routines"
            case .run: return "Run"
            case .walk: return "Walk"
            case .yoga: return "Yoga"
            case .cycle: return "Cycle"
            }
        }

        var symbol: String {
            switch self {
            case .strength: return "dumbbell.fill"
            case .routines: return "list.bullet"
            case .run: return "figure.run"
            case .walk: return "figure.walk"
            case .yoga: return "figure.yoga"
            case .cycle: return "figure.outdoor.cycle"
            }
        }

        var tint: Color {
            switch self {
            case .strength: return CadenceTheme.accentText
            case .routines: return CadenceTheme.partner
            case .run: return CadenceTheme.textSecondary
            case .walk: return CadenceTheme.warmUp
            case .yoga: return CadenceTheme.yogaSoft
            case .cycle: return CadenceTheme.textSecondary
            }
        }

        var accessibilityIdentifier: String {
            switch self {
            case .strength: return "home.start.strength.quick"
            case .routines: return "home.start.routines"
            case .run: return "home.start.run"
            case .walk: return "home.start.walk"
            case .yoga: return "home.start.yoga"
            case .cycle: return "home.start.cycle"
            }
        }
    }

    /// Supplied by Home's background activity projection so this view no longer
    /// owns a duplicate all-cardio @Query on the launch path.
    private var recentCardio: [WorkoutType] { recentCardioTypes }
    private var rows: [HomeStartRow] { HomeStartList.rows(recentCardio: recentCardio) }
    private var recentChoices: [HomeWorkoutStartChoice] {
        rows.compactMap { row in
            guard case .choice(let choice) = row,
                  choice != .strength(.quick), choice != .quickCardio else { return nil }
            return choice
        }
    }

    private var allActivities: [WorkoutType] {
        let leading: [WorkoutType] = [.swim, .boxing, .rowing]
        let remaining = HomeStartList.moreChoices()
            .compactMap { choice -> WorkoutType? in
                guard case .cardio(let type) = choice else { return nil }
                return type
            }
            .filter { !leading.contains($0) && $0 != .other && $0 != .hiit }
        return leading + remaining
    }

    private var columnCount: Int {
        dynamicTypeSize.isAccessibilitySize || usableWidth < 320 ? 1 : 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            HStack(alignment: .center) {
                Text("Start a workout")
                    .cadenceFont(.bodySemibold)
                    .accessibilityIdentifier("home.start.anchor")
                Spacer(minLength: 8)
                Button {
                    Haptics.selection()
                    showingAllActivities = true
                } label: {
                    HStack(spacing: 2) {
                        Text("All activities")
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .accessibilityHidden(true)
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.start.more")
                .accessibilityHint("Shows every activity and custom activity creation")
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                     count: columnCount),
                      alignment: .leading,
                      spacing: 12) {
                ForEach(LaunchTile.allCases) { tile in
                    launchTile(tile)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: HomeStartWidthKey.self, value: proxy.size.width)
            }
        }
        .onPreferenceChange(HomeStartWidthKey.self) { width in
            if width > 0, width != usableWidth { usableWidth = width }
        }
        .sheet(isPresented: $showingAllActivities) {
            NavigationStack {
                List {
                    if !recentChoices.isEmpty {
                        Section("Recent") {
                            ForEach(recentChoices) { choice in
                                Button {
                                    Haptics.selection()
                                    showingAllActivities = false
                                    start(choice)
                                } label: {
                                    Label(LocalizedStringKey(choice.title), systemImage: choice.symbol)
                                }
                            }
                        }
                    }
                    Section("Activities") {
                        ForEach(allActivities, id: \.id) { type in
                            Button {
                                Haptics.selection()
                                showingAllActivities = false
                                onCardio(type)
                            } label: {
                                Label(LocalizedStringKey(type.displayName), systemImage: type.symbol)
                            }
                            .accessibilityIdentifier("home.start.activity.\(type.rawValue)")
                        }
                    }
                    Section {
                        Button {
                            Haptics.selection()
                            showingAllActivities = false
                            showingCustomCardio = true
                        } label: {
                            Label("Custom activity", systemImage: "plus.circle")
                        }
                        .accessibilityIdentifier("home.start.activity.custom")
                    }
                }
                .navigationTitle("All activities")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Close") {
                            showingAllActivities = false
                        }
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
            case .routines: onRoutines()
            case .run: onCardio(.run)
            case .walk: onCardio(.walk)
            case .yoga: onYoga()
            case .cycle: onCardio(.cycle)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: tile.symbol)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(tile.tint)
                    .frame(width: CadenceTheme.rowIconColumn, height: CadenceTheme.rowIconColumn)
                    .background(tile.tint.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                Text(tile.title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .padding(.vertical, 10)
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

    private func start(_ option: HomeWorkoutStartChoice) {
        switch option {
        case .strength(.quick):
            onQuickLift()
        case .strength(.suggested):
            onSuggested()
        case .quickCardio:
            break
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
