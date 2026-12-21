import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Routes a chosen workout type. Quick Cardio is picker-first, so it asks
    /// for HR before any optional distance/interval setup; every other entry
    /// keeps its existing setup order.
    func start(_ type: WorkoutType) {
        // Only "Other Cardio" carries a custom title; clear any stale one first.
        otherCardioTitle = nil
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
        pendingSwimAfterCardioStart = false
        if type.isStrength {
            // Strength uses the empty-session launch path.
            launchFromPicker(.strength)
        } else if type == .swim {
            if quickCardioFlow {
                begin(.swim)
            } else {
                guard acquireCardio(.swim(id: UUID())) else { return }
                swimPresented = true
            }
        } else if type.usesGPS, let c = type.cardioType {
            if quickCardioFlow {
                begin(.cardioSetup(type))
            } else {
                startOutdoorWithGoal(c)
            }
        } else if type == .hiit {
            // Retired top-level type: never surfaced in the launcher, but an old
            // deep link is treated as an interval session on Other Cardio.
            intervalType = .other
        } else if let c = type.cardioType {
            begin(.timer(c))
        }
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

    /// A Quick Cardio setup screen can be cancelled after the HR gate. Clear its
    /// flow flags only when nothing else is presenting; a successful start sets
    /// cardioType/outdoorType/intervalLaunch before the sheet dismisses, so the
    /// recorder never gets its Coach says card or estimate cleared underneath it.
    func resetAbandonedQuickCardio() {
        guard hrGateKind == nil, cardioGoalFor == nil, intervalType == nil,
              !swimPresented, cardioType == nil, outdoorType == nil,
              intervalLaunch == nil else { return }
        quickCardioFlow = false
        pendingCardioEstimate = nil
        cardioSetupAfterHR = false
        cardioTracksGPS = nil
    }
}
