import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 018 / 028 / 036 — saved confirmation shown
/// briefly before the rest view appears.
struct WatchStrengthSavedMomentView: View {
    let isPR: Bool
    let exerciseName: String
    let resultText: String
    let footer: String
    let footerColor: Color
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(WatchTone.accent)
            Text(exerciseName)
                .watchTitle()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(resultText)
                .watchTitle()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(footer)
                .watchBodyBold()
                .foregroundStyle(footerColor)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(isPR ? "watchStrength.prMoment" : "watchStrength.savedFeedback")
    }
}
