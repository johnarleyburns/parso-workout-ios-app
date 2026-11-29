import CadenceWorkoutFeatures

/// A Find-tab draft has no warm-up editor of its own. Starting it must follow
/// the same warm-up path as every other workout: use the user's configured
/// warm-up when the draft did not carry an explicit one.
public enum PlanningDraftStartPresentation {
    public static func planForStart(_ plan: EditablePlan,
                                    settingsWarmupMinutes: Int) -> EditablePlan {
        var started = plan
        if started.warmupMinutes == 0 {
            started.warmupMinutes = max(0, settingsWarmupMinutes)
        }
        return started
    }
}
