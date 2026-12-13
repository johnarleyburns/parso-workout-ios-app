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
            List(poses) { pose in
                Button {
                    onPick(pose)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pose.text(for: locale.identifier).name)
                                .font(CadenceType.bodySemibold)
                            HStack(spacing: 6) {
                                if !pose.sanskritName.isEmpty {
                                    Text(pose.sanskritName).italic()
                                }
                                if !pose.category.isEmpty {
                                    Text(pose.category.capitalized)
                                }
                                Text("Hold: \(pose.defaultHoldSeconds) sec")
                            }
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("yoga.pose.pick.\(pose.id)")
            }
            .navigationTitle("Choose an asana")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search asanas")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("yoga.posePicker.cancel")
                }
            }
        }
        .accessibilityIdentifier("yoga.posePicker")
    }
}

