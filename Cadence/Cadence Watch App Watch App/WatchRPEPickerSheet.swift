import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// RPE choices presented from More; `onSelect(nil)` clears the rating.
struct WatchRPEPickerSheet: View {
    let onSelect: (Int?) -> Void
    var selected: Int? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                choiceRow(title: Text("None"), isSelected: selected == nil, identifier: "watchEffort.none") {
                    onSelect(nil)
                    dismiss()
                }
                ForEach(WatchRPESelection.options, id: \.self) { value in
                    choiceRow(title: Text("RPE \(value)"), isSelected: selected == value,
                              identifier: "watchEffort.\(value)") {
                        onSelect(value)
                        dismiss()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(WatchTone.canvas.ignoresSafeArea())
            .navigationTitle("RPE")
        }
    }

    private func choiceRow(title: Text, isSelected: Bool, identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                title
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? WatchTone.accent : WatchTone.primary)
                Spacer(minLength: 4)
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.bold)
                        .foregroundStyle(WatchTone.accent)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchMenuCardButtonStyle(fill: isSelected ? WatchTone.accentSoft : WatchTone.surface,
                                              foreground: isSelected ? WatchTone.accent : WatchTone.primary))
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
