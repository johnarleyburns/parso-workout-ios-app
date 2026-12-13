import SwiftUI
import CadenceCore

extension CustomExerciseEditView {
    @ViewBuilder
    var primaryMusclesSection: some View {
        Section("Primary Muscles") {
            Text("The muscles this movement trains directly. Its sets count toward them.")
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
            muscleGrid(selected: $selectedMuscleIDs)
        }
    }

    /// Region-grouped muscle pills shared by the primary and secondary pickers.
    @ViewBuilder
    func muscleGrid(selected: Binding<Set<String>>) -> some View {
        let grouped = Dictionary(grouping: MuscleGroup.canonicalOrder, by: \.region)
        ForEach(BodyRegion.allCases, id: \.self) { region in
            if let groups = grouped[region], !groups.isEmpty {
                Section(region.displayName) {
                    FlowLayout(spacing: 6) {
                        ForEach(MuscleGroup.sorted(groups)) { group in
                            let isSelected = selected.wrappedValue.contains(group.rawValue)
                            Button {
                                if isSelected {
                                    selected.wrappedValue.remove(group.rawValue)
                                } else {
                                    selected.wrappedValue.insert(group.rawValue)
                                }
                            } label: {
                                Text(group.displayName)
                            }
                            .buttonStyle(CadenceFilterPillStyle(isSelected: isSelected))
                        }
                    }
                }
            }
        }
    }
}

private struct CadenceFilterPillStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CadenceType.bodyMedium)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12),
                        in: Capsule())
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .opacity(configuration.isPressed ? 0.7 : 1)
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
