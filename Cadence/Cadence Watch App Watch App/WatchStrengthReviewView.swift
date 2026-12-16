import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// F1 — review before saving: time, sets, volume, PRs; Save is explicit, Keep going goes back.
struct WatchStrengthReviewView: View {
    let model: WatchStrengthFlowModel
    let onSave: () -> Void
    let onKeepGoing: () -> Void
    let onDiscard: () -> Void
    @State private var confirmDiscard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                    Text("Unsaved")
                }
                .font(WatchType.caption)
                .foregroundStyle(WatchTone.attention)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("watchStrength.review.unsaved")
                Label {
                    Text(model.session?.title ?? String(localized: "Workout"))
                } icon: {
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(WatchTone.attention)
                }
                .font(WatchType.bodySemibold)
                .fixedSize(horizontal: false, vertical: true)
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
                Button("Discard…") { confirmDiscard = true }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .accessibilityIdentifier("watchStrength.review.discard")
                Button("Keep going", action: onKeepGoing)
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .accessibilityIdentifier("watchStrength.keepGoing")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .alert("Discard this workout?", isPresented: $confirmDiscard) {
            Button("Discard", role: .destructive, action: onDiscard)
            Button("Keep", role: .cancel) {}
        } message: {
            Text("The sets logged on this watch are removed.")
        }
    }

    private var prCount: Int { model.personalRecordCount }
    private var prCountText: String { "\(prCount)" }

    private func stat(_ value: String, label: LocalizedStringKey, highlight: Bool = false) -> some View {
        VStack(spacing: 1) {
            Text(value).font(WatchType.title).monospacedDigit()
                .foregroundStyle(highlight ? WatchTone.gold : WatchTone.primary)
            Text(label).font(WatchType.caption).foregroundStyle(WatchTone.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 12).fill(highlight ? WatchTone.gold.opacity(0.15) : WatchTone.surface))
        .accessibilityElement(children: .combine)
    }
}
