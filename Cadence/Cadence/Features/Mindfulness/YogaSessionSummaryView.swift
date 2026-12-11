import SwiftUI
import CadenceCore

/// Post-routine receipt. Save happens in the player before this screen appears.
struct YogaSessionSummaryView: View {
    let plan: YogaRoutinePlan
    let practiceSeconds: Int
    let completedSteps: Int
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.green)
                Text("Session complete")
                    .font(.title2.bold())
                Text(plan.title)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
                    LabeledContent("Practice", value: timeText(practiceSeconds))
                    LabeledContent("Poses", value: "\(completedSteps)/\(plan.steps.count)")
                    LabeledContent("Planned", value: "\(plan.plannedDurationSeconds / 60) min")
                }
                .padding()
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Button {
                    onDone()
                } label: {
                    Text("Done")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("mindfulness.summary.done")
            }
            .padding()
        }
        .navigationTitle("Practice")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
