import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Opens the start page of a chosen workout type.
    func start(_ type: WorkoutType) {
        // Only "Other Cardio" carries a custom title; clear any stale one first.
        otherCardioTitle = nil
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
        pendingSwimAfterCardioStart = false
        if type.isStrength {
            begin(.strength)
        } else if type == .swim {
            guard acquireCardio(.swim(id: UUID())) else { return }
            swimPresented = true
        } else if type != .hiit, let c = type.cardioType {
            startOutdoorWithGoal(c)
        } else {
            // Retired top-level type: never surfaced in the launcher, but an old
            // deep link is treated as an interval session on Other Cardio.
            intervalType = .other
        }
    }

    /// Closes the cardio picker, then opens what was chosen in it.
    func leaveCardioPicker(then open: @escaping () -> Void) {
        afterCardioPicker = open
        cardioPickerPresented = false
    }

    /// "Something else?" from the alternatives sheet → the full cardio picker,
    /// after the sheet finishes dismissing (same one-runloop deferral).
    func openFullCardioPicker() {
        showAlternatives = false
        Task { @MainActor in
            await Task.yield()
            cardioPickerPresented = true
        }
    }
}
