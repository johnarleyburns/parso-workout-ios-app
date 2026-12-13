import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Whole-routine direct/indirect coverage. This is intentionally separate from
/// the user's completed weekly volume: it answers what the prescribed routine
/// would train if every listed set were performed.
struct RoutineMuscleCoverageView: View {
    let coverage: RoutineMuscleCoverage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Muscle coverage")
                    .font(CadenceType.bodySemibold)
                Spacer()
                Text("If you complete every set")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }

            if coverage.orderedGroups.isEmpty {
                Text("This routine has no mapped muscle groups.")
                    .font(CadenceType.body)
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44, alignment: .leading)
            } else {
                MuscleCoverageDiagram(direct: coverage.directGroups,
                                      indirect: coverage.indirectGroups,
                                      height: 190)
                ForEach(coverage.orderedGroups) { group in
                    coverageRow(group)
                }
            }
        }
        .accessibilityIdentifier("routine.muscleCoverage")
    }

    private func coverageRow(_ group: MuscleGroup) -> some View {
        let direct = coverage.directSets[group] ?? 0
        let indirect = coverage.indirectSets[group] ?? 0
        return HStack(spacing: 8) {
            Text(group.displayName)
                .font(CadenceType.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            if direct > 0 {
                Label("\(direct) direct", systemImage: "circle.fill")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.muscleProductive)
            }
            if indirect > 0 {
                Label("\(indirect) indirect", systemImage: "circle.lefthalf.filled")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.muscleBuilding)
            }
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("routine.muscleCoverage.\(group.rawValue)")
    }
}
