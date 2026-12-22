import SwiftUI

private struct RootTabSelectionKey: EnvironmentKey {
    static var defaultValue: Binding<RootTabView.Tab> { .constant(.home) }
}

extension EnvironmentValues {
    /// App-level tab selection, so a routine hand-off can return to Today
    /// without a nested sheet.
    var rootTabSelection: Binding<RootTabView.Tab> {
        get { self[RootTabSelectionKey.self] }
        set { self[RootTabSelectionKey.self] = newValue }
    }
}

extension Notification.Name {
    /// Carries an `EditablePlan` from Find's routine detail to Today's start
    /// flow. Named for the routine hand-off now that the workout draft is gone.
    static let cadenceStartRoutinePlan = Notification.Name("cadence.startRoutinePlan")
    /// Progress › Muscles shortcut: opens Find exercises with this query.
    static let cadenceFindExerciseSearch = Notification.Name("cadence.findExerciseSearch")
    /// This week › Muscle balance: opens Progress › Muscles.
    static let cadenceShowProgressMuscles = Notification.Name("cadence.showProgressMuscles")
}
