import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct StrengthRemoveConfirmationSheet: View {
    let exerciseName: String
    let onRemove: () -> Void
    let onCancel: () -> Void

    var body: some View {
        StrengthSheetChrome(title: String(localized: "Remove \(exerciseName)?")) {
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Button(action: onRemove) {
                    Text("Remove")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CadenceTheme.primaryButtonHeight)
                        .background(CadenceTheme.destructive, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.remove.confirm")
                Button(action: onCancel) {
                    Text("Cancel")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CadenceTheme.primaryButtonHeight)
                        .background(CadenceTheme.elevated, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.remove.cancel")
            }
        }
        .accessibilityIdentifier("strength.remove.sheet")
    }
}

struct StrengthFinishSheet: View {
    let onCoolDown: () -> Void
    let onFinish: () -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        StrengthSheetChrome(title: String(localized: "Finish workout?")) {
            VStack(spacing: 12) {
                Button(action: onCoolDown) {
                    Label("Cool down, then finish", systemImage: "figure.cooldown")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("workout.endCoolDown")
                Button(action: onFinish) {
                    Text("Finish").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.destructive,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("workout.endConfirm")
                Button(role: .destructive, action: onDelete) {
                    Text("Delete workout")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.destructive)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CadenceTheme.hitTarget)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.finish.delete")
                Button(action: onCancel) {
                    Text("Keep going")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CadenceTheme.hitTarget)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("workout.endCancel")
            }
            .padding(.top, 8)
        }
        .accessibilityIdentifier("strength.finish.sheet")
    }
}
