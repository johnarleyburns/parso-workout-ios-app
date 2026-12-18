import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The existing Finish workout confirmation, moved from the bottom control bar
/// to the overflow menu path. The destructive Finish stays separated from the
/// Log set action.
struct SessionFinishConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onFinish: () -> Void
    let onCoolDown: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Finish workout?", isPresented: $isPresented,
                                   titleVisibility: .visible) {
            Button("Cool down, then finish") { onCoolDown() }
                .accessibilityIdentifier("workout.endCoolDown")
            Button("Finish", role: .destructive) { onFinish() }
                .accessibilityIdentifier("workout.endConfirm")
            Button("Keep going", role: .cancel) { }
                .accessibilityIdentifier("workout.endCancel")
        } message: {
            Text("This finishes and saves your workout.")
        }
    }
}
