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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @State private var expansion = RowExpansion<String>()
    @State private var infoPose: YogaPose?
    @State private var searchIndex = YogaPoseSearchIndex.empty
    @State private var indexLoaded = false

    var body: some View {
        NavigationStack {
            let poses = searchIndex.poses(matching: query)
            Group {
                if !indexLoaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .accessibilityIdentifier("yoga.posePicker.loading")
                } else if poses.isEmpty {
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
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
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
        .task(id: locale.identifier) {
            let catalog = catalog
            let localeID = locale.identifier
            let index = await Task.detached(priority: .userInitiated) {
                YogaPoseSearchIndex(catalog: catalog, localeIdentifier: localeID)
            }.value
            guard !Task.isCancelled else { return }
            searchIndex = index
            indexLoaded = true
        }
        .sheet(item: $infoPose) { pose in
            YogaPoseInfoView(pose: pose, locale: locale)
        }
        .accessibilityIdentifier("yoga.posePicker")
    }
}

