import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private enum HomeScheduleCardMetrics {
    static let titleLineLimit = 1
}

/// Today's scheduled-workout card. It replaces Recommended for You whenever a
/// visible schedule occurs today and mirrors the recommendation card's layout:
/// a titled header, the workout and scheduled time, and Start plus a smaller
/// Reschedule action.
struct HomeTodayScheduleCard: View {
    let item: HomeTodayScheduledItem
    let onStart: () -> Void
    let onReschedule: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Your Schedule Today", systemImage: "calendar")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(CadenceType.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: 38, minHeight: 38)
                    .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(CadenceType.bodySemibold)
                        .lineLimit(HomeScheduleCardMetrics.titleLineLimit)
                        .accessibilityIdentifier("home.scheduleToday.title")
                    Label(timeText, systemImage: "clock")
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("home.scheduleToday.time")
                    Text("Scheduled on your calendar for today.")
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier("home.scheduleToday.reason")
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label(startLabel, systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .font(CadenceType.bodySemibold)
                .cadenceGlassButton(prominent: true, tint: CadenceTheme.accent)
                .accessibilityIdentifier("home.scheduleToday.start")

                Button(action: onReschedule) {
                    Label("Reschedule", systemImage: "calendar.badge.clock")
                }
                .font(CadenceType.captionSemibold)
                .buttonStyle(.bordered)
                .controlSize(.small)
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
        .padding(LayoutMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .green)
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
