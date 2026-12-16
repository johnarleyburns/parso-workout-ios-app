import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Today's scheduled-workout hero. It replaces Recommended for You whenever a
/// visible schedule occurs today and mirrors the recommendation card's layout:
/// a status caption, the workout title, scheduled time, rationale, and Start
/// plus a secondary Reschedule action.
struct HomeTodayScheduleCard: View {
    let item: HomeTodayScheduledItem
    let onStart: () -> Void
    let onReschedule: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Label("Your Schedule Today", systemImage: "calendar")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)

            HStack(alignment: .top, spacing: CadenceTheme.cardSpacing) {
                Image(systemName: symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(item.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.scheduleToday.title")
                    Label(timeText, systemImage: "clock")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("home.scheduleToday.time")
                    Text("Scheduled on your calendar for today.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.scheduleToday.reason")
                }
            }

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label(startLabel, systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("home.scheduleToday.start")

                Button(action: onReschedule) {
                    Label("Reschedule", systemImage: "calendar.badge.clock")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("home.scheduleToday.reschedule")

                Button(action: onSkip) {
                    Label("Skip", systemImage: "minus.circle")
                }
                .font(CadenceType.captionSemibold)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("home.scheduleToday.skip")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceCard(.hero)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.scheduleToday")
    }

    private var startLabel: LocalizedStringKey {
        item.status == .started ? "Resume" : "Start"
    }

    private var symbol: String {
        switch item.modality {
        case .some(.strength): return "dumbbell.fill"
        case .some(.cardio): return "heart.fill"
        case .some(.yoga): return "figure.yoga"
        case .none: return "calendar"
        }
    }

    private var timeText: String {
        let time = HomeTodaySchedulePresenter.timeText(for: item.scheduledDate)
        if item.isRepeating {
            return String(localized: "\(time) · repeating")
        }
        return String(localized: "\(time) · \(item.durationMinutes) min")
    }
}
