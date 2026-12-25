import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Built-in Strength routines (Cladiron Watch v4 screen 104). Personal
/// routines live behind the My routines row and are also available from
/// Routines > Saved.
struct WatchStrengthRoutinesView: View {
    var previewBuiltIn: [WatchStrengthRoutine]? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var builtIn: [WatchStrengthRoutine] = []

    var body: some View {
        List {
            NavigationLink {
                WatchSavedRoutinesView()
            } label: {
                WatchTitleSubtitleCard(
                    title: String(localized: "My routines"),
                    subtitle: "",
                    showsChevron: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchStrength.routines.my")

            ForEach(builtIn) { routine in
                NavigationLink {
                    WatchRoutineOverviewView(routine: routine)
                } label: {
                    WatchTitleSubtitleCard(
                        title: routine.name,
                        subtitle: routineSubtitle(routine))
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.routine.\(routine.id)")
            }
            WatchBackButton { dismiss() }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.routines.dismiss")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Strength")
        .accessibilityIdentifier("watchStrength.routines")
        .task { await loadBuiltIn() }
    }

    private func routineSubtitle(_ routine: WatchStrengthRoutine) -> String {
        let lifts = String(localized: "\(routine.exerciseCount) lifts")
        let sets = routine.launch.planPayload?.strength?.prescriptions
            .reduce(0) { $0 + $1.sets.count } ?? 0
        return sets > 0 ? String(localized: "\(lifts) · \(sets) \(String(localized: "sets"))") : lifts
    }

    private func loadBuiltIn() async {
        if let previewBuiltIn {
            builtIn = previewBuiltIn
            return
        }
        let loaded = await Task.detached(priority: .userInitiated) {
            WatchStrengthRoutines.builtIn()
        }.value
        guard !Task.isCancelled else { return }
        builtIn = loaded
    }
}
