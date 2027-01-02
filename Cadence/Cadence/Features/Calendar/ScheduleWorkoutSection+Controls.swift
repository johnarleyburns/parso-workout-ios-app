import SwiftUI

extension ScheduleWorkoutSection {
    func durationPill(title: LocalizedStringKey, selected: Bool,
                              identifier: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if selected {
                    Image(systemName: "checkmark")
                        .cadenceFont(.captionSemibold)
                }
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? CadenceTheme.accentText : CadenceTheme.textPrimary)
            .padding(.horizontal, CadenceTheme.chipHorizontalInset)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(selected ? CadenceTheme.accent.opacity(0.16) : CadenceTheme.raisedSurface,
                        in: Capsule())
            .overlay {
                Capsule().strokeBorder(selected ? CadenceTheme.accent : CadenceTheme.separator,
                                       lineWidth: 1)
            }
            .frame(minHeight: CadenceTheme.chipTapHeight)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    func checkboxButton(label: String, isOn: Bool, disabled: Bool,
                                identifier: String,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(isOn ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                Text(label)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                   alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(isOn ? LocalizedStringKey("Checked")
                                      : LocalizedStringKey("Unchecked")))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

}
