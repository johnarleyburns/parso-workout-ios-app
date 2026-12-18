import SwiftUI
import CadenceCore

/// The coach's "run this fitness test" suggestion (issue 11) — a distinct,
/// lower-priority card surfaced at most once a week. Shows the test name, why
/// now, tappable citations, and three actions: Start test, Pick a different test
/// (cycles to the next-priority kind), and Not right now (snoozes ~1 week).
struct CoachTestRecommendationCard: View {
    let recommendation: TestRecommendation
    let onStart: (AssessmentKind) -> Void
    let onPickDifferent: () -> Void
    let onSnooze: (AssessmentKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowTextGap) {
                Image(systemName: recommendation.kind.symbol)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("Coach suggestion")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Text(recommendation.kind.displayName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("coach.test.title")
                }
            }

            Text(recommendation.whyNow)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            CoachSourcesLink(citationIds: recommendation.citationIds,
                             identifier: "coach.test.science")

            Button {
                onStart(recommendation.kind)
            } label: {
                Label("Start test", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .accessibilityIdentifier("coach.test.start")

            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                Button("Pick a different test", action: onPickDifferent)
                    .cadenceFont(.captionMedium)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("coach.test.pickDifferent")
                Button("Not right now") { onSnooze(recommendation.kind) }
                    .cadenceFont(.captionMedium)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("coach.test.snooze")
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach.test.card")
    }
}
