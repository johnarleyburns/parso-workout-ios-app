import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Detailed interval information reached from the info button in the interval
/// picker: the protocol's shape, its expanded phase outline, and the published
/// sources behind it.
struct IntervalInfoView: View {
    let option: IntervalProtocolOption

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(option.title)
                        .font(CadenceType.title)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(option.subtitle)
                        .font(CadenceType.title)
                        .foregroundStyle(.secondary)
                    Text(option.detail)
                        .font(CadenceType.body)
                    intervalOutline(option.plan)
                    if !option.citationIDs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("The science")
                                .font(CadenceType.bodySemibold)
                                .padding(.top, 8)
                            CoachSourcesLink(citationIds: option.citationIDs,
                                             identifier: "interval.science")
                        }
                    }
                    Spacer()
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("interval.info")
    }

    /// Shows the exact sequence the interval runner will execute, driven by the
    /// expanded plan so every work and recovery phase is visible.
    private func intervalOutline(_ plan: IntervalPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Outline").font(CadenceType.bodySemibold)
            Text("Every phase, in order")
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
            VStack(spacing: 0) {
                ForEach(plan.phases) { phase in
                    HStack(spacing: 10) {
                        Image(systemName: phaseSymbol(for: phase.kind))
                            .foregroundStyle(phaseTint(for: phase.kind))
                            .frame(minWidth: 22)
                            .accessibilityHidden(true)
                        Text(phase.label).font(CadenceType.body)
                        Spacer(minLength: 8)
                        Text(outlineDuration(phase.duration))
                            .font(CadenceType.bodySemibold.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("interval.info.outline.phase.\(phase.id)")
                    if phase.id != plan.phases.last?.id { Divider() }
                }
            }
            .padding(.horizontal, 12)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        }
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
        case .warmup: return .orange
        case .work: return .red
        case .rest: return .blue
        case .cooldown: return .green
        }
    }
}
