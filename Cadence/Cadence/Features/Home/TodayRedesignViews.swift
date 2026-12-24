import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Hides the native navigation bar only for Today, leaving the dedicated week
/// surfaces with their existing Done toolbar.
struct TodayNavigationBarModifier: ViewModifier {
    let hidden: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if hidden {
            content.toolbar(.hidden, for: .navigationBar)
        } else {
            content
        }
    }
}

/// Today's redesigned top row (SPEC §4.1): a heart-only Supporter mark,
/// local-time greeting title, and Settings. The header overflow is gone and
/// the Easy tile lives in the Start grid; past workouts stay on Progress.
struct TodayScreenHeader: View {
    let supporterBadge: HomeHeaderPresentation.SupporterBadge?
    let onSupporterTap: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: CadenceTheme.rowGap) {
                if let badge = supporterBadge {
                    Button {
                        Haptics.selection()
                        onSupporterTap()
                    } label: {
                        Image(systemName: badge.systemImage)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.achievementText)
                            .frame(width: CadenceTheme.circleButtonDiameter,
                                   height: CadenceTheme.circleButtonDiameter)
                            .background(CadenceTheme.card, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(badge.accessibilityLabel)
                    .accessibilityHint("Shows a thank-you message")
                    .accessibilityIdentifier(badge.accessibilityIdentifier)
                }
                Spacer(minLength: 0)
                CadenceCircleButton(systemImage: "slider.horizontal.3",
                                    label: "Settings",
                                    action: onSettings)
                    .accessibilityIdentifier("home.settings")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Title sits under the toolbar row, never on top of its controls.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                Text(verbatim: TodayGreeting(date: context.date).title)
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    // One left edge for the greeting, date, card text and START.
                    .padding(.leading, CadenceTheme.cardInset)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("home.title")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("home.header")
    }
}

/// Tappable weekly rings card on Today. Opens the dedicated This week screen
/// (SPEC §4.2) with the existing three-ring projection.
struct TodayWeekRingsCard: View {
    let display: WeeklyIntentDisplay
    let workoutCount: Int
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .center, spacing: CadenceTheme.cardInset) {
                WeeklyIntentRingsCard(display: display,
                                      tabSelection: .constant(.home),
                                      compact: true)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("This Week")
                        .textCase(.uppercase)
                        .tracking(CadenceTheme.sectionLabelTracking)
                        .cadenceFont(.sectionLabel)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Text("\(workoutCount) workouts")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(CadenceTheme.cardInset)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("This Week"))
        .accessibilityValue(Text("\(workoutCount) workouts"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.week.rings")
    }
}

/// Scheduled-day indoor alternative, preserved from the old Today secondary
/// slot as a secondary row on the hero.
struct TodayIndoorAlternativeCard: View {
    let alternative: HomeRecommendation
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: alternative.symbol)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(width: CadenceTheme.rowIconColumn,
                           height: CadenceTheme.rowIconColumn)
                    .background(CadenceTheme.raisedSurface, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Indoor alternative")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text("Preview without changing your schedule")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .padding(.horizontal, CadenceTheme.cardInset)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
