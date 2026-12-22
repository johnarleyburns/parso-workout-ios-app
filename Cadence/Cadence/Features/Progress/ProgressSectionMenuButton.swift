import SwiftUI
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Progress sections used to be a horizontal chip scroller. They now live
/// in the trailing overflow menu, in the same order, with the current section
/// checked.
struct ProgressSectionMenuButton: View {
    @Binding var selection: ProgressQuestionSelection
    var marksSelection = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Menu {
            ForEach(ProgressSectionMenu.items(for: marksSelection ? selection : nil)) { item in
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
                        selection.select(item.question)
                    }
                } label: {
                    if item.isSelected {
                        Label(item.title, systemImage: "checkmark")
                    } else {
                        Text(item.title)
                    }
                }
                .accessibilityIdentifier(item.accessibilityIdentifier)
                .accessibilityAddTraits(item.isSelected ? .isSelected : [])
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .cadenceStableMenu()
        .accessibilityIdentifier("progress.sectionMenu")
        .accessibilityLabel("Progress section")
    }
}
