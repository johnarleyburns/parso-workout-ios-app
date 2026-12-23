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

/// Today's default Start controls: only the two primary activities, Strength
/// and Cardio, in the scrolling body. Every other activity (and custom cardio)
/// stays reachable through the "All activities" overflow sheet.
struct HomeWorkoutStartControls: View {
    let recentCardioTypes: [WorkoutType]
    let onQuickLift: () -> Void
    let onQuickCardio: () -> Void
    let onRoutines: () -> Void
    let onYoga: () -> Void
    let onSuggested: () -> Void
    let onCardio: (WorkoutType) -> Void
    let onCustomCardio: (String, Bool, CardioTrainingMode, String) -> Void
    let onSuggestedCardio: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingAllActivities = false
    @State private var showingCustomCardio = false
    @State private var usableWidth: CGFloat = .infinity

    private enum LaunchTile: String, CaseIterable, Identifiable {
        case strength, cardio, yoga

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .strength: return "Strength"
            case .cardio: return "Cardio"
            case .yoga: return "Yoga"
            }
        }

        var symbol: String {
            switch self {
            case .strength: return "dumbbell.fill"
            case .cardio: return "bolt.heart.fill"
            case .yoga: return "figure.yoga"
            }
        }

        var tint: Color {
            switch self {
            case .strength: return CadenceTheme.strength
            case .cardio: return CadenceTheme.cardio
            case .yoga: return CadenceTheme.yoga
            }
        }

        var accessibilityIdentifier: String {
            switch self {
            case .strength: return "home.start.strength.quick"
            case .cardio: return "home.start.cardio"
            case .yoga: return "home.start.yoga"
            }
        }
    }

    /// Supplied by Home's background activity projection so this view no longer
    /// owns a duplicate all-cardio @Query on the launch path.
    private var recentCardio: [WorkoutType] { recentCardioTypes }

    private var columnCount: Int {
        if dynamicTypeSize.isAccessibilitySize { return 1 }
        if usableWidth < 280 { return 2 }
        return 3
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            HStack(alignment: .center) {
                CadenceSectionLabel("Start")
                    .accessibilityLabel(Text("Start a workout"))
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
                CardioTypePickerView(
                    onSelect: { type in
                        showingAllActivities = false
                        onCardio(type)
                    },
                    onOther: { description, gps, mode, protocolID in
                        showingAllActivities = false
                        onCustomCardio(description, gps, mode, protocolID)
                    })
            }
            .accessibilityIdentifier("home.start.moreList")
        }
        .sheet(isPresented: $showingCustomCardio) {
            NavigationStack {
                OtherCardioEntryView(onStart: { description, gps, mode, protocolID in
                    showingCustomCardio = false
                    onCustomCardio(description, gps, mode, protocolID)
                })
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
            case .yoga: onYoga()
            }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: tile.symbol)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(tile.tint)
                    .frame(width: CadenceTheme.rowIconColumn, height: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                Text(tile.title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .center)
            .padding(.horizontal, CadenceTheme.chipGap)
            .padding(.vertical, 10)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(tile.accessibilityIdentifier)
        .accessibilityLabel(Text(tile.title))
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
