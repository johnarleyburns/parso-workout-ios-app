import SwiftUI
import CadenceCore

/// The two-a-day plan stack (coach-user-control Phase 5): each planned component
/// renders as an independent row with its own Start button AND its own swap
/// affordance — the user can redirect either component without abandoning the
/// other. Extracted from `CoachDecisionCardView` (LOC ratchet).
struct CoachTwoADayStack: View {
    let sessions: [CoachSession]
    var onStart: (CoachSession) -> Void
    var onSwap: (CoachSession) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(spacing: CadenceTheme.rowTextGap) {
                Image(systemName: "list.bullet.rectangle")
                    .cadenceFont(.caption)
                Text("Today's plan")
                    .cadenceFont(.captionSemibold)
                Spacer()
            }
            .foregroundStyle(CadenceTheme.textSecondary)

            ForEach(sessions) { session in
                row(session)
            }
        }
    }

    private func row(_ session: CoachSession) -> some View {
        HStack(spacing: CadenceTheme.bottomBarGap) {
            Button { onStart(session) } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: CoachSessionStyle.icon(session))
                        .cadenceFont(.title)
                        .foregroundStyle(CoachSessionStyle.color(session))
                        .frame(width: CadenceTheme.rowIconColumn)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(session.title)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !session.subtitle.isEmpty {
                            Text(session.subtitle)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: CadenceTheme.rowGap)
                    Label("Start", systemImage: "play.fill")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.onAccent)
                        .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
                        .frame(minHeight: CadenceTheme.hitTarget)
                        .background(CoachSessionStyle.color(session), in: Capsule())
                }
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                .contentShape(Rectangle())
                .cadenceCard(inset: 12)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.card.twoADay.\(session.id)")

            Button { onSwap(session) } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                    .background(CadenceTheme.raisedSurface, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.card.twoADay.swap.\(session.id)")
            .accessibilityLabel("Swap \(session.title) for something else")
        }
    }
}

/// Shared icon/color mapping for a coach session by kind.
enum CoachSessionStyle {
    static func icon(_ session: CoachSession) -> String {
        switch session.kind {
        case .strength: return "dumbbell.fill"
        case .easyAerobic, .moderateAerobic, .vo2Intervals: return "heart.fill"
        case .recovery: return "moon.zzz.fill"
        case .rest: return "bed.double.fill"
        case .assessment: return "checklist"
        }
    }

    static func color(_ session: CoachSession) -> Color {
        switch session.kind {
        case .strength: return CadenceTheme.accent
        case .easyAerobic, .moderateAerobic, .vo2Intervals: return .teal
        case .recovery: return CadenceTheme.warning
        case .rest: return CadenceTheme.warning
        case .assessment: return .blue
        }
    }
}

/// One add-on option row (post-completion extras). Extracted from
/// `CoachDecisionCardView` (LOC ratchet).
struct CoachAddOnButton: View {
    let option: CoachAddOnOption
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: icon(option.status))
                    .cadenceFont(.caption)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(option.session.title)
                        .cadenceFont(.bodyMedium)
                    Text(option.message)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .foregroundStyle(statusColor(option.status))
        .background(CadenceTheme.raisedSurface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.addon.\(option.session.id)")
    }

    private func icon(_ status: CoachAddOnStatus) -> String {
        switch status {
        case .encouraged: return "hand.thumbsup.fill"
        case .neutral: return "circle"
        case .warn: return "exclamationmark.triangle.fill"
        }
    }

    private func statusColor(_ status: CoachAddOnStatus) -> Color {
        switch status {
        case .encouraged: return CadenceTheme.accentText
        case .neutral: return CadenceTheme.textSecondary
        case .warn: return CadenceTheme.warning
        }
    }
}
