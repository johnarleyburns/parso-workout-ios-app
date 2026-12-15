import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// F1 — review before saving: time, sets, volume, PRs; Save is explicit, Keep going goes back.
struct WatchStrengthReviewView: View {
    let model: WatchStrengthFlowModel
    let onSave: () -> Void
    let onKeepGoing: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(model.session?.title ?? String(localized: "Workout")).font(WatchType.bodyBold)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    stat(model.durationText, label: "time")
                    stat("\(model.setCount)", label: "sets")
                    stat(model.weightValue(model.volume), label: "volume")
                    stat(prCountText, label: "PRs", highlight: prCount > 0)
                }
                Button("Save workout", action: onSave)
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watchStrength.save")
                Button("Keep going", action: onKeepGoing)
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .accessibilityIdentifier("watchStrength.keepGoing")
            }
            .padding(.horizontal, 2)
        }
    }

    private var prCount: Int { model.personalRecordCount }
    private var prCountText: String { "\(prCount)" }

    private func stat(_ value: String, label: LocalizedStringKey, highlight: Bool = false) -> some View {
        VStack(spacing: 1) {
            Text(value).font(WatchType.title).monospacedDigit()
                .foregroundStyle(highlight ? WatchTone.gold : .primary)
            Text(label).font(WatchType.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 12).fill(highlight ? WatchTone.gold.opacity(0.15) : WatchTone.surface))
        .accessibilityElement(children: .combine)
    }
}
