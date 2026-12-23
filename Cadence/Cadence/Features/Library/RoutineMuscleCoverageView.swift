import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Whole-routine direct/indirect coverage. This is intentionally separate from
/// the user's completed weekly volume: it answers what the prescribed routine
/// would train if every listed set were performed.
struct RoutineMuscleCoverageView: View {
    let coverage: RoutineMuscleCoverage
    var showsHeader: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            if showsHeader {
                ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                    CadenceSectionHeader("Muscle coverage")
                    Spacer(minLength: 0)
                    Text("If you complete every set")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        CadenceSectionHeader("Muscle coverage")
                        Text("If you complete every set")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
            }

            if coverage.orderedGroups.isEmpty {
                Text("This routine has no mapped muscle groups.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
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
        return VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text(group.displayName)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                if direct > 0 {
                    Label("\(direct) direct", systemImage: "circle.fill")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.muscleProductive)
                }
                if indirect > 0 {
                    Label("\(indirect) indirect", systemImage: "circle.lefthalf.filled")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.muscleBuilding)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("routine.muscleCoverage.\(group.rawValue)")
    }
}
