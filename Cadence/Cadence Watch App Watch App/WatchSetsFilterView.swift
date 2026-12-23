import SwiftUI
import Foundation

/// Cladiron Watch v4 screen 032 — choose whose saved sets to show. Filtering
/// never changes the active lifter.
struct WatchSetsFilterView: View {
    @Binding var selection: String?
    let performers: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                filterRow(title: String(localized: "Everyone"),
                          selected: selection == nil,
                          identifier: "watchSetsFilter.everyone") {
                    selection = nil
                    dismiss()
                }
                ForEach(performers, id: \.self) { name in
                    filterRow(title: name,
                              selected: selection == name,
                              identifier: "watchSetsFilter.\(name)") {
                        selection = name
                        dismiss()
                    }
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSetsFilter.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Show sets")
    }

    private func filterRow(title: String, selected: Bool, identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            WatchTitleSubtitleCard(
                title: title,
                fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                showsChevron: !selected,
                showsCheck: selected,
                titleColor: selected ? WatchTone.accent : WatchTone.primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
