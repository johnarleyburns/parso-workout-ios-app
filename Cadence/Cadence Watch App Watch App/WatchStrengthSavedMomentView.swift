import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 018 / 028 / 036 — saved confirmation shown
/// briefly before the rest view appears.
struct WatchStrengthSavedMomentView: View {
    var header: String = "Saved"
    let isPR: Bool
    let exerciseName: String
    let resultText: String
    let footer: String
    let footerColor: Color
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(header)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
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
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(isPR ? "watchStrength.prMoment" : "watchStrength.savedFeedback")
    }
}

/// Transient saved/PR overlay shown over the Set Entry page after logging a set.
struct WatchStrengthMomentOverlay: View {
    let model: WatchStrengthFlowModel?
    let isPersonalRecord: Bool
    let onTap: () -> Void

    var body: some View {
        let context = model?.lastLoggedSetContext
        let exerciseName = context?.exerciseName.localizedExerciseName
            ?? model?.currentExerciseName?.localizedExerciseName ?? ""
        let resultText: String = {
            guard let context, let model else { return "" }
            return "\(Format.weight(context.weightKg, unit: model.unit)) × \(context.reps)"
        }()
        let footer: (String, Color) = {
            if isPersonalRecord { return ("New record", WatchTone.accent) }
            guard let flow = model, flow.performerOptions.count > 1 else {
                let seconds = max(60, model?.restTimer.remaining ?? 60)
                return (String(localized: "Rest · \(WatchStrengthPreviewDefaults.restText(seconds))"), WatchTone.accent)
            }
            return (String(localized: "\(flow.currentPerformerName) is next"), WatchTone.cardio)
        }()
        WatchStrengthSavedMomentView(
            isPR: isPersonalRecord,
            exerciseName: exerciseName,
            resultText: resultText,
            footer: footer.0,
            footerColor: footer.1,
            onTap: onTap)
    }
}
