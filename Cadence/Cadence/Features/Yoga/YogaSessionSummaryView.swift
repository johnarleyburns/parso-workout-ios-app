import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Yoga summary (SPEC §4.12 `YogaDone`): Flow complete, routine name, TIME and
/// POSES numbers, the preserved rows and the routine's poses. Shown when a flow
/// ends (with Done) and again from Done today (without it).
struct YogaSessionSummaryView: View {
    let display: RedesignYogaSummaryDisplay
    let date: Date
    let steps: [YogaRoutinePlan.Step]
    let onDone: (() -> Void)?

    @Environment(\.locale) private var locale

    init(plan: YogaRoutinePlan, practiceSeconds: Int, completedSteps: Int, date: Date = Date(),
         onDone: @escaping () -> Void) {
        display = RedesignYogaPresenter.summary(
            plan: plan, practiceSeconds: practiceSeconds, completedSteps: completedSteps)
        steps = plan.steps
        self.date = date
        self.onDone = onDone
    }

    init(session: MindfulnessSession, plan: YogaRoutinePlan?) {
        display = RedesignYogaPresenter.summary(session: session)
        steps = plan?.steps ?? []
        date = session.start
        onDone = nil
    }

    var body: some View {
        CadenceAdaptivePage { _ in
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
                        Text(verbatim: date.formatted(date: .abbreviated, time: .shortened))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textTertiary)
                            .accessibilityIdentifier("yoga.summary.date")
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
                    if !steps.isEmpty { posesSection }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onDone {
                CadenceBottomBar {
                    CadencePrimaryButton(title: "Done", tint: CadenceTheme.yoga) {
                        onDone()
                    }
                    .accessibilityIdentifier("yoga.summary.done")
                }
            }
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .accessibilityIdentifier("yoga.summary")
    }

    /// The routine's poses in order, like the exercise list of a strength summary.
    private var posesSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Poses")
            RedesignGroupedCard {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(verbatim: step.pose.text(for: locale.identifier).name)
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let side = RedesignYogaPresenter.sideLabel(step.side) {
                                Text(verbatim: side)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                        }
                        Spacer(minLength: 8)
                        Text("\(step.holdSeconds) sec")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityElement(children: .combine)
                    if index < steps.count - 1 {
                        Divider().overlay(CadenceTheme.separator)
                    }
                }
            }
        }
        .accessibilityIdentifier("yoga.summary.poseList")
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
