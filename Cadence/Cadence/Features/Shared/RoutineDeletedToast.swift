import SwiftUI
import CadenceFeatures

/// A soft-delete undo affordance. The row stays in the store; Undo restores it
/// so a swipe is never an unrecoverable loss.
struct RoutineDeletedToast: View {
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("Routine deleted")
                .font(CadenceType.bodySemibold)
            Spacer(minLength: 0)
            Button("Undo", action: onUndo)
                .font(CadenceType.bodySemibold)
                .frame(minHeight: 44)
                .accessibilityIdentifier("routine.undoDelete")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routine.deletedToast")
        .onTapGesture(perform: onDismiss)
    }
}
