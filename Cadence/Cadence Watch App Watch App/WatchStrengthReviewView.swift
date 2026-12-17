import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 041 — review before saving: time and sets, trained
/// muscles, then volume and explicit Save/Discard controls.
struct WatchStrengthReviewView: View {
    let model: WatchStrengthFlowModel
    let onSave: () -> Void
    let onKeepGoing: () -> Void
    let onDiscard: () -> Void
    @State private var confirmDiscard = false
    @State private var showingMuscles = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(model.durationText) · \(model.setCount) \(String(localized: "sets"))")
                    .watchBodyBold()
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityIdentifier("watchStrength.review.summary")
                Button {
                    WatchHaptics.tap()
                    showingMuscles = true
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 3) {
                            Text("Trained")
                            Image(systemName: "chevron.right")
                                .watchCaptionSemibold()
                        }
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.accent)
                        Text(muscleSummary)
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.primary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(WatchTone.accentSoft))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.review.muscles")

                Button("Save workout", action: onSave)
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watchStrength.save")

                HStack(spacing: 4) {
                    Image(systemName: "clock")
                    Text("Unsaved")
                }
                .watchCaption()
                .foregroundStyle(WatchTone.attention)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("watchStrength.review.unsaved")
                Label {
                    Text(model.session?.title ?? String(localized: "Workout"))
                } icon: {
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(WatchTone.attention)
                }
                .watchBodySemibold()
                .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    stat(model.durationText, label: "time")
                    stat("\(model.setCount)", label: "sets")
                    stat(model.weightValue(model.volume), label: "volume")
                    stat(prCountText, label: "PRs", highlight: prCount > 0)
                }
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
        .navigationTitle("Review")
        .sheet(isPresented: $showingMuscles) {
            NavigationStack { WatchWorkoutMusclesView(model: model) }
        }
        .alert("Discard this workout?", isPresented: $confirmDiscard) {
            Button("Discard", role: .destructive, action: onDiscard)
            Button("Keep", role: .cancel) {}
        } message: {
            Text("The sets logged on this watch are removed.")
        }
    }

    private var muscleSummary: String {
        let summary = WatchStrengthHomeView.muscleSummary(for: model)
        let supporting = WatchWorkoutMusclesView(model: model).supporting
        let primaryNames = WatchWorkoutMusclesView(model: model).primary.prefix(2).map(\.displayName)
        let supportingNames = supporting.prefix(2).map(\.displayName)
        let names = primaryNames + supportingNames
        return names.isEmpty ? summary : names.joined(separator: " · ")
    }

    private var prCount: Int { model.personalRecordCount }
    private var prCountText: String { "\(prCount)" }

    private func stat(_ value: String, label: LocalizedStringKey, highlight: Bool = false) -> some View {
        VStack(spacing: 1) {
            Text(value).watchTitle().monospacedDigit()
                .foregroundStyle(highlight ? WatchTone.gold : WatchTone.primary)
            Text(label).watchCaption().foregroundStyle(WatchTone.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 12).fill(highlight ? WatchTone.gold.opacity(0.15) : WatchTone.surface))
        .accessibilityElement(children: .combine)
    }
}
