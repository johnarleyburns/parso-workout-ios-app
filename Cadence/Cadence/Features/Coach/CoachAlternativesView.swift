import SwiftUI
import CadenceCore

struct CoachAlternativesView: View {
    let decision: CoachDecision
    var onSelect: (CoachSession) -> Void
    var onOpenCardioPicker: () -> Void = {}

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Text("Same prescription, different way.")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Coach needs \(prescriptionSummary) today. These options satisfy the target or come closest while respecting recovery.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)

                Button {
                    onOpenCardioPicker()
                } label: {
                    Label("Something else? Choose any cardio", systemImage: "square.grid.2x2")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("coach.alternatives.fullPicker")
                .listRowBackground(Color.clear)
            }

            Section {
                ForEach(alternativesList) { session in
                    alternativeCard(session)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("After selection")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text("Coach records a preference for this choice when the prescription is \(prescriptionSummary) work. Next time, it can become Coach's Pick if it's eligible.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cadenceCard(inset: 12)
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Alternatives")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("coach.alternatives")
    }

    private var prescriptionSummary: String {
        switch decision.primary.kind {
        case .moderateAerobic: return "moderate aerobic"
        case .easyAerobic: return "easy aerobic"
        case .vo2Intervals: return "vigorous aerobic"
        case .strength: return "strength"
        case .recovery: return "recovery"
        case .rest: return "rest"
        case .assessment: return "assessment"
        }
    }

    private var alternativesList: [CoachSession] {
        [decision.primary] + decision.alternatives
    }

    private func alternativeCard(_ session: CoachSession) -> some View {
        let isPrimary = session.id == decision.primary.id
        return VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                altIcon(for: session)
                    .frame(width: CadenceTheme.rowIconColumn)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(session.title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(altSubtitle(for: session))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                let isPrimary = session.id == decision.primary.id
                matchPill(isPrimary ? String(localized: "coach's pick") : matchLabel(for: session), isFull: isPrimary)
                if let mod = session.modality {
                    impactPill(for: mod)
                }
                if let dur = session.durationMinutes {
                    modEqPill(for: session, duration: dur)
                }
            }
            CoachSourcesLink(citationIds: session.citationIds,
                             identifier: "coach.alternatives.\(session.id).science")
            Button {
                onSelect(session)
            } label: {
                Text("Choose \(session.title.lowercased())")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("coach.alternatives.choose.\(session.id)")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .overlay {
            if isPrimary {
                RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                    .strokeBorder(CadenceTheme.accent.opacity(0.45), lineWidth: 1)
            }
        }
        .accessibilityIdentifier("coach.alternatives.row.\(session.id)")
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
    }

    private func altIcon(for session: CoachSession) -> some View {
        let icon: String = switch session.modality {
        case .walk: "figure.walk"
        case .run: "figure.run"
        case .cycle: "figure.outdoor.cycle"
        case .swim: "figure.pool.swim"
        case .row: "figure.rower"
        case .boxing: "figure.boxing"
        case .other, nil:
            switch session.kind {
            case .strength: "dumbbell.fill"
            case .vo2Intervals: "figure.highintensity.intervaltraining"
            case .recovery: "figure.mind.and.body"
            case .rest: "moon.zzz.fill"
            default: "figure.run"
            }
        }
        return Image(systemName: icon)
            .foregroundStyle(CadenceTheme.accentText)
            .accessibilityHidden(true)
    }

    private func altSubtitle(for session: CoachSession) -> String {
        if !session.subtitle.isEmpty { return session.subtitle }
        var parts: [String] = []
        if let dur = session.durationMinutes { parts.append(String(localized: "\(dur) min")) }
        if let intensity = session.intensity { parts.append(intensity.rawValue) }
        return parts.joined(separator: " · ")
    }

    private func matchPill(_ text: String, isFull: Bool) -> some View {
        Text(text)
            .cadenceFont(.captionSemibold)
            .padding(.horizontal, 12)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(
                (isFull ? CadenceTheme.accent.opacity(0.16) : CadenceTheme.warning.opacity(0.16)),
                in: Capsule())
            .foregroundStyle(isFull ? CadenceTheme.accentText : CadenceTheme.warning)
    }

    private func matchLabel(for session: CoachSession) -> String {
        if session.kind == decision.primary.kind { return "full match" }
        return "close match"
    }

    private func impactPill(for modality: CoachSession.AerobicModality) -> some View {
        let label: String = switch modality {
        case .walk, .swim: "low impact"
        case .cycle, .row: "low impact"
        case .run: "moderate impact"
        case .boxing: "high impact"
        case .other: "varied"
        }
        let color: Color = switch modality {
        case .walk, .swim, .cycle, .row: CadenceTheme.accentText
        case .run, .boxing: CadenceTheme.warning
        case .other: CadenceTheme.textSecondary
        }
        return Text(label)
            .cadenceFont(.captionSemibold)
            .padding(.horizontal, 12)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(CadenceTheme.raisedSurface, in: Capsule())
            .foregroundStyle(color)
    }

    private func modEqPill(for session: CoachSession, duration: Int) -> some View {
        let modEq: Double = switch session.intensity {
        case .easy: Double(duration) * 0.5
        case .moderate: Double(duration)
        case .vigorous: Double(duration) * 2
        case nil: Double(duration)
        }
        return Text("+\(Int(modEq)) mod-eq min")
            .cadenceFont(.captionSemibold)
            .padding(.horizontal, 12)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(CadenceTheme.raisedSurface, in: Capsule())
            .foregroundStyle(CadenceTheme.textSecondary)
    }
}
