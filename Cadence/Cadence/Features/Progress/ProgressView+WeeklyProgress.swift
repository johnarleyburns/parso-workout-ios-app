import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressAnalyticsView {
    /// Progress root top card: the existing compact three-ring weekly card.
    @ViewBuilder
    var progressWeeklyHeader: some View {
        if let display = progressWeeklyDisplay {
            ProgressWeeklyIntentCard(display: display)
        }
    }

    /// Coach says remains on Progress (SPEC §4.11), using the same daily cache
    /// and prepared section data as before.
    @ViewBuilder
    var progressCoachSaysCard: some View {
        if !ScreenshotSupport.hidesCoachSays {
            CoachSaysView(context: progressCoachSaysContext,
                          cachePolicy: .daily,
                          isReady: progressCoachSaysReady)
                .padding(.top, 20)
        }
    }

    private var progressWeeklyDisplay: WeeklyIntentDisplay? {
        guard let facts = preparedFacts, let summary = preparedWeeklySummary else { return nil }
        let goal = settings.coachSchedulePreferences.weeklySetsPerMuscleGoal
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: facts.weeklySetsByGroup,
            tracked: settings.coachSchedulePreferences.trackedMuscleGroups)
        let tracked = rows.filter(\.isTracked)
        let atTarget = tracked.filter { $0.sets >= Double(max(1, goal)) }.count
        let coverage = HomeDashboardState.MuscleCoverage(
            atTarget: atTarget,
            target: tracked.count,
            displayText: String(localized: "\(atTarget)/\(tracked.count) muscles",
                                bundle: FeatureLocalization.bundle),
            normalized: tracked.isEmpty ? 0 : Double(atTarget) / Double(tracked.count))
        let cardioTarget = max(1, settings.coachSchedulePreferences.weeklyCardioTargetMinutes)
        let cardioMinutes = summary.cardio.moderateEquivalentMinutes
        let cardioProgress = HomeDashboardState.Progress(
            completed: cardioMinutes,
            target: cardioTarget,
            displayText: String(localized: "\(Int(cardioMinutes.rounded()))/\(Int(cardioTarget)) min",
                                bundle: FeatureLocalization.bundle),
            normalized: min(1, max(0, cardioMinutes / cardioTarget)))
        let yogaTarget = max(1, settings.coachSchedulePreferences.weeklyYogaTargetMinutes)
        let yogaMinutes = summary.yogaMinutes ?? 0
        let yogaProgress = HomeDashboardState.Progress(
            completed: yogaMinutes,
            target: yogaTarget,
            displayText: String(localized: "\(Int(yogaMinutes.rounded()))/\(Int(yogaTarget)) min",
                                bundle: FeatureLocalization.bundle),
            normalized: min(1, max(0, yogaMinutes / yogaTarget)))
        return WeeklyIntentPresenter.make(
            strength: HomeDashboardState.Progress(
                completed: 0, target: 1, displayText: "", normalized: 0),
            cardio: cardioProgress,
            yoga: yogaProgress,
            coverage: coverage,
            setsPerMuscleGoal: goal)
    }
}
