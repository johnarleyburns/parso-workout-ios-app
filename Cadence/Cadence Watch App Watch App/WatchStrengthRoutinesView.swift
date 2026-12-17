import SwiftUI
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Built-in Strength routines (Cladiron Watch v4 screen 104). Personal
/// routines live behind the My routines row and are also available from
/// Routines > Saved.
struct WatchStrengthRoutinesView: View {
    @State private var builtIn: [WatchStrengthRoutine] = []

    var body: some View {
        List {
            ForEach(builtIn) { routine in
                NavigationLink {
                    WatchStrengthPreview(launch: routine.launch)
                } label: {
                    WatchTitleSubtitleCard(
                        title: routine.name,
                        subtitle: routineSubtitle(routine))
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.routine.\(routine.id)")
            }
            NavigationLink {
                WatchSavedRoutinesView()
            } label: {
                WatchTitleSubtitleCard(
                    title: "My routines",
                    subtitle: "",
                    showsChevron: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchStrength.routines.my")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Strength")
        .accessibilityIdentifier("watchStrength.routines")
        .task { await loadBuiltIn() }
    }

    private func routineSubtitle(_ routine: WatchStrengthRoutine) -> String {
        let lifts = routine.exerciseCount == 1 ? "1 lift" : "\(routine.exerciseCount) lifts"
        let sets = routine.launch.planPayload?.strength?.prescriptions
            .reduce(0) { $0 + $1.sets.count } ?? 0
        return sets > 0 ? "\(lifts) · \(sets) sets" : lifts
    }

    private func loadBuiltIn() async {
        let loaded = await Task.detached(priority: .userInitiated) {
            WatchStrengthRoutines.builtIn()
        }.value
        guard !Task.isCancelled else { return }
        builtIn = loaded
    }
}
