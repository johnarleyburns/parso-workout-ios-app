import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeWeekDashboardSection {
    func activityDose(_ dose: WeeklyActivitySummary) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text("Activity Dose")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: CadenceTheme.rowGap) {
                Text("Actual activity")
                Spacer(minLength: 0)
                Text("\(Int(dose.actualActivityMinutes.rounded())) min")
                    .monospacedDigit().foregroundStyle(CadenceTheme.textSecondary)
            }
            HStack(spacing: CadenceTheme.rowGap) {
                Text("Standard MET-minutes")
                Spacer(minLength: 0)
                Text("\(Int(dose.totalStandardMETMinutes.rounded()))")
                    .monospacedDigit().foregroundStyle(CadenceTheme.textSecondary)
            }
            if let citation = CitationRegistry.citation(forId: "compendium2024AdultPhysicalActivities") {
                CitationLink(citation: citation,
                             context: String(localized: "MET-minutes are a separate standardized activity-dose estimate; they are not a replacement for cardio guideline credit."),
                             compact: true)
            }
        }
        .cadenceFont(.caption)
        .foregroundStyle(CadenceTheme.textPrimary)
        .accessibilityIdentifier("home.week.activityDose")
    }

    var completedEntriesByDay: [(day: Date, entries: [TodayActivityPresenter.Entry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: completedEntries) {
            calendar.startOfDay(for: $0.occurredAt)
        }
        return grouped.keys.sorted(by: >).map { day in
            (day, grouped[day, default: []].sorted { $0.occurredAt > $1.occurredAt })
        }
    }

    var myWorkoutsList: some View {
        let groupedEntries = completedEntriesByDay
        return VStack(alignment: .leading, spacing: 0) {
            if plannedItems.isEmpty && inProgressSessions.isEmpty && completedEntries.isEmpty {
                Text("No workouts this week.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                           alignment: .leading)
            }
            ForEach(plannedItems) { item in
                Button { Haptics.selection(); onOpenPlanned(item.id) } label: {
                    myWorkoutRow(title: item.title, detail: item.detail, badge: String(localized: "PLANNED"), badgeTint: .teal)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows workout details")
                .accessibilityIdentifier("home.week.planned.\(item.id.uuidString)")
            }
            ForEach(inProgressSessions, id: \.id) { session in
                Button { onResumeWorkout(session) } label: {
                    myWorkoutRow(title: session.title.isEmpty ? String(localized: "Strength session") : session.title,
                                 detail: String(localized: "\(session.setsCount) sets logged"),
                                 badge: String(localized: "IN PROGRESS"), badgeTint: .orange)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Resumes the workout")
                .accessibilityIdentifier("home.week.inProgress.\(session.id.uuidString)")
            }
            ForEach(groupedEntries.indices, id: \.self) { index in
                let group = groupedEntries[index]
                Text(verbatim: group.day.formatted(date: .abbreviated, time: .omitted))
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
                ForEach(group.entries) { entry in
                    HomeWeekWorkoutRow(entry: entry) { onOpenWorkout(entry) }
                }
            }
            Button { Haptics.selection(); onShowHistory() } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Text("Show more…")
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").cadenceFont(.captionSemibold)
                }
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens workout history")
            .accessibilityIdentifier("home.week.myWorkouts.showMore")
        }
        .accessibilityIdentifier("home.week.group.myworkouts")
    }

    func myWorkoutRow(title: String, detail: String, badge: String, badgeTint: Color) -> some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: "calendar")
                .cadenceFont(.caption)
                .foregroundStyle(badgeTint)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(title).cadenceFont(.bodyMedium).foregroundStyle(CadenceTheme.textPrimary)
                Text(detail)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Text(badge).cadenceFont(.captionSemibold).foregroundStyle(badgeTint)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textTertiary)
        }
        .padding(.vertical, CadenceTheme.rowVerticalPadding)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }
}
