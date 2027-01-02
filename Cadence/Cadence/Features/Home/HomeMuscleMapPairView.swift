import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// iPad-only paired muscle coverage: front on the left and back on the right.
/// Phone Today keeps its narrower single-purpose surfaces; this view is only
/// inserted by the regular-width dashboard.
struct HomeMuscleMapPairView: View {
    let dashboard: HomeDashboardState
    var isLoading = false
    let muscleHistory: [HomeMuscleHistory]
    let unit: MeasurementUnitPreference
    var setsPerMuscleGoal: Int = 12

    @State private var frontPanel: MuscleMapPanel = .front
    @State private var backPanel: MuscleMapPanel = .back
    @State private var selectedMuscle: SelectedMuscle?

    private struct SelectedMuscle: Identifiable {
        let id = UUID()
        let group: MuscleGroup
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Muscle coverage")
                .font(CadenceType.bodySemibold)
            HStack(alignment: .top, spacing: CGFloat(LayoutMetrics.sectionSpacing)) {
                mapColumn(title: "Front", panel: .front, selection: $frontPanel)
                mapColumn(title: "Back", panel: .back, selection: $backPanel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("home.muscleMap.pair")
        .sheet(item: $selectedMuscle) { selection in
            let rows = dashboard.volume
            let cached = muscleHistory.first(where: { $0.group == selection.group })
            let sets = cached?.creditedSets
                ?? rows.first(where: { $0.group == selection.group })?.sets
                ?? 0
            HomeMuscleDetailSheet(
                history: HomeMuscleHistory(
                    group: selection.group,
                    displayName: cached?.displayName ?? selection.group.displayName,
                    creditedSets: sets,
                    exercises: cached?.exercises ?? []),
                unit: unit)
        }
    }

    private func mapColumn(title: LocalizedStringKey,
                           panel: MuscleMapPanel,
                           selection: Binding<MuscleMapPanel>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(CadenceType.bodySemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            HomeMuscleMapView(
                dashboard: dashboard,
                volumeRows: dashboard.volume,
                isLoading: isLoading,
                selectedPanel: selection,
                onSelect: { group in
                    selectedMuscle = SelectedMuscle(group: group)
                },
                lockedPanel: panel,
                setsPerMuscleGoal: setsPerMuscleGoal)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .cadenceCard()
        .accessibilityIdentifier("home.muscleMap.\(panel.rawValue)")
    }
}
