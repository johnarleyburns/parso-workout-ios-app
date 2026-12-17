import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Built-in DB++ routines and phone-synced custom routines. Selecting a row
/// opens the shared Strength review screen; nothing starts until Start.
struct WatchStrengthRoutinesView: View {
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) private var customRoutines: [CustomRoutine]
    @State private var builtIn: [WatchStrengthRoutine] = []

    private var customItems: [WatchStrengthRoutine] {
        customRoutines.compactMap { routine in
            guard let plan = try? routine.decodedPlan() else { return nil }
            return WatchStrengthRoutines.custom(plan: plan, id: routine.id)
        }
    }

    var body: some View {
        List {
            if !customItems.isEmpty {
                Section("Custom Routines") {
                    ForEach(customItems) { routine in
                        routineRow(routine)
                    }
                }
            }
            Section("Built-in") {
                ForEach(builtIn) { routine in
                    routineRow(routine)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Routines")
        .accessibilityIdentifier("watchStrength.routines")
        .task { await loadBuiltIn() }
    }

    private func loadBuiltIn() async {
        let loaded = await Task.detached(priority: .userInitiated) {
            WatchStrengthRoutines.builtIn()
        }.value
        guard !Task.isCancelled else { return }
        builtIn = loaded
    }

    private func routineRow(_ routine: WatchStrengthRoutine) -> some View {
        NavigationLink {
            WatchStrengthPreview(launch: routine.launch)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(routine.name)
                    .font(WatchType.bodySemibold)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(routine.exerciseCount) exercises")
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("watchStrength.routine.\(routine.id)")
    }
}
