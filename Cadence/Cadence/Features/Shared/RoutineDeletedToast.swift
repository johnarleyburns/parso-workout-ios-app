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
                .cadenceFont(.bodySemibold)
            Spacer(minLength: 0)
            Button("Undo", action: onUndo)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .accessibilityIdentifier("routine.undoDelete")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(CadenceTheme.surface, in: Capsule())
        .overlay { Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1) }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routine.deletedToast")
        .onTapGesture(perform: onDismiss)
    }
}
