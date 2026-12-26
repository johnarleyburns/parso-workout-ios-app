import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// "Recent" above Start: up to four workouts from the last 12 weeks, in the same
/// grid as Start. Nothing shows without one. Its own view, so loading it never
/// redraws Home.
struct HomeRecentSection: View {
    let refreshKey: HomeDoneTodaySection.RefreshKey
    let onOpen: (HomeRecentPresenter.Item) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The tiles shown last, so Start does not move down when Home opens.
    @AppStorage("home.recent.items") private var stored = Data()

    private var items: [HomeRecentPresenter.Item] {
        HomeRecentPresenter.latest((try? JSONDecoder().decode([HomeRecentPresenter.Item].self, from: stored)) ?? [])
    }

    var body: some View {
        // Never empty, or its loading task would not run.
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            if !items.isEmpty {
                HomeStartSectionTitle(title: "Recent")
                    .accessibilityIdentifier("home.recent.title")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                         count: dynamicTypeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: 12) {
                    ForEach(items) { item in
                        HomeStartTile(title: Text(verbatim: item.title), symbol: item.symbol,
                                      tint: tint(item.target), identifier: "home.recent.\(item.id)") {
                            onOpen(item)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Without a recent workout the section takes no room at all.
        .padding(.bottom, items.isEmpty ? 0 : CadenceTheme.sectionSpacing)
        .task(id: refreshKey) { await load() }
    }

    private func tint(_ target: HomeRecentPresenter.Target) -> Color {
        switch target {
        case .strength: return CadenceTheme.strength
        case .cardio, .race: return CadenceTheme.cardio
        case .yoga: return CadenceTheme.yoga
        }
    }

    /// Reads only the last 12 weeks, off the main actor.
    private func load() async {
        let container = context.container
        let loaded = await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            let now = Date()
            let since = HomeRecentPresenter.since(now)
            let mindfulness = (try? background.fetch(FetchDescriptor<MindfulnessSession>(
                predicate: #Predicate { $0.start >= since }))) ?? []
            return HomeRecentPresenter.items(
                sessions: (try? WorkoutRepository.sessions(since: since, in: background)) ?? [],
                cardio: (try? WorkoutRepository.cardio(since: since, in: background)) ?? [],
                mindfulness: mindfulness, now: now)
        }.value
        guard !Task.isCancelled, loaded != items, let data = try? JSONEncoder().encode(loaded) else { return }
        stored = data
    }
}

extension HomeView {
    /// Opens the start page of a recent workout, set up as it was.
    func openRecent(_ item: HomeRecentPresenter.Item) {
        switch item.target {
        case .strength(let id):
            let match = try? context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == id })).first
            if let session = match { workoutEditorPlan = .from(session: session) }
        case .cardio(let preset) where preset.type == .swim:
            guard acquireCardio(.swim(id: UUID())) else { return }
            cardioStartPreset = preset
            swimPresented = true
        case .cardio(let preset):
            startOutdoorWithGoal(preset.type, preset: preset)
        case .race(let kind, let pool):
            // The triathlon page opens with what it saved last.
            UserDefaults.standard.set(kind.rawValue, forKey: "race.kind")
            UserDefaults.standard.set(pool ?? 0, forKey: "race.pool")
            raceSetupPresented = true
        case .yoga(let routineID):
            yogaPreferredPlanID = routineID
            yogaHomePresented = true
        }
    }
}
