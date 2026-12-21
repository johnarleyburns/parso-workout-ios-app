import SwiftUI
import CadenceCore
import CadenceFeatures

extension ExercisePickerView {
    /// Find's root has Settings; each section has a circular back control and
    /// the existing create/filter action for that content kind.
    @ToolbarContentBuilder
    var findToolbar: some ToolbarContent {
        if isFind {
            if findShowsLanding {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(
                        systemImage: "slider.horizontal.3",
                        label: "Settings",
                        accessibilityIdentifier: "find.settings") {
                            Haptics.selection()
                            findSettingsPresented = true
                        }
                }
            } else {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceToolbarIconButton(
                        systemImage: "chevron.left",
                        label: "Back",
                        accessibilityIdentifier: "find.section.back") {
                            returnToFindLanding()
                        }
                }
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
