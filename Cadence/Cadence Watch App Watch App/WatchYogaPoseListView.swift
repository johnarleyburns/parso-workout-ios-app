import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Full list of the active routine's poses, opened by the Yoga controls page's
/// Poses button. Tapping a pose jumps to it. Rows are plain prepared values
/// and the view is `Equatable`, so the running routine clock never rebuilds the
/// list while it scrolls.
struct WatchYogaPoseListView: View, Equatable {
    let routineName: String
    let rows: [WatchYogaPoseListRow]
    let currentStepIndex: Int
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.currentStepIndex == rhs.currentStepIndex && lhs.routineName == rhs.routineName && lhs.rows == rhs.rows
    }

    var body: some View {
        ScrollView {
            // Fixed-height rows of plain text: nothing to measure or decode
            // while scrolling, and no List row effects.
            LazyVStack(spacing: 4) {
                Text(verbatim: routineName)
                    .watchTitle()
                    .foregroundStyle(WatchTone.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("watchYoga.poseList.routine")
                ForEach(rows) { row in
                    Button {
                        WatchHaptics.tap()
                        onSelect(row.index)
                    } label: {
                        rowLabel(row)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchYoga.poseList.\(row.index)")
                }
                Button("Done") {
                    WatchHaptics.tap()
                    dismiss()
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchYoga.poseList.done")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Poses", showsBack: false)
    }

    private func rowLabel(_ row: WatchYogaPoseListRow) -> some View {
        let isCurrent = row.index == currentStepIndex
        return HStack(spacing: 6) {
            Text(verbatim: row.number)
                .monospacedDigit()
                .foregroundStyle(isCurrent ? WatchTone.yoga : WatchTone.secondary)
            Text(verbatim: row.name)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            if isCurrent {
                Image(systemName: "checkmark")
                    .foregroundStyle(WatchTone.yoga)
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .background(isCurrent ? WatchTone.yogaDeep : WatchTone.surface,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
