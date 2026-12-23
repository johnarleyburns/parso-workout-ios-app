import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Exercise detail sheet opened from the set-entry options. Kept separate from
/// the non-scrolling set card source so only this detail sheet scrolls.
extension WatchSetKeypadView {
    @ViewBuilder
    func exerciseInfoSheet(_ card: WatchSetCardState) -> some View {
        NavigationStack {
            WatchSetInfoSheet(card: card, exercise: currentExercise)
        }
    }
}

private struct WatchSetInfoSheet: View {
    let card: WatchSetCardState
    let exercise: Exercise?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let last = card.lastTimeText {
                    Text(last)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchSet.info.lastTime")
                }
                if let exercise {
                    WatchExerciseDetailContent(exercise: exercise)
                } else {
                    Text("No exercise details available")
                        .foregroundStyle(.secondary)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSet.info.dismiss")
            }
            .watchCaption()
            .padding(.horizontal, 8)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: card.exerciseName.localizedExerciseName, showsBack: false)
        .navigationBarTitleDisplayMode(.inline)
    }
}
