import SwiftUI
import CadencePhoneFeatures

/// Explicit opt-in prompt shown when saving an edited routine that already has
/// scheduled instances. Keeping it a shared modifier keeps both routine
/// editors free of duplicated confirmation copy and state transitions.
struct RoutineSchedulePropagationPrompt: Identifiable {
    let id = UUID()
    let scheduledInstanceCount: Int
    let onChoice: (RoutineSchedulePropagationChoice) -> Void
}

extension View {
    func routineSchedulePropagationPrompt(
        _ request: Binding<RoutineSchedulePropagationPrompt?>
    ) -> some View {
        confirmationDialog(
            "Update scheduled instances?",
            isPresented: Binding(
                get: { request.wrappedValue != nil },
                set: { if !$0 { request.wrappedValue = nil } }),
            titleVisibility: .visible
        ) {
            Button("Update Scheduled Workouts") {
                let pending = request.wrappedValue
                request.wrappedValue = nil
                pending?.onChoice(.updateScheduledInstances)
            }
            Button("Keep Existing") {
                let pending = request.wrappedValue
                request.wrappedValue = nil
                pending?.onChoice(.keepExisting)
            }
            Button("Cancel", role: .cancel) {
                request.wrappedValue = nil
            }
        } message: {
            Text("This routine has scheduled workouts on your calendar. Update them with the new title and exercises? Dates, repeats, and individual skipped or moved days are kept.")
        }
    }
}
