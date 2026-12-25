import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 routine library — top-level pager face between Muscles
/// and Workouts. Strength opens built-in lifting plans, Yoga opens guided
/// flows, and Saved lists the athlete's personal routines from phone/Watch.
struct WatchRoutinesLibraryView: View {
    /// Page-style TabView builds every sibling page; keep the destination
    /// links out of the tree until Routines is actually on screen.
    var isActive: Bool = true

    var body: some View {
        if isActive {
            content
        } else {
            Color.clear
        }
    }

    private var content: some View {
        List {
            NavigationLink {
                WatchStrengthRoutinesView()
            } label: {
                WatchTitleSubtitleCard(
                    title: String(localized: "Strength"),
                    subtitle: String(localized: "Lifting plans"),
                    icon: "dumbbell.fill",
                    iconColor: WatchTone.accent,
                    fill: WatchTone.accentSoft,
                    showsChevron: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchRoutines.strength")

            NavigationLink {
                WatchYogaHomeView()
            } label: {
                WatchTitleSubtitleCard(
                    title: String(localized: "Yoga"),
                    subtitle: String(localized: "Guided flows"),
                    icon: "figure.yoga",
                    iconColor: WatchTone.yoga,
                    fill: WatchTone.yogaDeep,
                    showsChevron: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchRoutines.yoga")

            NavigationLink {
                WatchSavedRoutinesView()
            } label: {
                WatchTitleSubtitleCard(
                    title: String(localized: "Saved"),
                    subtitle: String(localized: "My routines"),
                    icon: "list.bullet",
                    iconColor: WatchTone.cardio,
                    fill: WatchTone.cardioDeep,
                    showsChevron: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchRoutines.saved")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Routines", showsBack: false)
        .accessibilityIdentifier("watchRoutines.library")
    }
}

/// Saved personal routines from both Strength and Yoga.
struct WatchSavedRoutinesView: View {
    var previewStrength: [WatchStrengthRoutine]? = nil
    var previewYoga: [YogaRoutinePlan]? = nil
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) private var customRoutines: [CustomRoutine]
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var customStrength: [WatchStrengthRoutine] = []
    @State private var customYoga: [YogaRoutinePlan] = []

    private var routineKey: String {
        customRoutines.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.payloadData.count)"
        }.joined(separator: ",")
    }

    private var visibleYoga: [YogaRoutinePlan] { previewYoga ?? customYoga }

    var body: some View {
        List {
            if customStrength.isEmpty && visibleYoga.isEmpty {
                Text("No saved routines yet.")
                    .watchBody()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchRoutines.saved.empty")
            }
            Section {
                ForEach(customStrength) { routine in
                    NavigationLink {
                        WatchStrengthPreview(launch: routine.launch)
                    } label: {
                        WatchTitleSubtitleCard(
                            title: routine.name,
                            subtitle: String(localized: "Strength · \(routine.exerciseCount) lifts"))
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watchRoutines.saved.\(routine.id)")
                }
                ForEach(visibleYoga) { plan in
                    NavigationLink {
                        WatchYogaRoutineDetailView(plan: plan)
                    } label: {
                        WatchTitleSubtitleCard(
                            title: plan.title,
                            subtitle: String(localized: "Yoga · \(plan.poseCount) poses"))
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watchRoutines.saved.yoga.\(plan.id)")
                }
                WatchBackButton { dismiss() }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watchRoutines.saved.dismiss")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Saved")
        .task(id: "\(locale.identifier)|\(routineKey)") { await loadSaved() }
    }

    /// Decodes saved strength routines off the main actor so scrolling the
    /// Watch list never walks SwiftData rows and routine JSON in `body`.
    private func loadSaved() async {
        let container = context.container
        let previewStrengthRows = previewStrength
        let previewYogaRows = previewYoga
        let loaded = await Task.detached(priority: .utility) { () -> ([WatchStrengthRoutine], [YogaRoutinePlan]) in
            let strength: [WatchStrengthRoutine]
            if let previewStrengthRows {
                strength = previewStrengthRows
            } else {
                let background = ModelContext(container)
                let routines = (try? background.fetch(FetchDescriptor<CustomRoutine>(
                    predicate: #Predicate { $0.deletedAt == nil },
                    sortBy: [SortDescriptor(\CustomRoutine.name)]))) ?? []
                strength = routines.compactMap { routine in
                    guard let plan = try? routine.decodedPlan() else { return nil }
                    return WatchStrengthRoutines.custom(plan: plan, id: routine.id)
                }
            }
            let yoga: [YogaRoutinePlan]
            if let previewYogaRows {
                yoga = previewYogaRows
            } else {
                let catalog = try? await YogaCatalogCache.shared.catalog()
                if let catalog {
                    let background = ModelContext(container)
                    let routines = (try? background.fetch(FetchDescriptor<CustomYogaRoutine>(
                        predicate: #Predicate { $0.deletedAt == nil },
                        sortBy: [SortDescriptor(\CustomYogaRoutine.name)]))) ?? []
                    yoga = routines.compactMap { routine in
                        guard let payload = try? routine.decodedPayload() else { return nil }
                        return CustomYogaRoutineFactory.plan(id: routine.id,
                                                             payload: payload,
                                                             catalog: catalog)
                    }
                } else {
                    yoga = []
                }
            }
            return (strength, yoga)
        }.value
        guard !Task.isCancelled else { return }
        customStrength = loaded.0
        customYoga = loaded.1
    }
}
