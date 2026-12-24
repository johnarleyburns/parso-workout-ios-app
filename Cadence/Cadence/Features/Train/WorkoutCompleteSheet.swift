import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Full completion screen shown after the final planned set. Cool down runs the
/// optional cool-down and then finishes; Done ends and saves the workout; closing the sheet returns to the live workout so the
/// athlete can add an exercise or log more sets.
struct WorkoutCompleteSheet: View {
    let title: String
    let summary: String
    let onCoolDown: () -> Void
    let onDone: () -> Void
    let onDismiss: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.positiveText)
                    .accessibilityHidden(true)
                Text("Workout complete")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("workout.complete.title")
                Text(verbatim: title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .multilineTextAlignment(.center)
                Text(verbatim: summary)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                Button(action: onCoolDown) {
                    Label("Cool down, then finish", systemImage: "figure.cooldown")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("workout.complete.coolDown")
                Button(action: onDone) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(tint: CadenceTheme.strength))
                .accessibilityIdentifier("workout.complete.done")
                Button {
                    dismiss()
                    onDismiss()
                } label: {
                    Text("Keep going").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("workout.complete.dismiss")
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, 28)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") {
                        dismiss()
                        onDismiss()
                    }
                    .accessibilityIdentifier("workout.complete.close")
                }
            }
        }
        .presentationDetents([.fraction(0.7), .large])
        .accessibilityIdentifier("workout.complete.sheet")
    }
}
