import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Full list of the active routine's poses, opened by the Yoga summary face's
/// List poses button. Tapping a pose jumps to it. Rows are plain prepared values
/// and the view is `Equatable`, so the running routine clock never rebuilds the
/// list while it scrolls.
struct WatchYogaPoseListView: View, Equatable {
    let rows: [WatchYogaPoseListRow]
    let currentStepIndex: Int
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.currentStepIndex == rhs.currentStepIndex && lhs.rows == rhs.rows
    }

    var body: some View {
        List {
            ForEach(rows) { row in
                Button {
                    WatchHaptics.tap()
                    onSelect(row.index)
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: row.number)
                            .monospacedDigit()
                            .foregroundStyle(row.index == currentStepIndex ? WatchTone.yoga : WatchTone.secondary)
                        Text(verbatim: row.name)
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.primary)
                        Spacer(minLength: 4)
                        if row.index == currentStepIndex {
                            Image(systemName: "checkmark")
                                .foregroundStyle(WatchTone.yoga)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.poseList.\(row.index)")
            }
            Button {
                WatchHaptics.tap()
                dismiss()
            } label: {
                Text("Done")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("watchYoga.poseList.done")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("List poses", showsBack: false)
    }
}
