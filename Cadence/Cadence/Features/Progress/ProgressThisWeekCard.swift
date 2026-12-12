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
    let setsPerMuscleGoal: Int

    @State private var mode: ProgressMuscleCoverageMode = .map
    @State private var selectedMuscle: MuscleGroup?
    @State private var fullListPresented = false
    @State private var goalsPresented = false

    private var targeted: [HomeDashboardState.VolumeRow] {
        rows.filter(\.isTracked)
    }

    private var atTarget: Int {
        let goal = Double(max(1, setsPerMuscleGoal))
        return targeted.filter { $0.sets >= goal }.count
    }

    private var behind: [HomeDashboardState.VolumeRow] {
        let goal = Double(max(1, setsPerMuscleGoal))
        return targeted.filter { $0.sets < goal }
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
                    .font(CadenceType.bodySemibold)
                Spacer()
                Text("\(atTarget) of \(targeted.count) at target")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(CadenceTheme.positiveText)
            }

            Button("Set target…") { goalsPresented = true }
                .font(CadenceType.captionSemibold)
                .accessibilityIdentifier("progress.thisWeek.setGoals")

            Text(consistencySummary)
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)

            ProgressMuscleCoverageView(
                rows: rows,
                setsPerMuscleGoal: setsPerMuscleGoal,
                onSelect: { selectedMuscle = $0 },
                mode: $mode)

            if mode == .map, !behind.isEmpty {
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

            Button {
                fullListPresented = true
            } label: {
                Text("More…")
                    .font(CadenceType.bodySemibold)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("progress.thisWeek.more")

            CitationLink(citation: CitationRegistry.volumeDoseResponse, compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("progress.thisWeek")
        .sheet(isPresented: $goalsPresented) {
            NavigationStack { WeeklyGoalsView() }
        }
        .sheet(isPresented: $fullListPresented) {
            NavigationStack {
                MuscleCoverageFullListView(
                    rows: rows,
                    setsPerMuscleGoal: setsPerMuscleGoal,
                    muscleHistory: muscleHistory,
                    unit: unit)
            }
        }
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
