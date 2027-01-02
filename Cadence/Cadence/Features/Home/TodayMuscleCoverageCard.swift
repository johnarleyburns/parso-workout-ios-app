import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Compact phone Today card. The viewable part is the same front/back map used
/// by Progress; the full inspectable anatomy opens from View all.
struct TodayMuscleCoverageCard: View {
    let rows: [HomeDashboardState.VolumeRow]
    let coverage: HomeDashboardState.MuscleCoverage
    let setsPerMuscleGoal: Int
    let onViewAll: () -> Void

    @State private var frontPanel: MuscleMapPanel = .front
    @State private var backPanel: MuscleMapPanel = .back

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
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
                .foregroundStyle(CadenceTheme.textSecondary)

            HStack(alignment: .top, spacing: 10) {
                mapColumn(title: "Front", panel: .front, selection: $frontPanel)
                mapColumn(title: "Back", panel: .back, selection: $backPanel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("home.muscleCoverage.compact")
    }

    private func mapColumn(title: LocalizedStringKey,
                           panel: MuscleMapPanel,
                           selection: Binding<MuscleMapPanel>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            HomeMuscleMapView(
                rows: rows,
                selectedPanel: selection,
                onSelect: { _ in onViewAll() },
                lockedPanel: panel,
                displayHeight: 148,
                setsPerMuscleGoal: setsPerMuscleGoal,
                showsLegend: false)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
