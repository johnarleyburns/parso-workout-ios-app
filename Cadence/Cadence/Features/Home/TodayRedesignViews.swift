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
/// large Today title, Settings, and an overflow menu for the destinations
/// removed from the scrolling Today body. Past workouts live on Progress; the
/// date moved to the weather row on the recommendation card.
struct TodayScreenHeader: View {
    let supporterBadge: HomeHeaderPresentation.SupporterBadge?
    let onSupporterTap: () -> Void
    let onSettings: () -> Void
    let onRoutines: () -> Void
    let onYoga: () -> Void
    let onSavedWorkouts: () -> Void
    let onThisWeek: () -> Void
    let onFillGaps: () -> Void
    let onEasyOptions: () -> Void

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
                HStack(spacing: CadenceTheme.chipGap) {
                    Menu {
                        Button(action: onRoutines) {
                            Label("Browse routines", systemImage: "list.bullet")
                        }
                        Button(action: onYoga) {
                            Label("Yoga", systemImage: "figure.yoga")
                        }
                        Button(action: onSavedWorkouts) {
                            Label("Saved workouts", systemImage: "square.stack.3d.up")
                        }
                        Button(action: onThisWeek) {
                            Label("This Week", systemImage: "chart.line.uptrend.xyaxis")
                        }
                        Divider()
                        Button(action: onFillGaps) {
                            Label("Fill the Gaps", systemImage: "plus.circle")
                        }
                        Button(action: onEasyOptions) {
                            Label("Easy options", systemImage: "leaf")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .frame(width: CadenceTheme.circleButtonDiameter,
                                   height: CadenceTheme.circleButtonDiameter)
                            .background(CadenceTheme.card, in: Circle())
                            .contentShape(Circle())
                    }
                    .cadenceStableMenu()
                    .accessibilityLabel("More")
                    .accessibilityIdentifier("home.more")
                    CadenceCircleButton(systemImage: "slider.horizontal.3",
                                        label: "Settings",
                                        accessibilityIdentifier: "home.settings",
                                        action: onSettings)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Title sits under the toolbar row, never on top of its controls.
            Text("Today")
                .cadenceFont(.screenTitle)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("home.title")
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
