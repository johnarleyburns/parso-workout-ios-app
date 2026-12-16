import SwiftUI
import CadenceCore
import CadencePhoneFeatures

enum CalendarCategory {
    case strength, cardio, yoga, other

    init(_ occurrence: ScheduledWorkoutOccurrence) {
        switch occurrence.routineReference?.kind {
        case .strengthBuiltIn, .strengthCustom: self = .strength
        case .yogaBuiltIn, .yogaCustom: self = .yoga
        case .cardio, .personalized, .interval: self = .cardio
        case nil: self = .other
        }
    }

    var symbol: String {
        switch self {
        case .strength: return "dumbbell.fill"
        case .cardio: return "heart.fill"
        case .yoga: return "figure.mind.and.body"
        case .other: return "calendar"
        }
    }

    var tint: Color {
        switch self {
        case .strength: return CadenceTheme.success
        case .cardio: return CadenceTheme.accentText
        case .yoga: return CadenceTheme.yoga
        case .other: return CadenceTheme.textSecondary
        }
    }
}

func calendarStatusTitle(for status: ScheduleOccurrenceStatus) -> String {
    switch status {
    case .scheduled: return String(localized: "Scheduled")
    case .started: return String(localized: "In progress")
    case .completed: return String(localized: "Complete")
    case .skipped: return String(localized: "Skip")
    case .rescheduled: return String(localized: "Reschedule")
    case .cancelled: return String(localized: "Cancel")
    }
}

struct CalendarAgendaCard: View {
    let occurrences: [ScheduledWorkoutOccurrence]
    let onOpen: (ScheduledWorkoutOccurrence) -> Void
    var onReschedule: ((ScheduledWorkoutOccurrence) -> Void)? = nil
    var onSkip: ((ScheduledWorkoutOccurrence) -> Void)? = nil
    var onRestore: ((ScheduledWorkoutOccurrence) -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(occurrences.enumerated()), id: \.element.id) { index, occurrence in
                row(occurrence)
                if index < occurrences.count - 1 {
                    Divider().padding(.leading, 68)
                }
            }
        }
        .cadenceCard()
    }

    private func row(_ occurrence: ScheduledWorkoutOccurrence) -> some View {
        let status = calendarStatusTitle(for: occurrence.status)
        return Button {
            onOpen(occurrence)
        } label: {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                Text(occurrence.date.formatted(date: .omitted, time: .shortened))
                    .cadenceFont(.captionMedium)
                    .monospacedDigit()
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minWidth: 52, alignment: .leading)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(occurrence.title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if occurrence.isRepeating {
                            Image(systemName: "repeat")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityHidden(true)
                        }
                        Text(status)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CadenceTheme.rowVerticalPadding)
            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let onReschedule {
                Button("Reschedule") { onReschedule(occurrence) }
            }
            if occurrence.canSkipOccurrence, let onSkip {
                Button("Skip") { onSkip(occurrence) }
            }
            if occurrence.canRestoreOccurrence, let onRestore {
                Button("Restore") { onRestore(occurrence) }
            }
        }
        .accessibilityAction(named: Text("Reschedule")) {
            onReschedule?(occurrence)
        }
        .accessibilityLabel(Text("\(occurrence.title), \(occurrence.date.formatted(date: .omitted, time: .shortened)), \(status)"))
        .accessibilityIdentifier("calendar.item.\(occurrence.id)")
    }
}
