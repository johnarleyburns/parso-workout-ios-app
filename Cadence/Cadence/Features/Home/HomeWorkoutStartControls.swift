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

/// Today's default Start controls: a compact 2 x 2 grid of Strength, Cardio,
/// Yoga and Easy tiles in the scrolling body.
struct HomeWorkoutStartControls: View {
    let recentCardioTypes: [WorkoutType]
    let onQuickLift: () -> Void
    let onQuickCardio: () -> Void
    let onYoga: () -> Void
    let onSuggested: () -> Void
    let onCardio: (WorkoutType) -> Void
    let onCustomCardio: (String, Bool, CardioTrainingMode, String) -> Void
    let onSuggestedCardio: () -> Void
    let onEasyOptions: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var usableWidth: CGFloat = .infinity

    private enum LaunchTile: String, CaseIterable, Identifiable {
        case strength, cardio, yoga, easy

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .strength: return "Strength"
            case .cardio: return "Cardio"
            case .yoga: return "Yoga"
            case .easy: return "Easy"
            }
        }

        var symbol: String {
            switch self {
            case .strength: return "dumbbell.fill"
            case .cardio: return "bolt.heart.fill"
            case .yoga: return "figure.yoga"
            case .easy: return "leaf.fill"
            }
        }

        var tint: Color {
            switch self {
            case .strength: return CadenceTheme.strength
            case .cardio: return CadenceTheme.cardio
            case .yoga: return CadenceTheme.yoga
            case .easy: return CadenceTheme.success
            }
        }

        var accessibilityIdentifier: String {
            switch self {
            case .strength: return "home.start.strength.quick"
            case .cardio: return "home.start.cardio"
            case .yoga: return "home.start.yoga"
            case .easy: return "home.start.easy"
            }
        }
    }

    private var columnCount: Int {
        if dynamicTypeSize.isAccessibilitySize { return 1 }
        return 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            HomeStartSectionTitle(title: "Start")
                .accessibilityLabel(Text("Start a workout"))
                .accessibilityIdentifier("home.start.anchor")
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
        .accessibilityIdentifier("home.start.workoutList")
    }

    private func launchTile(_ tile: LaunchTile) -> some View {
        HomeStartTile(title: Text(tile.title), symbol: tile.symbol, tint: tile.tint,
                      identifier: tile.accessibilityIdentifier) {
            switch tile {
            case .strength: onQuickLift()
            case .cardio: onQuickCardio()
            case .yoga: onYoga()
            case .easy: onEasyOptions()
            }
        }
    }
}

/// The small capitals above a grid of tiles on Today.
struct HomeStartSectionTitle: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .textCase(.uppercase)
            .tracking(CadenceTheme.sectionLabelTracking)
            .cadenceFont(.bodySemibold)
            .foregroundStyle(CadenceTheme.textSecondary)
            .padding(.leading, CadenceTheme.cardInset)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One tile of the Start and Recent grids.
struct HomeStartTile: View {
    let title: Text
    let symbol: String
    let tint: Color
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: CadenceTheme.chipGap) {
                title
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(tint)
                    .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                    .accessibilityHidden(true)
            }
            // The label starts on the same line as the text above the grid.
            .padding(.leading, CadenceTheme.cardInset)
            .padding(.trailing, CadenceTheme.chipGap)
            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.startTileHeight),
                   alignment: .center)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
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
