import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Where the workout happens and how far it goes, on the start page itself.
/// Outdoors with GPS is the default for a run, walk or ride.
struct CardioPlaceAndGoalView: View {
    let type: CardioType
    let mode: CardioTrainingMode
    @Binding var indoors: Bool
    @Binding var goalMeters: Double?

    @Environment(AppSettings.self) private var settings
    @State private var showingCustom = false

    /// Distance is measured by GPS, and intervals already say when to stop.
    private var offersGoal: Bool { !indoors && mode == .steady }
    private var unit: DistanceUnitPreference { settings.distanceUnit }
    private var presets: [CardioGoalPreset] { CardioGoalPreset.all(for: type, unit: unit) }
    private var customGoal: Double? {
        goalMeters.flatMap { goal in presets.contains { abs($0.meters - goal) < 1 } ? nil : goal }
    }

    var body: some View {
        if type.usesGPS {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                CardioSegmentedChoice(
                    options: [.init(value: false, title: "Outdoors (GPS)", icon: "location.fill",
                                    identifier: "goal.outdoors"),
                              .init(value: true, title: "Indoors", icon: "house.fill", identifier: "goal.indoors")],
                    selection: $indoors, identifier: "goal.indoorsOutdoors")
                if offersGoal { goals }
            }
            .sheet(isPresented: $showingCustom) {
                CardioGoalPickerView(type: type, selectedGoalMeters: $goalMeters,
                                     startsWithCustom: true, onClose: { showingCustom = false })
            }
        } else if type == .swim, mode == .steady {
            SwimLapGoalRow()
        }
    }

    private var goals: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text("Goal")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            // Every goal is visible at once; nothing hides off the edge.
            CadenceFlowLayout(spacing: CadenceTheme.cardContentGap) {
                goal(Text("None"), selected: goalMeters == nil, id: "none") { goalMeters = nil }
                ForEach(presets) { preset in
                    goal(Text(verbatim: preset.title), selected: goalMeters.map { abs($0 - preset.meters) < 1 } ?? false,
                         id: "\(Int(preset.meters))") { goalMeters = preset.meters }
                }
                goal(customGoal.map { Text(verbatim: DistanceFormat.distance($0, unit: unit)) } ?? Text("Custom"),
                     selected: customGoal != nil, id: "custom") { showingCustom = true }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cardioStart.goal")
    }

    private func goal(_ title: Text, selected: Bool, id: String, choose: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            choose()
        } label: {
            title
                .cadenceFont(.bodySemibold)
                .foregroundStyle(selected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                .padding(.horizontal, 20)
                .frame(minHeight: 52)
                .background(selected ? CadenceTheme.accent : CadenceTheme.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cardioGoal.chip.\(id)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
