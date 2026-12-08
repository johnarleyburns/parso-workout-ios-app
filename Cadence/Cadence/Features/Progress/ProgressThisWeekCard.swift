import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The Progress tab's "this week" answer: muscle coverage, the three biggest
/// volume gaps against experience-scaled landmarks, and consistency. The full
/// anatomy is inspectable here, not buried under a question-picker chip.
struct ProgressThisWeekCard: View {
    let rows: [HomeDashboardState.VolumeRow]
    let experience: ExperienceLevel
    let consistencySummary: String
    let muscleHistory: [HomeMuscleHistory]
    let unit: MeasurementUnitPreference

    @State private var panel: MuscleMapPanel = .front
    @State private var selectedMuscle: MuscleGroup?

    private var targeted: [HomeDashboardState.VolumeRow] {
        rows.filter { $0.isTracked && $0.group.isTargetedByDefault }
    }

    private var atTarget: Int {
        targeted.filter { $0.sets >= WeeklySetProgress.productive }.count
    }

    private var behind: [HomeDashboardState.VolumeRow] {
        targeted.filter { $0.sets < WeeklySetProgress.productive }
            .sorted {
                if $0.sets != $1.sets { return $0.sets < $1.sets }
                return MuscleGroup.canonicalIndex($0.group) < MuscleGroup.canonicalIndex($1.group)
            }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week")
                    .font(.headline)
                Spacer()
                Text("\(atTarget) of \(targeted.count) at target")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CadenceTheme.positive)
            }

            Text(consistencySummary)
                .font(.caption)
                .foregroundStyle(.secondary)

            HomeMuscleMapView(rows: rows,
                              selectedPanel: $panel,
                              onSelect: { selectedMuscle = $0 },
                              displayHeight: 190)

            if !behind.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(behind) { row in
                        let bands = VolumeLandmarks.bands(for: row.group, experience: experience)
                        VolumeLandmarkBar(group: row.group,
                                          sets: row.sets,
                                          bands: bands,
                                          zone: VolumeLandmarks.zone(sets: row.sets,
                                                                     for: row.group,
                                                                     experience: experience))
                    }
                }
            }

            CitationLink(citation: CitationRegistry.volumeDoseResponse, compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("progress.thisWeek")
        .sheet(item: $selectedMuscle) { group in
            let cached = muscleHistory.first(where: { $0.group == group })
            let row = rows.first(where: { $0.group == group })
            HomeMuscleDetailSheet(
                history: HomeMuscleHistory(
                    group: group,
                    displayName: cached?.displayName ?? group.displayName,
                    creditedSets: cached?.creditedSets ?? row?.sets ?? 0,
                    exercises: cached?.exercises ?? []),
                unit: unit)
        }
    }
}
