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
                HStack(spacing: 0) {
                    place("Outdoors (GPS)", icon: "location.fill", isIndoors: false, id: "goal.outdoors")
                    place("Indoors", icon: "house.fill", isIndoors: true, id: "goal.indoors")
                }
                .padding(4)
                .background(CadenceTheme.card, in: Capsule())
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("goal.indoorsOutdoors")
                if offersGoal { goals }
            }
            .sheet(isPresented: $showingCustom) {
                CardioGoalPickerView(type: type, selectedGoalMeters: $goalMeters,
                                     startsWithCustom: true, onClose: { showingCustom = false })
            }
        }
    }

    private func place(_ title: LocalizedStringKey, icon: String, isIndoors: Bool, id: String) -> some View {
        let selected = indoors == isIndoors
        return Button {
            Haptics.selection()
            indoors = isIndoors
        } label: {
            Label(title, systemImage: icon)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(selected ? CadenceTheme.onAccent : CadenceTheme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.chipHeight)
                .background { if selected { Capsule().fill(CadenceTheme.cardio) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var goals: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text("Goal")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    goal(Text("None"), selected: goalMeters == nil, id: "none") { goalMeters = nil }
                    ForEach(presets) { preset in
                        goal(Text(verbatim: preset.title), selected: goalMeters.map { abs($0 - preset.meters) < 1 } ?? false,
                             id: "\(Int(preset.meters))") { goalMeters = preset.meters }
                    }
                    goal(customGoal.map { Text(verbatim: DistanceFormat.distance($0, unit: unit)) } ?? Text("Custom"),
                         selected: customGoal != nil, id: "custom") { showingCustom = true }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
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
                .padding(.horizontal, 16)
                .frame(minHeight: CadenceTheme.hitTarget)
                .background(selected ? CadenceTheme.cardio : CadenceTheme.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cardioGoal.chip.\(id)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
