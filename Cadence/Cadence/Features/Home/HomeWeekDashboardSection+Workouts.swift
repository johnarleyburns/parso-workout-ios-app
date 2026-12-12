import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension HomeWeekDashboardSection {
    func activityDose(_ dose: WeeklyActivitySummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Activity Dose")
                .font(CadenceType.bodySemibold)
                .foregroundStyle(.purple)
            HStack {
                Text("Actual activity")
                Spacer()
                Text("\(Int(dose.actualActivityMinutes.rounded())) min")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            HStack {
                Text("Standard MET-minutes")
                Spacer()
                Text("\(Int(dose.totalStandardMETMinutes.rounded()))")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            if let citation = CitationRegistry.citation(forId: "compendium2024AdultPhysicalActivities") {
                CitationLink(citation: citation,
                             context: "MET-minutes are a separate standardized activity-dose estimate; they are not a replacement for cardio guideline credit.",
                             compact: true)
            }
        }
        .font(CadenceType.caption)
        .accessibilityIdentifier("home.week.activityDose")
    }

    var myWorkoutsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            if plannedItems.isEmpty && inProgressSessions.isEmpty && completedEntries.isEmpty {
                Text("No workouts this week.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(plannedItems) { item in
                Button { Haptics.selection(); onOpenPlanned(item.id) } label: {
                    myWorkoutRow(title: item.title, detail: item.detail, badge: "PLANNED", badgeTint: .teal)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows workout details")
                .accessibilityIdentifier("home.week.planned.\(item.id.uuidString)")
            }
            ForEach(inProgressSessions, id: \.id) { session in
                Button { onResumeWorkout(session) } label: {
                    myWorkoutRow(title: session.title.isEmpty ? String(localized: "Strength session") : session.title,
                                 detail: String(localized: "\(session.setsCount) sets logged"),
                                 badge: "IN PROGRESS", badgeTint: .orange)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Resumes the workout")
                .accessibilityIdentifier("home.week.inProgress.\(session.id.uuidString)")
            }
            ForEach(completedEntries) { entry in
                HomeWeekWorkoutRow(entry: entry) { onOpenWorkout(entry) }
            }
            Button { Haptics.selection(); onShowHistory() } label: {
                HStack {
                    Text("Show more…")
                    Spacer()
                    Image(systemName: "chevron.right").font(CadenceType.captionSemibold)
                }
                .font(CadenceType.bodySemibold)
                .foregroundStyle(.tint)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens workout history")
            .accessibilityIdentifier("home.week.myWorkouts.showMore")
        }
        .accessibilityIdentifier("home.week.group.myworkouts")
    }

    func myWorkoutRow(title: String, detail: String, badge: String, badgeTint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar").font(CadenceType.caption).foregroundStyle(badgeTint)
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(CadenceType.bodyMedium)
                Text(detail).font(CadenceType.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(badge).font(CadenceType.captionSemibold).foregroundStyle(badgeTint)
            Image(systemName: "chevron.right").font(CadenceType.captionSemibold).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
