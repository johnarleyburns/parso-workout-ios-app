import SwiftUI
import CadenceWorkoutFeatures

/// The one Partners screen: a row per known partner, checked when they are in
/// this workout, then Add Partner, then Done. Nothing else belongs here.
struct WatchPartnerList: View {
    let names: [String]
    let isInWorkout: (String) -> Bool
    let onToggle: (String) -> Void
    let onAdd: (String) -> Void
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(names, id: \.self) { name in
                    partnerRow(name)
                }
                // Opens the system text screen: type, scribble or speak the name.
                TextFieldLink(prompt: Text("Partner's name")) {
                    Label("Add Partner", systemImage: "plus")
                } onSubmit: { raw in
                    let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    WatchHaptics.tap()
                    onAdd(name)
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .accessibilityIdentifier("watchPartners.add")

                Button("Done") {
                    WatchHaptics.tap()
                    onDone()
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchPartners.done")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Partners", showsBack: false)
    }

    private func partnerRow(_ name: String) -> some View {
        let isIn = isInWorkout(name)
        return Button {
            WatchHaptics.tap()
            onToggle(name)
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: name)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: isIn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isIn ? WatchTone.accent : WatchTone.secondary)
            }
        }
        .buttonStyle(WatchMenuCardButtonStyle(
            fill: isIn ? WatchTone.accentSoft : WatchTone.surface,
            foreground: isIn ? WatchTone.accent : WatchTone.primary))
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(isIn ? "In this workout" : "Not in this workout"))
        .accessibilityAddTraits(isIn ? .isSelected : [])
        .accessibilityIdentifier("watchPartners.row.\(name)")
    }
}
