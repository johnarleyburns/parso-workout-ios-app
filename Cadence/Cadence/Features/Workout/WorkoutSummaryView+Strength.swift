import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension WorkoutSummaryView {
    // MARK: Strength exercises

    /// Every exercise expands **in place** to a read-only, per-performer set list
    /// (field test 2026-08-18 #1, decisions **D6**/**D7**): the old bottom
    /// `Partners` roll-up is gone because those numbers now live in these rows.
    /// The whole section is now collapsed by default behind its own disclosure.
    var strengthSection: some View {
        DisclosureGroup(isExpanded: $exercisesExpanded) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(data.exercises, id: \.name) { ex in
                    let key = ex.sourceExerciseID?.uuidString ?? ex.name
                    WorkoutSummaryExerciseRow(
                        line: ex,
                        unit: settings.unit,
                        isExpanded: expandedExerciseIDs.contains(key),
                        idPrefix: "summary.exercise",
                        onToggle: {
                            withAnimation {
                                if expandedExerciseIDs.contains(key) {
                                    expandedExerciseIDs.remove(key)
                                } else {
                                    expandedExerciseIDs.insert(key)
                                }
                            }
                        })
                }
                Text("Tap an exercise to see every set. Use Edit to change them.")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            .padding(.top, 8)
        } label: {
            Text("Exercises").cadenceFont(.bodySemibold)
        }
        .tint(CadenceTheme.link)
        .accessibilityIdentifier("summary.exercises")
    }
}
