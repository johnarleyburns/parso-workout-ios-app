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

    @Environment(WeekSurfacePresenter.self) private var weekSurface: WeekSurfacePresenter?
    @State private var mode: ProgressMuscleCoverageMode = .map
    @State private var selectedMuscle: MuscleGroup?
    @State private var fullListPresented = false
    @State private var goalsPresented = false
    @State private var strengthWeekPresented = false

    private func openStrengthWeek() {
        Haptics.selection()
        if let weekSurface {
            weekSurface.open(.strength)
        } else {
            strengthWeekPresented = true
        }
    }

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
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .firstTextBaseline) {
                Text("Muscle coverage")
                Spacer()
                Button("View all") {
                    openStrengthWeek()
                }
                .buttonStyle(.plain)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: 44)
                .accessibilityIdentifier("progress.thisWeek.strengthWeek")
                HStack(spacing: 4) {
                    if atTarget == targeted.count && !targeted.isEmpty {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(CadenceTheme.success)
                            .accessibilityHidden(true)
                    }
                    Text("\(atTarget) of \(targeted.count) at target")
                        .foregroundStyle(atTarget == targeted.count && !targeted.isEmpty
                                         ? CadenceTheme.success : CadenceTheme.textSecondary)
                }
            }
            .cadenceFont(.bodySemibold)

            Button("Set target…") { goalsPresented = true }
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityIdentifier("progress.thisWeek.setGoals")

            Text(consistencySummary)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)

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
                HStack(spacing: 4) {
                    Text("More…")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .accessibilityHidden(true)
                }
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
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
        .sheet(isPresented: $strengthWeekPresented) {
            StrengthView()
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
