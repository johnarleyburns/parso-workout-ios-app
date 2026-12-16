import SwiftUI
import CadenceCore

/// One row of the Your Plan week list: the weekday tag plus one chip per session
/// (coach-user-control Phase 4 — a strength AM + boxing PM day shows both).
struct CoachPlanDayRow: View {
    let day: WeeklyPlan.DayOutline

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                Text(weekdayLabel(for: day.date))
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .lineLimit(1)
                    .frame(minWidth: 44, alignment: .leading)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background {
                        if day.isToday {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(CadenceTheme.accent, lineWidth: 2)
                        }
                    }
                CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                    if day.isPast {
                        if day.isCompleted {
                            if day.sessions.isEmpty {
                                completedChip(label: day.label)
                            } else {
                                ForEach(day.sessions) { session in
                                    completedChip(label: session.label)
                                }
                            }
                        } else {
                            Text(day.label)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: CadenceTheme.chipVisualHeight)
                                .background(CadenceTheme.raisedSurface, in: Capsule())
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        if day.sessions.isEmpty {
                            Text(day.label)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: CadenceTheme.chipVisualHeight)
                                .background(CadenceTheme.raisedSurface, in: Capsule())
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            ForEach(day.sessions) { session in
                                plannedChip(session)
                            }
                        }
                    }
                }
                .cadenceFont(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)
            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .top)
        }
    }

    private func completedChip(label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark.circle.fill")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.success)
                .accessibilityHidden(true)
            Text(label)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: CadenceTheme.chipVisualHeight)
        .background(CadenceTheme.raisedSurface, in: Capsule())
    }

    private func plannedChip(_ session: PlannedSession) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(session.isHard ? CadenceTheme.accent
                      : session.kind == .recovery || session.kind == .rest
                        ? CadenceTheme.warning : Color.teal)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(session.label)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: CadenceTheme.chipVisualHeight)
        .background(CadenceTheme.raisedSurface, in: Capsule())
    }

    private func weekdayLabel(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f.string(from: date)
    }
}
