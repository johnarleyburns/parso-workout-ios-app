import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Searchable pose chooser for the builder. All poses come from the bundled
/// fydb++ catalog, so a saved routine always references a known stable ID.
struct YogaPosePickerView: View {
    let catalog: YogaCatalog
    let onPick: (YogaPose) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var query = ""
    @State private var expansion = RowExpansion<String>()
    @State private var infoPose: YogaPose?

    private var poses: [YogaPose] {
        let all = catalog.poses.values.filter { pose in
            let name = pose.text(for: locale.identifier).name
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return true }
            return name.localizedCaseInsensitiveContains(trimmed)
                || pose.englishName.localizedCaseInsensitiveContains(trimmed)
                || pose.sanskritName.localizedCaseInsensitiveContains(trimmed)
                || pose.category.localizedCaseInsensitiveContains(trimmed)
        }
        return all.sorted {
            $0.text(for: locale.identifier).name
                .localizedStandardCompare($1.text(for: locale.identifier).name) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if poses.isEmpty {
                    ContentUnavailableView("No asanas yet", systemImage: "figure.yoga")
                } else {
                    List(poses) { pose in
                        YogaPoseBrowserRow(
                            pose: pose,
                            text: pose.text(for: locale.identifier),
                            isExpanded: expansion.isExpanded(pose.id),
                            identifierPrefix: "yoga.pose.pick",
                            onSelect: {
                                onPick(pose)
                                dismiss()
                            },
                            onToggle: {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    expansion.toggle(pose.id)
                                }
                            },
                            onInfo: { infoPose = pose })
                    }
                    .scrollContentBackground(.hidden)
                    .background(CadenceTheme.groupedSurface.ignoresSafeArea())
                }
            }
            .navigationTitle("Choose an asana")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search asanas")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("yoga.posePicker.cancel")
                }
            }
        }
        .sheet(item: $infoPose) { pose in
            YogaPoseInfoView(pose: pose, locale: locale)
        }
        .accessibilityIdentifier("yoga.posePicker")
    }
}

