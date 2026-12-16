import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Full cardio catalog reached by the compact launcher's More.. choice.
/// Weekly review remains exclusively in the Cardio tab. Every entry path uses
/// this same ordered activity list.
struct CardioTypePickerView: View {
    let onSelect: (WorkoutType) -> Void
    let onOther: (String, Bool, CardioTrainingMode, String) -> Void

    var body: some View {
        List {
            Section {
                ForEach(WorkoutType.selectableCardio) { type in
                    Button { onSelect(type) } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Image(systemName: type.symbol)
                                .frame(width: CadenceTheme.rowIconColumn)
                                .accessibilityHidden(true)
                            Text(type.displayName)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cardioType.\(type.rawValue)")
                }
                NavigationLink {
                    OtherCardioEntryView(onStart: onOther)
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: WorkoutType.other.symbol)
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        Text(WorkoutType.other.displayName)
                            .cadenceFont(.body)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
            }
        }
        .listStyle(.insetGrouped)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Cardio")
        .navigationBarTitleDisplayMode(.inline)
    }
}
