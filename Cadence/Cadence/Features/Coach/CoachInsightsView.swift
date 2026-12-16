import SwiftUI
import CadenceCore

/// The full ranked list of the Coach's read-only insights (strength-pivot P3),
/// reached from "See all insights" on the Coach card. Each row carries its own
/// why + citation expander (D3).
struct CoachInsightsView: View {
    let insights: [Insight]
    var onFixCustomExercises: (() -> Void)? = nil
    var onInsightAction: ((Insight.Action) -> Void)? = nil

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                    ForEach(insights) { insight in
                        InsightContentView(insight: insight,
                                           onFixCustomExercises: onFixCustomExercises,
                                           onInsightAction: onInsightAction)
                    }
                    Text("Insights are computed on-device from your logged workouts and grounded in published training science. Coaching only — not medical advice.")
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CadenceTheme.cardSpacing)
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .navigationTitle("Coach insights")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("coach.insights.list")
    }
}
