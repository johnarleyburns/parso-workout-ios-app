import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressAnalyticsView {
    /// Progress root top card: the existing compact three-ring weekly card. While
    /// the week is added up the same card stands there with its numbers blanked,
    /// so the page never moves when they arrive.
    var progressWeeklyHeader: some View {
        let isReady = preparedFacts != nil && preparedWeeklySummary != nil
        return ProgressWeeklyIntentCard(display: progressWeeklyDisplay)
            .redacted(reason: isReady ? [] : .placeholder)
            .allowsHitTesting(isReady)
            .accessibilityHidden(!isReady)
    }

    /// Weekly display built from the prepared section data; zeros until it is there.
    private var progressWeeklyDisplay: WeeklyIntentDisplay {
        let setsByGroup = preparedFacts?.weeklySetsByGroup ?? [:]
        let goal = settings.coachSchedulePreferences.weeklySetsPerMuscleGoal
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: setsByGroup,
            tracked: settings.coachSchedulePreferences.trackedMuscleGroups)
        let tracked = rows.filter(\.isTracked)
        // FEATURE_PARITY: the Strength ring is weekly strength sets, matching
        // Today's rings card, not muscle-coverage count.
        let strengthSets = setsByGroup.values.reduce(0.0, +)
        let strengthTarget = max(1, Double(max(1, goal) * max(1, tracked.count)))
        let strengthProgress = HomeDashboardState.Progress(
            completed: strengthSets,
            target: strengthTarget,
            displayText: String(localized: "\(Int(strengthSets.rounded()))/\(Int(strengthTarget)) sets",
                                bundle: FeatureLocalization.bundle),
            normalized: min(1, max(0, strengthSets / strengthTarget)))
        let cardioTarget = max(1, settings.coachSchedulePreferences.weeklyCardioTargetMinutes)
        let cardioMinutes = preparedWeeklySummary?.cardio.moderateEquivalentMinutes ?? 0
        let cardioProgress = HomeDashboardState.Progress(
            completed: cardioMinutes,
            target: cardioTarget,
            displayText: String(localized: "\(Int(cardioMinutes.rounded()))/\(Int(cardioTarget)) min",
                                bundle: FeatureLocalization.bundle),
            normalized: min(1, max(0, cardioMinutes / cardioTarget)))
        let yogaTarget = max(1, settings.coachSchedulePreferences.weeklyYogaTargetMinutes)
        let yogaMinutes = preparedWeeklySummary?.yogaMinutes ?? 0
        let yogaProgress = HomeDashboardState.Progress(
            completed: yogaMinutes,
            target: yogaTarget,
            displayText: String(localized: "\(Int(yogaMinutes.rounded()))/\(Int(yogaTarget)) min",
                                bundle: FeatureLocalization.bundle),
            normalized: min(1, max(0, yogaMinutes / yogaTarget)))
        return WeeklyIntentPresenter.make(
            strength: strengthProgress,
            cardio: cardioProgress,
            yoga: yogaProgress)
    }
}
