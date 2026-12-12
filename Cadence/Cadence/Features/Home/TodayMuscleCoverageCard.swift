import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Compact phone Today card. It shows the three tracked groups furthest from
/// the user's weekly set goal and sends the full inspectable map to Progress.
/// The full 440 pt anatomy belongs on Progress, not in Today's start flow.
struct TodayMuscleCoverageCard: View {
    let rows: [HomeDashboardState.VolumeRow]
    let coverage: HomeDashboardState.MuscleCoverage
    let setsPerMuscleGoal: Int
    let onViewAll: () -> Void

    private var behind: [HomeDashboardState.VolumeRow] {
        rows.filter { $0.isTracked
            && $0.sets < Double(max(1, setsPerMuscleGoal)) }
            .sorted {
                if $0.sets != $1.sets { return $0.sets < $1.sets }
                return MuscleGroup.canonicalIndex($0.group) < MuscleGroup.canonicalIndex($1.group)
            }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Muscle coverage")
                    .font(CadenceType.bodySemibold)
                Spacer()
                Button("View all", action: onViewAll)
                    .font(CadenceType.bodySemibold)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("home.muscleCoverage.viewAll")
            }

            Text("\(coverage.atTarget) of \(coverage.target) at target")
                .font(CadenceType.body)
                .foregroundStyle(.secondary)

            if behind.isEmpty {
                Label("Every major muscle is at target this week.",
                      systemImage: "checkmark.circle.fill")
                    .font(CadenceType.body)
                    .foregroundStyle(CadenceTheme.positiveText)
                    .frame(minHeight: 44)
            } else {
                ForEach(behind) { row in
                    HStack(spacing: 10) {
                        Text(row.displayName)
                            .font(CadenceType.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(WeeklySetProgress.formattedSets(row.sets))/\(setsPerMuscleGoal)")
                            .font(CadenceType.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        ProgressView(value: min(1, row.sets / Double(max(1, setsPerMuscleGoal))))
                            .tint(CadenceTheme.muscleFill(for: row.sets))
                            .frame(width: 72)
                    }
                    .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(row.displayName), \(WeeklySetProgress.formattedSets(row.sets)) of \(setsPerMuscleGoal) sets")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("home.muscleCoverage.compact")
    }
}
