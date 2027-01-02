import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Test-results card of `ProgressAnalyticsView`.
extension ProgressAnalyticsView {

    @ViewBuilder var testResultsCard: some View {
        card(title: String(localized: "Test results"), citation: nil, tint: .blue) {
            if let facts {
                if facts.assessments.isEmpty {
                    emptyNote(String(localized: "Run a test from the Tests tab \u{2014} strength, push-ups, plank, or a VO\u{2082}max field test \u{2014} and your results trend here, noise-guarded."))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(facts.assessments.enumerated()), id: \.element.id) { idx, s in
                            if idx > 0 { Divider() }
                            Button { Haptics.selection(); path.append(s.kind) } label: { testRow(s) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("progress.trend.\(s.id)")
                        }
                    }
                    ForEach(facts.assessmentsDueForRetest) { s in
                        HStack(spacing: 7) {
                            Image(systemName: "calendar.badge.clock").foregroundStyle(.orange)
                            Text("\(AssessmentDisplay.seriesTitle(s)) is due to re-test (\(s.daysSinceLatest() / 7) weeks).")
                                .font(CadenceType.caption).foregroundStyle(CadenceTheme.attentionText)
                        }
                        .padding(9).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                        .padding(.top, 8)
                    }
                    Divider().padding(.top, 12).padding(.bottom, 8)
                    CitationLink(citation: CitationRegistry.oneRMEstimation, context: String(localized: "Test methods & validity"), compact: true)
                }
            } else {
                ProgressView("Preparing test results")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    func testRow(_ s: AssessmentSummary) -> some View {
        HStack(spacing: 10) {
            Image(systemName: s.kind.symbol).foregroundStyle(.tint).frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(AssessmentDisplay.seriesTitle(s)).font(CadenceType.body)
                Text(AssessmentDisplay.value(s.latest, kind: s.kind, unit: settings.unit))
                    .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary).monospacedDigit()
            }
            Spacer()
            testTrendPill(s.trend)
            Image(systemName: "chevron.right").font(CadenceType.caption).foregroundStyle(CadenceTheme.textTertiary)
        }
        .padding(.vertical, 6).contentShape(Rectangle())
    }

    @ViewBuilder func testTrendPill(_ t: AssessmentTrend) -> some View {
        switch t {
        case .improved:
            pill(String(localized: "improved"), CadenceTheme.positiveText, bg: .green.opacity(0.15))
        case .declined:
            pill(String(localized: "declined"), CadenceTheme.destructive, bg: .red.opacity(0.15))
        case .unchanged:
            pill(String(localized: "no change \u{00b7} within noise"), CadenceTheme.textSecondary, bg: .gray.opacity(0.15))
        case .single:
            Text("baseline").font(CadenceType.caption).foregroundStyle(CadenceTheme.textTertiary)
        }
    }
    func pill(_ t: String, _ fg: Color, bg: Color) -> some View {
        Text(t).font(CadenceType.caption).foregroundStyle(fg)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(bg, in: Capsule())
    }
}
