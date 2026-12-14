import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Progress → This week's two modes. Map shows front and back side by side in
/// the same space; List is the complete targeted-muscle list.
struct ProgressMuscleCoverageView: View {
    let rows: [HomeDashboardState.VolumeRow]
    let setsPerMuscleGoal: Int
    let onSelect: (MuscleGroup) -> Void
    @Binding var mode: ProgressMuscleCoverageMode

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            tabs
            switch mode {
            case .map:
                HStack(alignment: .top, spacing: 8) {
                    HomeMuscleMapView(
                        rows: rows,
                        selectedPanel: .constant(.front),
                        onSelect: onSelect,
                        lockedPanel: .front,
                        displayHeight: 180,
                        setsPerMuscleGoal: setsPerMuscleGoal,
                        showsLegend: false)
                        .frame(maxWidth: .infinity)
                    HomeMuscleMapView(
                        rows: rows,
                        selectedPanel: .constant(.back),
                        onSelect: onSelect,
                        lockedPanel: .back,
                        displayHeight: 180,
                        setsPerMuscleGoal: setsPerMuscleGoal,
                        showsLegend: false)
                        .frame(maxWidth: .infinity)
                }
                MuscleMapLegend()
            case .list:
                HomeMuscleMapView(
                    rows: rows,
                    selectedPanel: .constant(.list),
                    onSelect: onSelect,
                    lockedPanel: .list,
                    displayHeight: 320,
                    setsPerMuscleGoal: setsPerMuscleGoal)
            }
        }
        .accessibilityIdentifier("progress.thisWeek.coverage")
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(ProgressMuscleCoverageMode.allCases) { item in
                Button {
                    mode = item
                } label: {
                    Text(item.displayName)
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(mode == item ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if mode == item {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(.background)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("progress.thisWeek.mode.\(item.rawValue)")
            }
        }
        .padding(2)
        .background(.background.secondary,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// The full, scrollable list behind Progress → This week → More….
struct MuscleCoverageFullListView: View {
    let rows: [HomeDashboardState.VolumeRow]
    let setsPerMuscleGoal: Int
    let muscleHistory: [HomeMuscleHistory]
    let unit: MeasurementUnitPreference

    @Environment(\.dismiss) private var dismiss
    @State private var selectedMuscle: MuscleGroup?

    var body: some View {
        ScrollView {
            HomeMuscleMapView(
                rows: rows,
                selectedPanel: .constant(.list),
                onSelect: { selectedMuscle = $0 },
                lockedPanel: .list,
                displayHeight: 320,
                setsPerMuscleGoal: setsPerMuscleGoal)
                .padding()
        }
        .navigationTitle("Muscle coverage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                    .accessibilityIdentifier("progress.muscleCoverage.done")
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
        .accessibilityIdentifier("progress.muscleCoverage.fullList")
    }
}
