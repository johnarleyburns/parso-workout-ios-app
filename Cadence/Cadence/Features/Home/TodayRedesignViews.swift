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

/// Today's redesigned top row (SPEC §4.1): date label, large Today title, and
/// circular History and Settings actions. The native navigation bar is hidden
/// on Today so this header can carry the screen title exactly like the mockup.
struct TodayScreenHeader: View {
    let dateText: String
    let supporterBadge: HomeHeaderPresentation.SupporterBadge?
    let onHistory: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 8) {
                    Text(verbatim: dateText)
                        .textCase(.uppercase)
                        .tracking(CadenceTheme.sectionLabelTracking)
                        .cadenceFont(.sectionLabel)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let badge = supporterBadge {
                        HStack(spacing: 4) {
                            Image(systemName: badge.systemImage)
                                .accessibilityHidden(true)
                            Text(badge.text)
                        }
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.achievementText)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(badge.accessibilityLabel)
                        .accessibilityIdentifier(badge.accessibilityIdentifier)
                    }
                }
                Text("Today")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("home.title")
            }
            Spacer(minLength: 0)
            HStack(spacing: CadenceTheme.chipGap) {
                CadenceCircleButton(systemImage: "clock.arrow.circlepath",
                                    label: "History",
                                    accessibilityIdentifier: "home.history",
                                    action: onHistory)
                CadenceCircleButton(systemImage: "slider.horizontal.3",
                                    label: "Settings",
                                    accessibilityIdentifier: "home.settings",
                                    action: onSettings)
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
