import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 routine library reached from Today's Routines row.
/// Strength opens built-in lifting plans, Yoga opens guided flows, and Saved
/// lists the athlete's personal routines from the phone and Watch.
struct WatchRoutinesLibraryView: View {
    var body: some View {
        List {
            NavigationLink {
                WatchStrengthRoutinesView()
            } label: {
                WatchTitleSubtitleCard(
                    title: "Strength",
                    subtitle: "Lifting plans",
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
                    title: "Yoga",
                    subtitle: "Guided flows",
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
                    title: "Saved",
                    subtitle: "My routines",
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
        .navigationTitle("Routines")
        .accessibilityIdentifier("watchRoutines.library")
    }
}

/// Saved personal routines from both Strength and Yoga.
struct WatchSavedRoutinesView: View {
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) private var customRoutines: [CustomRoutine]
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @State private var customYoga: [YogaRoutinePlan] = []

    private var customStrength: [WatchStrengthRoutine] {
        customRoutines.compactMap { routine in
            guard let plan = try? routine.decodedPlan() else { return nil }
            return WatchStrengthRoutines.custom(plan: plan, id: routine.id)
        }
    }

    var body: some View {
        List {
            if customStrength.isEmpty && customYoga.isEmpty {
                Text("No saved routines yet.")
                    .font(WatchType.body)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchRoutines.saved.empty")
            }
            if !customStrength.isEmpty {
                Section("Custom Routines") {
                    ForEach(customStrength) { routine in
                        NavigationLink {
                            WatchStrengthPreview(launch: routine.launch)
                        } label: {
                            WatchTitleSubtitleCard(
                                title: routine.name,
                                subtitle: "Strength · \(routine.exerciseCount) lifts")
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                        .accessibilityIdentifier("watchRoutines.saved.\(routine.id)")
                    }
                }
            }
            if !customYoga.isEmpty {
                Section("Custom Routines") {
                    ForEach(customYoga) { plan in
                        NavigationLink {
                            WatchYogaRoutineDetailView(plan: plan)
                        } label: {
                            WatchTitleSubtitleCard(
                                title: plan.title,
                                subtitle: "Yoga · \(plan.poseCount) poses")
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                        .accessibilityIdentifier("watchRoutines.saved.yoga.\(plan.id)")
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Saved")
        .task(id: locale.identifier) { await loadYoga() }
    }

    private func loadYoga() async {
        let catalog: YogaCatalog? = await Task.detached(priority: .userInitiated) {
            try? await YogaCatalogCache.shared.catalog()
        }.value
        guard let catalog else { return }
        let rows = (try? CustomYogaRoutineStore.all(in: context)) ?? []
        customYoga = rows.compactMap { try? CustomYogaRoutineStore.plan(for: $0, catalog: catalog) }
    }
}
