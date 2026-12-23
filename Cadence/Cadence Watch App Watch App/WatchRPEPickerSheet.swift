import SwiftUI
import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 017 — Effort picker. The user can switch between
/// RIR (reps in reserve) and RPE (rate of perceived exertion); each row shows
/// the correct meaning for its scale.
struct WatchRPEPickerSheet: View {
    @Binding var mode: WatchEffortMode
    @Binding var value: Double?
    @Environment(\.dismiss) private var dismiss

    private var selectedOption: Int? {
        value.map { Int($0.rounded()) }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        modePicker
                        choiceRow(title: Text("None"), subtitle: nil,
                                  isSelected: selectedOption == nil,
                                  identifier: "watchEffort.none") {
                            WatchHaptics.tap()
                            value = nil
                            dismiss()
                        }
                        ForEach(WatchRPESelection.options, id: \.self) { option in
                            choiceRow(title: Text(verbatim: WatchRPESelection.rowTitle(option, mode: mode)),
                                      subtitle: Text(verbatim: WatchRPESelection.rowSubtitle(option, mode: mode)),
                                      isSelected: selectedOption == option,
                                      identifier: "watchEffort.\(option)") {
                                WatchHaptics.tap()
                                var next = value
                                WatchRPESelection.apply(option, mode: mode, value: &next)
                                value = next
                                dismiss()
                            }
                            .id(option)
                        }
                        WatchBackButton { dismiss() }
                            .accessibilityIdentifier("watchEffort.dismiss")
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
                .background(WatchTone.canvas.ignoresSafeArea())
                .onAppear {
                    let target = selectedOption ?? 8
                    DispatchQueue.main.async {
                        proxy.scrollTo(target, anchor: .center)
                    }
                }
            }
            .watchScreenTitle("Effort")
        }
    }

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(WatchEffortMode.allCases) { option in
                let isSelected = mode == option
                Button {
                    WatchHaptics.tap()
                    var nextMode = mode
                    var nextValue = value
                    WatchRPESelection.switchMode(option, mode: &nextMode, value: &nextValue)
                    mode = nextMode
                    value = nextValue
                } label: {
                    Text(verbatim: option.displayName)
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(WatchMenuCardButtonStyle(
                    fill: isSelected ? WatchTone.accentSoft : WatchTone.surface,
                    foreground: isSelected ? WatchTone.accent : WatchTone.primary))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("watchEffort.mode.\(option.rawValue)")
            }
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
