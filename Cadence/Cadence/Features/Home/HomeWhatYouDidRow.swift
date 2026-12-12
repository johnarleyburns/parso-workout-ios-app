import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The shared "one workout, one line" row. This Week renders its completed
/// entries with it, and Workouts Today renders its completed rows with it too
/// (field test 2026-08-18 #6 asked for "just like on This Week"), so there is
/// exactly one implementation of that line.
struct HomeWeekWorkoutRow: View {
    struct Content {
        let isStrength: Bool
        let title: String
        let detail: String?
        let value: String
        /// Trailing status badge — `COMPLETED`. Nil in This Week, which needs no
        /// badge because everything in it is completed by construction.
        let badge: String?
        /// "Mon · 6:14 PM" / "Nov 3 · 6:14 PM" -- Workouts History only, where
        /// rows aren't already grouped by day the way This Week/Today are.
        let timestamp: String?
        /// History's deleted archive keeps the normal timeline row and adds a
        /// right-justified red subtitle instead of changing the whole layout.
        let isDeleted: Bool
        let identifier: String
    }

    let content: Content
    let onOpen: () -> Void

    init(entry: TodayActivityPresenter.Entry, showsTimestamp: Bool = false, onOpen: @escaping () -> Void) {
        self.content = Content(isStrength: entry.kind == .strength,
                               title: entry.title,
                               detail: entry.detail,
                               value: entry.value,
                               badge: nil,
                               timestamp: showsTimestamp ? HistoryEntryTimestamp.format(entry.occurredAt) : nil,
                               isDeleted: entry.isDeleted,
                               identifier: "home.week.workout.\(entry.id)")
        self.onOpen = onOpen
    }

    init(row: WorkoutsTodayPresenter.Row, onOpen: @escaping () -> Void) {
        self.content = Content(isStrength: row.modality == .strength,
                               title: row.title,
                               detail: row.subtitle,
                               value: row.value,
                               badge: row.status.badgeText,
                               timestamp: nil,
                               isDeleted: false,
                               identifier: "home.today.row.\(row.sourceKey)")
        self.onOpen = onOpen
    }

    var body: some View {
        let rowContent = HStack(spacing: 8) {
            Image(systemName: content.isStrength ? "dumbbell.fill" : "heart.fill")
                .font(CadenceType.caption)
                .foregroundStyle(content.isStrength ? .green : .teal)
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(content.title)
                    .font(CadenceType.bodyMedium)
                if let detail = content.detail {
                    Text(detail)
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let timestamp = content.timestamp {
                    Text(timestamp)
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                if let badge = content.badge {
                    Text(badge)
                        .font(CadenceType.captionSemibold)
                        .foregroundStyle(.green)
                }
                Text(content.value)
                    .font(CadenceType.captionMedium)
                    .foregroundStyle(.secondary)
                if content.isDeleted {
                    Text("Deleted")
                        .font(CadenceType.captionSemibold)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("history.deletedSubtitle")
                }
            }
            Image(systemName: "chevron.right")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())

        Button { Haptics.selection(); onOpen() } label: { rowContent }
            .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(content.identifier)
    }
}
