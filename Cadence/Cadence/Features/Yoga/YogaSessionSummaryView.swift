import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Post-routine receipt. Save happens in the player before this screen appears.
struct YogaSessionSummaryView: View {
    let plan: YogaRoutinePlan
    let practiceSeconds: Int
    let completedSteps: Int
    let onDone: () -> Void

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Image(systemName: "checkmark.circle.fill")
                            .cadenceFont(.display)
                            .foregroundStyle(CadenceTheme.success)
                            .accessibilityHidden(true)
                        Text("Session complete")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text(plan.title)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)],
                              alignment: .leading, spacing: 12) {
                        summaryMetric("Practice", value: timeText(practiceSeconds))
                        summaryMetric("Poses", value: "\(completedSteps)/\(plan.steps.count)")
                        summaryMetric("Planned", value: "\(plan.plannedDurationSeconds / 60) min")
                    }
                    .cadenceFont(.bodySemibold)
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                Button {
                    onDone()
                } label: {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("yoga.summary.done")
            }
        }
        .navigationTitle("Practice")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func summaryMetric(_ label: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(value)
                .foregroundStyle(CadenceTheme.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
