import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Protocol reference sheet presented from `IntervalSetupView` before a custom
/// or preset session starts. Shows the timing outline and cited sources without
/// duplicating any setup controls.
struct IntervalPresetInfoView: View {
    let title: String
    let subtitle: String
    let description: String
    let citationIds: [String]
    let plan: IntervalPlan
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    Text(subtitle)
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(description)
                        .font(CadenceType.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    intervalOutline(plan)
                    if !citationIds.isEmpty {
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            CadenceSectionHeader("The science")
                            CoachSourcesLink(citationIds: citationIds,
                                             identifier: "interval.science")
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { onClose() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// Shows the exact sequence the interval runner will execute. This is
    /// intentionally driven by the expanded `IntervalPlan`, rather than a
    /// compact rounds/work/rest summary, so every work and recovery phase is
    /// visible before the user starts.
    private func intervalOutline(_ plan: IntervalPlan) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Outline")
            Text("Every phase, in order")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            VStack(spacing: 0) {
                ForEach(plan.phases) { phase in
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: phaseSymbol(for: phase.kind))
                            .foregroundStyle(phaseTint(for: phase.kind))
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        Text(phase.label)
                            .font(CadenceType.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        Text(outlineDuration(phase.duration))
                            .font(CadenceType.bodySemibold.monospacedDigit())
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("interval.info.outline.phase.\(phase.id)")
                    if phase.id != plan.phases.last?.id {
                        Divider().padding(.leading, CadenceTheme.rowIconColumn + CadenceTheme.rowGap)
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
        .cadenceCard()
        .accessibilityIdentifier("interval.info.outline")
    }

    private func outlineDuration(_ seconds: TimeInterval) -> String {
        let rounded = Int(seconds.rounded())
        return rounded < 60 ? String(localized: "\(rounded) sec") : Format.duration(seconds)
    }

    private func phaseSymbol(for kind: IntervalPhaseKind) -> String {
        switch kind {
        case .warmup: return "figure.walk"
        case .work: return "bolt.fill"
        case .rest: return "pause.fill"
        case .cooldown: return "figure.cooldown"
        }
    }

    private func phaseTint(for kind: IntervalPhaseKind) -> Color {
        switch kind {
        case .warmup: return CadenceTheme.warning
        case .work: return CadenceTheme.destructive
        case .rest: return CadenceTheme.accentText
        case .cooldown: return CadenceTheme.success
        }
    }
}
