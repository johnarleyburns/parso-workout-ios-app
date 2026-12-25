import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Today's scheduled workout, shown instead of Recommended for You and built
/// the same way: text on the left, the workout icon and a chevron on the right,
/// in the same reserved height. The whole card opens the Your Schedule Today
/// screen, where Start, Reschedule and Skip live.
struct HomeTodayScheduleCard: View {
    let item: HomeTodayScheduledItem
    /// Read only when the screen opens.
    let exerciseNames: () -> [String]
    let onStart: () -> Void
    let onReschedule: () -> Void
    let onSkip: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showDetails = false
    @State private var chosen: HomeTodayScheduleAction?

    var body: some View {
        let time = item.homeTimeText
        Button {
            Haptics.selection()
            showDetails = true
        } label: {
            HStack(alignment: .center, spacing: CadenceTheme.cardSpacing) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("Your Schedule Today")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                    Text(item.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .homeTitleLines(2, dynamicTypeSize)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.scheduleToday.title")
                    Text(verbatim: time)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.scheduleToday.time")
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                HomeTodayScheduleIcon(modality: item.modality)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .homeHeroReservedHeight()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cadenceCard(.hero)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [String(localized: "Your Schedule Today"), item.title, time]
            .joined(separator: ", ")))
        .accessibilityHint(Text("Opens your scheduled workout"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.scheduleToday")
        // The choice runs after the screen has closed: Reschedule and Start
        // present screens of their own, and Skip removes this card.
        .sheet(isPresented: $showDetails, onDismiss: runChosenAction) {
            HomeTodayScheduleDetailSheet(item: item, timeText: time,
                                         exerciseNames: exerciseNames()) { action in
                chosen = action
                showDetails = false
            }
        }
    }

    private func runChosenAction() {
        let action = chosen
        chosen = nil
        switch action {
        case .start: onStart()
        case .reschedule: onReschedule()
        case .skip: onSkip()
        case nil: break
        }
    }
}

enum HomeTodayScheduleAction { case start, reschedule, skip }

private struct HomeTodayScheduleIcon: View {
    let modality: HomeWorkoutModality?

    var body: some View {
        Image(systemName: symbol)
            .cadenceFont(.title)
            .foregroundStyle(CadenceTheme.accentText)
            .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
            .background(CadenceTheme.accent.opacity(0.14), in: Circle())
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch modality {
        case .some(.strength): return "dumbbell.fill"
        case .some(.cardio): return "heart.fill"
        case .some(.yoga): return "figure.yoga"
        case .none: return "calendar"
        }
    }
}

private extension HomeTodayScheduledItem {
    var homeTimeText: String {
        let time = HomeTodaySchedulePresenter.timeText(for: scheduledDate)
        if isRepeating {
            return String(localized: "\(time) · repeating")
        }
        return String(localized: "\(time) · \(durationMinutes) min")
    }
}

/// The scheduled workout's own screen, matching Recommended for You: what it
/// is, then Start this Workout, Reschedule and Skip.
struct HomeTodayScheduleDetailSheet: View {
    let item: HomeTodayScheduledItem
    let timeText: String
    let exerciseNames: [String]
    let onChoose: (HomeTodayScheduleAction) -> Void

    @Environment(\.dismiss) private var dismiss

    private var startTitle: LocalizedStringKey {
        item.status == .started ? "Resume" : "Start this Workout"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    HStack(alignment: .top, spacing: CadenceTheme.cardSpacing) {
                        HomeTodayScheduleIcon(modality: item.modality)
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(item.title)
                                .cadenceFont(.title)
                                .fixedSize(horizontal: false, vertical: true)
                            Label(timeText, systemImage: "clock")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.accentText)
                        }
                    }
                    if !exerciseNames.isEmpty {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text("Workout")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Text(verbatim: exerciseNames.map(\.localizedExerciseName).joined(separator: " · "))
                                .cadenceFont(.body)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("home.scheduleToday.exercises")
                        }
                    }
                    VStack(spacing: CadenceTheme.cardSpacing) {
                        Button { onChoose(.start) } label: {
                            Label(startTitle, systemImage: "play.fill")
                        }
                        .buttonStyle(CadencePrimaryButtonStyle())
                        .accessibilityIdentifier("home.scheduleToday.start")
                        Button { onChoose(.reschedule) } label: {
                            Label("Reschedule", systemImage: "calendar.badge.clock")
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle())
                        .accessibilityIdentifier("home.scheduleToday.reschedule")
                        Button { onChoose(.skip) } label: {
                            Label("Skip", systemImage: "minus.circle")
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle())
                        .accessibilityIdentifier("home.scheduleToday.skip")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Your Schedule Today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                        .accessibilityIdentifier("home.scheduleToday.close")
                }
            }
        }
        .accessibilityIdentifier("home.scheduleToday.sheet")
    }
}
