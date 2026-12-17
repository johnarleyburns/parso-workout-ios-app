import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 099 — choose available gear; cards replace the
/// wheel pickers so the current selection is visible at a glance.
struct WatchExerciseFilterSection: View {
    @Binding var filter: WatchExerciseFilter
    let entries: [ExerciseCatalogEntry]

    var body: some View {
        Section {
            ForEach(equipmentChoices, id: \.self) { choice in
                choiceButton(title: choice?.displayName ?? String(localized: "Any"),
                             selected: filter.equipment == choice,
                             identifier: "watchAddExercise.filter.equipment.\(choice?.rawValue ?? "any")") {
                    filter.equipment = choice
                }
            }
        } header: {
            Text("Equipment")
                .watchCaptionSemibold()
                .foregroundStyle(WatchTone.secondary)
                .textCase(nil)
        }
        Section {
            mechanicsButton(nil, title: String(localized: "Any"))
            mechanicsButton(.compound, title: String(localized: "Compound"))
            mechanicsButton(.isolation, title: String(localized: "Isolation"))
        } header: {
            Text("Type")
                .watchCaptionSemibold()
                .foregroundStyle(WatchTone.secondary)
                .textCase(nil)
        }
    }

    private var equipmentChoices: [Equipment?] {
        [nil] + filter.availableEquipment
    }

    private func mechanicsButton(_ choice: Mechanics?, title: String) -> some View {
        choiceButton(title: title, selected: filter.mechanics == choice,
                     identifier: "watchAddExercise.filter.type.\(choice?.rawValue ?? "any")") {
            filter.mechanics = choice
        }
    }

    private func choiceButton(title: String, selected: Bool, identifier: String,
                              action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            WatchTitleSubtitleCard(
                title: title,
                fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                showsCheck: selected,
                titleColor: selected ? WatchTone.accent : WatchTone.primary
)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
