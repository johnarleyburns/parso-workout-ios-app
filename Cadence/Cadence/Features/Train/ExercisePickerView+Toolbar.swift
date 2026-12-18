import SwiftUI
import CadenceCore
import CadenceFeatures

extension ExercisePickerView {
    /// Find switches the trailing control with the selected content kind:
    /// strength and Yoga routines create a new routine, exercises keep the
    /// filter menu, and poses have no trailing action.
    @ToolbarContentBuilder
    var findToolbar: some ToolbarContent {
        if isFind {
            if findContent == .strengthRoutines {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(
                        systemImage: "plus",
                        label: "New Strength Routine",
                        accessibilityIdentifier: "find.newRoutine") {
                            routineEditor = .new
                        }
                }
            } else if findContent == .yogaRoutines {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(
                        systemImage: "plus",
                        label: "New Yoga Routine",
                        isEnabled: yogaCatalog != nil,
                        accessibilityIdentifier: "find.newYogaRoutine") {
                            yogaEditor = .new
                        }
                }
            } else if findContent == .exercises {
                ToolbarItem(placement: .topBarTrailing) {
                    filterMenu
                }
            }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                filterMenu
            }
            ToolbarItem(placement: .cancellationAction) {
                CadenceToolbarIconButton(
                    systemImage: "xmark",
                    label: "Cancel",
                    accessibilityIdentifier: "picker.cancel") {
                        dismiss()
                    }
            }
        }
    }
}
