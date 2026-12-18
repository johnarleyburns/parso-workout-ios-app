import SwiftUI
import CadenceCore

extension WorkoutSummaryView {
    /// The summary reuses the same green/amber front-and-back map as exercise
    /// rows and routine detail. Only completed owner working sets are counted.
    @ViewBuilder
    var summaryMuscleCoverage: some View {
        if data.kind == .strength,
           !data.directSetsByMuscle.isEmpty || !data.indirectSetsByMuscle.isEmpty {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                CadenceSectionHeader("Muscle coverage")
                MuscleCoverageDiagram(
                    direct: Set(data.directSetsByMuscle.keys),
                    indirect: Set(data.indirectSetsByMuscle.keys),
                    height: 190)
            }
            .cadenceCard()
            .accessibilityIdentifier("summary.muscleCoverage")
        }
    }
}
