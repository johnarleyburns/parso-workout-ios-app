import SwiftUI
import CadenceCore

/// Draft preserved when a set write fails; Retry repeats the same operation
/// and Back to draft keeps the values untouched.
struct WatchSetNotSavedDraft: Equatable {
    let exerciseName: String
    let loadText: String
    let reps: Int
}

/// Cladiron Watch v4 screen 095 — write failed while logging a set.
struct WatchSetNotSavedView: View {
    let draft: WatchSetNotSavedDraft
    let isRetrying: Bool
    let onRetry: () -> Void
    let onBack: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                WatchTitleSubtitleCard(
                    title: draft.exerciseName.localizedExerciseName,
                    subtitle: "\(draft.loadText) × \(draft.reps)")
                    .accessibilityIdentifier("watchSet.writeFailed.summary")
                Button {
                    WatchHaptics.tap()
                    onRetry()
                } label: {
                    Group {
                        if isRetrying {
                            ProgressView()
                        } else {
                            Text("Retry")
                        }
                    }
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .disabled(isRetrying)
                .accessibilityIdentifier("watchSet.writeFailed.retry")
                Button {
                    WatchHaptics.tap()
                    onBack()
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Back to draft"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchSet.writeFailed.back")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Not saved", showsBack: false)
        .accessibilityIdentifier("watchSet.writeFailed")
    }
}
