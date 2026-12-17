import SwiftUI
import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 017 — Effort picker. Each RPE row shows the
/// approximate repetitions left in reserve; `onSelect(nil)` clears the rating.
struct WatchRPEPickerSheet: View {
    let onSelect: (Int?) -> Void
    var selected: Int? = nil
    @Environment(\.dismiss) private var dismiss

    private static let noneID = "none"

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        choiceRow(title: Text("None"), subtitle: nil,
                                  isSelected: selected == nil,
                                  identifier: "watchEffort.none") {
                            onSelect(nil)
                            dismiss()
                        }
                        .id(Self.noneID)
                        ForEach(WatchRPESelection.options, id: \.self) { value in
                            choiceRow(title: Text("RPE \(value)"),
                                      subtitle: Text("\(max(0, 10 - value)) reps left"),
                                      isSelected: selected == value,
                                      identifier: "watchEffort.\(value)") {
                                onSelect(value)
                                dismiss()
                            }
                            .id(value)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
                .background(WatchTone.canvas.ignoresSafeArea())
                .onAppear {
                    let target: Int? = selected ?? 8
                    DispatchQueue.main.async {
                        proxy.scrollTo(target ?? Self.noneID, anchor: .center)
                    }
                }
            }
            .watchScreenTitle("Effort")
        }
    }

    private func choiceRow(title: Text, subtitle: Text?, isSelected: Bool,
                           identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    title
                        .foregroundStyle(isSelected ? WatchTone.accent : WatchTone.primary)
                    if let subtitle {
                        subtitle
                            .watchCaption()
                            .foregroundStyle(isSelected ? WatchTone.accent : WatchTone.secondary)
                    }
                }
                Spacer(minLength: 4)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(WatchTone.accent)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchMenuCardButtonStyle(fill: isSelected ? WatchTone.accentSoft : WatchTone.surface,
                                              foreground: isSelected ? WatchTone.accent : WatchTone.primary))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
