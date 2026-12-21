import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Yoga summary (SPEC §4.12 `YogaDone`): Flow complete, routine name, TIME and
/// POSES numbers, and the preserved rows. Save happens in the player before
/// this screen appears.
struct YogaSessionSummaryView: View {
    let plan: YogaRoutinePlan
    let practiceSeconds: Int
    let completedSteps: Int
    let onDone: () -> Void

    var body: some View {
        let display = RedesignYogaPresenter.summary(
            plan: plan, practiceSeconds: practiceSeconds, completedSteps: completedSteps)
        return CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: display.title)
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("yoga.summary.title")
                        Text(verbatim: display.routineTitle)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                        GridItem(.flexible(), spacing: 12)],
                              alignment: .leading, spacing: 16) {
                        metricCell(display.metrics[0], tint: CadenceTheme.time,
                                   id: "yoga.summary.time")
                        metricCell(display.metrics[1], tint: CadenceTheme.yoga,
                                   id: "yoga.summary.poses")
                    }
                    RedesignGroupedCard {
                        ForEach(Array(display.rows.enumerated()), id: \.element.id) { index, row in
                            HStack(spacing: 8) {
                                Text(verbatim: row.title)
                                    .cadenceFont(.bodyMedium)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Spacer(minLength: 8)
                                Text(verbatim: row.value)
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            .padding(.horizontal, CadenceTheme.cardInset)
                            .frame(minHeight: CadenceTheme.rowMinHeight)
                            .accessibilityElement(children: .combine)
                            if index < display.rows.count - 1 {
                                Divider().overlay(CadenceTheme.separator)
                            }
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                CadencePrimaryButton(title: "Done", tint: CadenceTheme.yoga) {
                    onDone()
                }
                .accessibilityIdentifier("yoga.summary.done")
            }
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .accessibilityIdentifier("yoga.summary")
    }

    private func metricCell(_ metric: RedesignYogaSummaryMetric, tint: Color,
                            id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: metric.title)
                .textCase(.uppercase)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(verbatim: metric.value)
                .cadenceFont(.summaryMetric)
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
