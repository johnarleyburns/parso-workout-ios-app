import CadenceCore
import CadenceWorkoutFeatures

extension ProgressAnalyticsView {
    /// Wait for the section data before asking the model, so a cached message is
    /// never generated from an empty first frame.
    var progressCoachSaysReady: Bool {
        preparedFacts != nil || activeSessions.isEmpty || questionSelection.selected == .consistency
    }

    var progressCoachSaysContext: CoachSaysContext {
        CoachSaysContexts.progress(
            question: questionSelection.selected,
            sessions: activeSessions,
            assessments: allAssessments,
            strengthData: preparedStrengthData,
            selectedLifts: selectedStrengthNames,
            prEvents: preparedPREvents,
            facts: preparedFacts,
            readiness: todayReadiness,
            unit: settings.unit)
    }
}
