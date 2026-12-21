import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// This week (SPEC §4.2): the existing three weekly rings with a three-line
/// legend, the existing front/back muscle-coverage map with its colour scale,
/// and a Muscle balance row into Progress › Muscles.
struct ThisWeekDetailView: View {
    let week: RedesignWeekDisplay
    let dashboard: HomeDashboardState
    let muscleHistory: [HomeMuscleHistory]
    let isLoading: Bool
    let unit: MeasurementUnitPreference
    let setsPerMuscleGoal: Int
    let onOpenMuscleBalance: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedMuscle: MuscleGroup?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                ringsCard
                VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                    CadenceSectionLabel("Muscle coverage")
                    coverageCard
                    MuscleMapLegend()
                }
                .accessibilityIdentifier("week.muscleCoverage")
                CadenceRow(title: "Muscle balance",
                           value: week.muscleBalanceText,
                           showsChevron: true,
                           action: onOpenMuscleBalance)
                    .accessibilityIdentifier("week.muscleBalance")
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationTitle("This week")
        .navigationBarTitleDisplayMode(.large)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceCircleButton(systemImage: "chevron.left",
                                    label: "Back",
                                    accessibilityIdentifier: "week.back") {
                    dismiss()
                }
            }
        }
        .sheet(item: $selectedMuscle) { group in
            let cached = muscleHistory.first(where: { $0.group == group })
            let row = dashboard.volume.first(where: { $0.group == group })
            HomeMuscleDetailSheet(
                history: HomeMuscleHistory(
                    group: group,
                    displayName: cached?.displayName ?? group.displayName,
                    creditedSets: cached?.creditedSets ?? row?.sets ?? 0,
                    exercises: cached?.exercises ?? []),
                unit: unit)
        }
        .accessibilityIdentifier("week.screen")
    }

    private var ringsCard: some View {
        HStack(alignment: .center, spacing: CadenceTheme.cardInset) {
            WeeklyIntentRingsCard(display: week.display,
                                  tabSelection: .constant(.home),
                                  compact: true)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(week.legendRows) { row in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "circle.fill")
                            .cadenceFont(.caption)
                            .foregroundStyle(tint(for: row.kind))
                            .accessibilityHidden(true)
                        Text(title(for: row.kind))
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        Text(verbatim: row.value)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("week.ring.\(row.kind.rawValue)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week.rings")
    }

    private var coverageCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                HomeMuscleMapView(
                    rows: dashboard.volume,
                    isLoading: isLoading,
                    selectedPanel: .constant(.front),
                    onSelect: { selectedMuscle = $0 },
                    lockedPanel: .front,
                    displayHeight: 220,
                    setsPerMuscleGoal: setsPerMuscleGoal,
                    showsLegend: false)
                    .frame(maxWidth: .infinity)
                HomeMuscleMapView(
                    rows: dashboard.volume,
                    isLoading: isLoading,
                    selectedPanel: .constant(.back),
                    onSelect: { selectedMuscle = $0 },
                    lockedPanel: .back,
                    displayHeight: 220,
                    setsPerMuscleGoal: setsPerMuscleGoal,
                    showsLegend: false)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("week.muscleMap")
    }

    private func title(for kind: ThisWeekLegendKind) -> LocalizedStringKey {
        switch kind {
        case .strength: return "Strength"
        case .cardio: return "Cardio"
        case .yoga: return "Yoga"
        }
    }

    private func tint(for kind: ThisWeekLegendKind) -> Color {
        switch kind {
        case .strength: return CadenceTheme.strength
        case .cardio: return CadenceTheme.cardio
        case .yoga: return CadenceTheme.yoga
        }
    }
}
