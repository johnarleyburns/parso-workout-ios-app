import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The inline workout list on Today. Field testing moved this out of a popup
/// and removed its Start button: tapping a row starts that workout directly,
/// exactly like the Watch launcher. On iPad the same ordered choices become a
/// four-column grid so the start surface matches the dashboard's wider canvas.
struct HomeWorkoutStartControls: View {
    let onQuickLift: () -> Void
    let onQuickCardio: () -> Void
    let onSuggested: () -> Void
    let onCardio: (WorkoutType) -> Void
    let onCustomCardio: (String, Bool, CardioTrainingMode, String) -> Void
    let onSuggestedCardio: () -> Void
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingCustomCardio = false
    @State private var showingAllCardio = false
    @Query(sort: \CardioWorkout.start, order: .reverse) private var cardioWorkouts: [CardioWorkout]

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
        HomeStartList.recentChoices(recentCardio: recentCardio)
    }

    /// The iPad start surface is explicitly four equal columns, matching the
    /// dashboard's first two rows. Accessibility sizes fall back to the phone
    /// list so labels keep their full width.
    private var columnCount: Int {
        horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize ? 4 : 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Start a Workout")
                .font(CadenceType.bodySemibold)
                .padding(.bottom, 8)
            if columnCount > 1 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                         count: columnCount),
                          alignment: .leading,
                          spacing: 12) {
                    ForEach(rows) { item in
                        gridItem(item)
                    }
                }
            } else {
                phoneStartLayout
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    /// Phone hierarchy: two immediate starts, then one menu for recent cardio
    /// and the full catalog. iPad keeps the four-column grid above.
    private var phoneStartLayout: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                phonePrimaryButton(.strength(.quick))
                phonePrimaryButton(.quickCardio)
            }
            recentCardioMenu
        }
    }

    private func phonePrimaryButton(_ option: HomeWorkoutStartChoice) -> some View {
        let tint = tint(for: option)
        return Button {
            Haptics.selection()
            start(option)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: option.symbol)
                    .font(CadenceType.title)
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.14), in: Circle())
                Text(LocalizedStringKey(option.title))
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
            .padding(12)
            .background(tint.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.start.\(option.id)")
        .accessibilityHint("Starts \(option.title)")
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
            HStack(spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(.secondary)
                Text("Recent: \(recentChoices.map(\.title).joined(separator: " · "))")
                    .font(CadenceType.bodyMedium)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 48)
            .padding(.horizontal, 12)
            .background(.background.secondary,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("home.start.recentCardio")
        .accessibilityHint("Shows recent cardio and the full cardio catalog")
    }

    private func row(_ option: HomeWorkoutStartChoice) -> some View {
        let tint = tint(for: option)
        return Button {
            Haptics.selection()
            start(option)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: option.symbol)
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.14), in: Circle())
                Text(LocalizedStringKey(option.title))
                    .font(CadenceType.bodyMedium)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 48)
            .background(tint.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.start.\(option.id)")
        .accessibilityHint("Starts \(option.title)")
    }

    @ViewBuilder
    private func gridItem(_ item: HomeStartRow) -> some View {
        switch item {
        case .choice(let option):
            gridButton(option)
        case .more:
            gridMoreButton
        }
    }

    private func gridButton(_ option: HomeWorkoutStartChoice) -> some View {
        let tint = tint(for: option)
        return Button {
            Haptics.selection()
            start(option)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: option.symbol)
                    .font(CadenceType.title)
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(tint.opacity(0.14), in: Circle())
                Text(LocalizedStringKey(option.title))
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .padding(12)
            .background(tint.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.start.\(option.id)")
        .accessibilityHint("Starts \(option.title)")
    }

    private var gridMoreButton: some View {
        Button {
            Haptics.selection()
            showingAllCardio = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "ellipsis.circle")
                    .font(CadenceType.title)
                    .foregroundStyle(.secondary)
                    .frame(width: 38, height: 38)
                    .background(Color.secondary.opacity(0.14), in: Circle())
                Text("More…")
                    .font(CadenceType.bodySemibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .padding(12)
            .background(Color.secondary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.start.more")
        .accessibilityHint("Shows every cardio workout")
    }

    private var moreRow: some View {
        Button {
            Haptics.selection()
            showingAllCardio = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "ellipsis.circle")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(Color.secondary.opacity(0.14), in: Circle())
                Text("More…")
                    .font(CadenceType.bodyMedium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 48)
            .background(Color.secondary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    /// Warm strength green, cardio coral/teal, and suggestion amber. These are
    /// intentional role colors, all backed by system colors for dark mode and
    /// Increase Contrast.
    private func tint(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength(.quick): return .green
        case .strength(.suggested): return .orange
        case .quickCardio: return .orange
        case .suggestedCardio: return .orange
        case .cardio(.weights): return .green
        case .cardio(.hiit), .cardio(.boxing): return .red
        case .cardio(.swim): return .teal
        case .cardio(.rowing): return .blue
        case .cardio(.cycle), .cardio(.elliptical), .cardio(.stairClimber): return .indigo
        case .cardio(.run), .cardio(.walk): return .orange
        case .cardio(.other): return .pink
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
                        Text(session.date.formatted(date: .abbreviated, time: .omitted)).font(CadenceType.caption)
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
