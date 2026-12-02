import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Expansion and history for planned-only exercise rows (movements with no
/// logged sets yet, including rows created by "Use Previous Workout").
extension SessionView {
    func plannedPlanText(for name: String) -> String? {
        SessionViewModel.plannedSetsLine(session: session, exerciseName: name, unit: settings.unit)
    }

    func plannedLastTimeText(for name: String) -> String? {
        plannedLastTimeTexts[name]
    }

    func togglePlannedExpansion(_ name: String) {
        withAnimation(.snappy(duration: 0.2)) {
            if expandedPlannedNames.contains(name) {
                expandedPlannedNames.remove(name)
            } else {
                expandedPlannedNames.insert(name)
            }
        }
        Haptics.selection()
    }

}
