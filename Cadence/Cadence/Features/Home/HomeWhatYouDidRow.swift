import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The shared "one workout, one line" row. This Week renders its completed
/// entries with it, and Workouts Today renders its completed rows with it too
/// (field test 2026-08-18 #6 asked for "just like on This Week"), so there is
/// exactly one implementation of that line. History uses the dot-led variant.
struct HomeWeekWorkoutRow: View {
    enum RowStyle: Equatable {
        case standard
        case history
    }

    struct Content {
        let isStrength: Bool
        let title: String
        let detail: String?
        let value: String
        let badge: String?
        let timestamp: String?
        let historyDate: String?
        let isDeleted: Bool
        let identifier: String
    }

    let content: Content
    let style: RowStyle
    let onOpen: () -> Void

    init(entry: TodayActivityPresenter.Entry, showsTimestamp: Bool = false,
         style: RowStyle = .standard, onOpen: @escaping () -> Void) {
        self.style = style
        self.content = Content(isStrength: entry.kind == .strength,
                               title: entry.title,
                               detail: entry.detail,
                               value: entry.value,
                               badge: nil,
                               timestamp: showsTimestamp ? HistoryEntryTimestamp.format(entry.occurredAt) : nil,
                               historyDate: style == .history
                                   ? RedesignHistoryPresenter.dateLabel(for: entry.occurredAt)
                                   : nil,
                               isDeleted: entry.isDeleted,
                               identifier: "home.week.workout.\(entry.id)")
        self.onOpen = onOpen
    }

    init(row: WorkoutsTodayPresenter.Row, onOpen: @escaping () -> Void) {
        self.style = .standard
        self.content = Content(isStrength: row.modality == .strength,
                               title: row.title,
                               detail: row.subtitle,
                               value: row.value,
                               badge: row.status.badgeText,
                               timestamp: nil,
                               historyDate: nil,
                               isDeleted: false,
                               identifier: "home.today.row.\(row.sourceKey)")
        self.onOpen = onOpen
    }

    var body: some View {
        Group {
            if style == .history {
                historyRowContent
            } else {
                standardRowContent
            }
        }
        .contentShape(Rectangle())
    }

    private var standardRowContent: some View {
        Button { Haptics.selection(); onOpen() } label: {
            HStack(spacing: 8) {
                Image(systemName: content.isStrength ? "dumbbell.fill" : "heart.fill")
                    .cadenceFont(.caption)
                    .foregroundStyle(content.isStrength ? CadenceTheme.strength : CadenceTheme.cardio)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(content.title)
                        .cadenceFont(.bodyMedium)
                    if let detail = content.detail {
                        Text(detail)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    if let timestamp = content.timestamp {
                        Text(timestamp)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    if let badge = content.badge {
                        Text(badge)
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.success)
                    }
                    Text(content.value)
                        .cadenceFont(.captionMedium)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    deletedLabel
                }
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(content.identifier)
    }

    /// History's redesigned row: activity colour dot, workout name, date and
    /// chevron. Swipe/context actions stay on the enclosing History list row.
    private var historyRowContent: some View {
        Button { Haptics.selection(); onOpen() } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: "circle.fill")
                    .cadenceFont(.caption)
                    .foregroundStyle(content.isStrength ? CadenceTheme.strength : CadenceTheme.cardio)
                    .accessibilityHidden(true)
                Text(content.title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if content.isDeleted {
                    deletedLabel
                }
                if let historyDate = content.historyDate {
                    Text(historyDate)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .monospacedDigit()
                }
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(content.identifier)
    }

    @ViewBuilder
    private var deletedLabel: some View {
        if content.isDeleted {
            Text("Deleted")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.destructive)
                .accessibilityIdentifier("history.deletedSubtitle")
        }
    }
}
