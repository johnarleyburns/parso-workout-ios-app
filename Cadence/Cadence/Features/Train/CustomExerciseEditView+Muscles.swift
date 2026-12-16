import SwiftUI
import CadenceCore

extension CustomExerciseEditView {
    @ViewBuilder
    var primaryMusclesSection: some View {
        Section("Primary Muscles") {
            Text("The muscles this movement trains directly. Its sets count toward them.")
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            muscleGrid(selected: $selectedMuscleIDs)
        }
    }

    /// Region-grouped muscle chips shared by the primary and secondary pickers.
    @ViewBuilder
    func muscleGrid(selected: Binding<Set<String>>) -> some View {
        let grouped = Dictionary(grouping: MuscleGroup.canonicalOrder, by: \.region)
        ForEach(BodyRegion.allCases, id: \.self) { region in
            if let groups = grouped[region], !groups.isEmpty {
                Section(region.displayName) {
                    CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                        ForEach(MuscleGroup.sorted(groups)) { group in
                            let isSelected = selected.wrappedValue.contains(group.rawValue)
                            CadenceFilterPill(title: group.displayName,
                                              isSelected: isSelected) {
                                if isSelected {
                                    selected.wrappedValue.remove(group.rawValue)
                                } else {
                                    selected.wrappedValue.insert(group.rawValue)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private extension BodyRegion {
    var displayName: String {
        switch self {
        case .chest: String(localized: "Chest")
        case .back: String(localized: "Back")
        case .shoulders: String(localized: "Shoulders")
        case .arms: String(localized: "Arms")
        case .core: String(localized: "Core")
        case .legs: String(localized: "Legs")
        case .glutes: String(localized: "Glutes")
        case .fullBody: String(localized: "Full Body")
        }
    }
}
