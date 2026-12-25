import SwiftUI

/// The two-way choices on every cardio start page (Steady state or Intervals,
/// Outdoors or Indoors). One view, so they always share height and color.
struct CardioSegmentedChoice<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: LocalizedStringKey
        var icon: String?
        let identifier: String
        var id: String { identifier }
    }

    let options: [Option]
    @Binding var selection: Value
    let identifier: String

    /// As tall as the goal pills below them, and enough for a title on two lines.
    static var height: CGFloat { 52 }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in segment(option) }
        }
        .padding(4)
        .background(CadenceTheme.card, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func segment(_ option: Option) -> some View {
        let selected = selection == option.value
        return Button {
            Haptics.selection()
            selection = option.value
        } label: {
            // The icon goes before the title has to wrap.
            ViewThatFits(in: .horizontal) {
                if let icon = option.icon {
                    Label(option.title, systemImage: icon).fixedSize()
                }
                Text(option.title).fixedSize()
                Text(option.title).multilineTextAlignment(.center)
            }
            .cadenceFont(.bodySemibold)
            .foregroundStyle(selected ? CadenceTheme.onAccent : CadenceTheme.textSecondary)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background { if selected { Capsule().fill(CadenceTheme.accent) } }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(option.identifier)
        .accessibilityLabel(Text(option.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
