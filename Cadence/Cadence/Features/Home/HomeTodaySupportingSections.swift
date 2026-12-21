import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// P054 rest-day state. It keeps the existing "Easy options" escape hatch
/// without presenting a competing filled Start action.
struct HomeRestDayHeroCard: View {
    let reason: String?
    let onEasyOptions: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Label("Rest day", systemImage: "moon.stars")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
            Text("Recovery day")
                .font(CadenceType.title)
                .foregroundStyle(CadenceTheme.textPrimary)
            if let reason, !reason.isEmpty {
                Text(reason)
                    .font(CadenceType.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: onEasyOptions) {
                Text("Easy options")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("home.hero.restOptions")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard(.hero)
        .accessibilityIdentifier("home.hero")
    }
}

extension HomeView {
    /// Other planned occurrences for today stay reachable below the launch
    /// choices. During an active workout the rows are informational only so
    /// they never compete with Resume.
    @ViewBuilder
    var homeRemainingScheduleSection: some View {
        let scheduled = cachedTodayScheduledItems
        let selection = todayHeroSelection(scheduled: scheduled)
        let heroID: String? = {
            if case .plan(let id) = selection { return id }
            return nil
        }()
        let remaining = scheduled.filter { $0.occurrenceID != heroID }
        if !remaining.isEmpty {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                CadenceSectionHeader("Today's Plan")
                VStack(spacing: 0) {
                    ForEach(remaining) { item in
                        if homeSuppressStarts {
                            HomeRemainingScheduleRow(item: item)
                        } else {
                            Button {
                                Haptics.selection()
                                startTodayScheduledWorkout(item)
                            } label: {
                                HomeRemainingScheduleRow(item: item)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Shows workout details")
                            .accessibilityIdentifier("home.schedule.remaining.\(item.occurrenceID)")
                        }
                        if item.id != remaining.last?.id {
                            Divider().padding(.leading, 36)
                        }
                    }
                }
                .cadenceCard()
            }
            .accessibilityIdentifier("home.schedule.remainingList")
        }
    }

    var homeSavedRoutinesRow: some View {
        HomeTodayModuleRow(title: "Saved workouts",
                           systemImage: "square.stack.3d.up",
                           identifier: "home.savedWorkouts") {
            Haptics.selection()
            path.append(HomeRoute.savedWorkouts)
        }
    }

    var homeWeeklySummaryRow: some View {
        HomeTodayModuleRow(title: "This Week",
                           systemImage: "chart.line.uptrend.xyaxis",
                           identifier: "home.weeklySummary") {
            Haptics.selection()
            rootTabSelection.wrappedValue = .progress
        }
    }

    /// Existing below-the-fold Today entries kept reachable by the redesign.
    var homeHistorySection: some View {
        HomeMyHistorySection(
            entries: homeWeekHistoryEntries,
            onOpen: openWeekWorkout,
            onShowMore: {
                Haptics.selection()
                path.append(HomeRoute.history)
            })
    }

    var homeFillGapsRow: some View {
        HomeTodayModuleRow(title: "Fill the Gaps",
                           systemImage: "plus.circle",
                           identifier: "home.fillGaps") {
            Haptics.selection()
            fillGapsPresented = true
        }
    }

    var homeEasyOptionsRow: some View {
        HomeTodayModuleRow(title: "Easy options",
                           systemImage: "leaf",
                           identifier: "home.easyOptions") {
            Haptics.selection()
            recoveryOptionsPresented = true
        }
    }
}

private struct HomeRemainingScheduleRow: View {
    let item: HomeTodayScheduledItem

    var body: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: symbol)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(item.title)
                    .font(CadenceType.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(metadata)
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer(minLength: 0)
            if item.status == .started {
                Text("IN PROGRESS")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
            }
            Image(systemName: "chevron.right")
                .foregroundStyle(CadenceTheme.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, CadenceTheme.rowVerticalPadding)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch item.modality {
        case .some(.strength): return "dumbbell.fill"
        case .some(.cardio): return "heart.fill"
        case .some(.yoga): return "figure.yoga"
        case .none: return "calendar"
        }
    }

    private var metadata: String {
        let time = HomeTodaySchedulePresenter.timeText(for: item.scheduledDate)
        if item.isRepeating {
            return String(localized: "\(time) · repeating")
        }
        return String(localized: "\(time) · \(item.durationMinutes) min")
    }
}

private struct HomeTodayModuleRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: systemImage)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                Text(title)
                    .font(CadenceType.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(CadenceTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cadenceCard()
        .accessibilityIdentifier(identifier)
    }
}
