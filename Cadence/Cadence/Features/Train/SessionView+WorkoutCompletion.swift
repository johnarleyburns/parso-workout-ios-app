import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    var workoutCompleteSummary: String {
        let sets = session.orderedSets.filter { !$0.isWarmup }.count
        let exercises = session.exercisesInOrder.count
        return String(localized: "\(sets) sets across \(exercises) exercises")
    }

    @ViewBuilder
    var workoutCompleteSheetView: some View {
        WorkoutCompleteSheet(
            title: session.title.isEmpty ? String(localized: "Workout") : session.title,
            summary: workoutCompleteSummary,
            onCoolDown: {
                // Same hand-off as Done: dismissal must not reopen set entry.
                workoutCompleteEnding = true
                showWorkoutCompletePrompt = false
                refreshStrengthSheetsAfterTransition { startCooldown() }
            },
            onDone: {
                workoutCompleteEnding = true
                showWorkoutCompletePrompt = false
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(280))
                    guard !Task.isCancelled else { return }
                    endWorkout()
                }
            },
            onDismiss: {
                showWorkoutCompletePrompt = false
            })
    }

    /// Called when the completion sheet is dismissed. A Done tap hands off to
    /// endWorkout; any other dismissal leaves the active workout open with the
    /// last exercise ready for an extra set and Add Exercise still available.
    func handleWorkoutCompleteSheetDismissed() {
        if workoutCompleteEnding {
            workoutCompleteEnding = false
            return
        }
        if strengthRestVisible {
            rest.skip()
            syncRestEnd(to: nil)
            strengthRestVisible = false
        }
        if let target = strengthSetFlow.loggedSet?.exerciseID ?? cache.state.contexts.last?.exerciseID,
           exerciseForID(target) != nil {
            strengthFocusExerciseID = target
            strengthFocusEditingSetID = nil
            strengthExtraSetExerciseID = target
            strengthFocusDraft = nil
            refreshStrengthFocusDraftSoon()
        }
    }

    @ViewBuilder
    var liveRoutineDetailsSheetView: some View {
        StrengthLiveRoutineDetailsSheet(
            title: String(localized: "Exercise List"),
            rows: LiveRoutineDetailsPresenter.rows(contexts: cache.state.contexts,
                                                   unit: settings.unit),
            onClose: { liveRoutineDetailsPresented = false })
    }
}
