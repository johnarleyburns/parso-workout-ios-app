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
                    Button {
                        routineEditor = .new
                    } label: {
                        Image(systemName: "plus")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("New")
                    .accessibilityIdentifier("find.newRoutine")
                }
            } else if findContent == .yogaRoutines {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        yogaEditor = .new
                    } label: {
                        Image(systemName: "plus")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .disabled(yogaCatalog == nil)
                    .accessibilityLabel("New")
                    .accessibilityIdentifier("find.newYogaRoutine")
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
                Button("Cancel") { dismiss() }
                    .accessibilityIdentifier("picker.cancel")
            }
        }
    }
}
