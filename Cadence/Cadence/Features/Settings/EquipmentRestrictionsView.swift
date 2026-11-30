import SwiftUI
import UIKit
import CadenceCore
import CadenceWorkoutFeatures

/// Global equipment availability. Reachable from Settings and as a sheet from
/// Workout Plan, Workout, and Find. Exclusions persist; Reset restores every
/// catalog item.
struct EquipmentRestrictionsView: View {
    @Environment(AppSettings.self) private var settings
    var onDone: (() -> Void)? = nil

    @State private var query = ""

    private var items: [EquipmentCatalogItem] {
        let sorted = EquipmentCatalog.items.sorted {
            $0.label().localizedCaseInsensitiveCompare($1.label()) == .orderedAscending
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return sorted }
        return sorted.filter {
            $0.label().localizedCaseInsensitiveContains(trimmed)
                || $0.id.localizedCaseInsensitiveContains(trimmed)
        }
    }

    private var allowedCount: Int {
        EquipmentCatalog.allIDs.subtracting(settings.excludedEquipmentIDs).count
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Available equipment") {
                    Text("\(allowedCount) of \(EquipmentCatalog.allIDs.count)")
                        .monospacedDigit()
                        .accessibilityIdentifier("equipmentRestrictions.count")
                }
                Button {
                    settings.resetEquipmentRestrictions()
                } label: {
                    Label("Reset to all equipment", systemImage: "arrow.counterclockwise")
                }
                .accessibilityIdentifier("equipmentRestrictions.reset")
                .disabled(settings.excludedEquipmentIDs.isEmpty)
            } footer: {
                Text("Checked equipment is available when Cladiron suggests workouts, regenerates this workout, adds exercises, and searches Find. Uncheck anything you won't have — for example a hotel gym with dumbbells and a bench.")
            }

            Section("Equipment") {
                if items.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(items) { item in
                    Toggle(isOn: Binding(
                        get: { settings.isEquipmentAllowed(item.id) },
                        set: { settings.setEquipmentAllowed(item.id, $0) }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.label())
                            Text(item.id.replacingOccurrences(of: "_", with: " "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("equipmentRestrictions.item.\(item.id)")
                    .accessibilityLabel(item.label())
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Search equipment")
        .navigationTitle("Restrict Equipment")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                        .accessibilityIdentifier("equipmentRestrictions.done")
                }
            }
        }
        .accessibilityIdentifier("equipmentRestrictions.root")
    }
}

struct EquipmentRestrictionsToast: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "checklist")
            .font(.subheadline)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.quaternary))
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .padding(.horizontal, 16)
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("equipmentRestrictions.toast")
            .onAppear {
                UIAccessibility.post(notification: .announcement, argument: text)
            }
    }
}

private struct EquipmentRestrictionToastModifier: ViewModifier {
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isPresented {
                    EquipmentRestrictionsToast(text: String(localized: "equipment restrictions will apply for regenerating or adding exercises for this workout"))
                        .padding(.bottom, 24)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.3), value: isPresented)
            .task(id: isPresented) {
                guard isPresented else { return }
                try? await Task.sleep(for: .seconds(3.5))
                guard !Task.isCancelled else { return }
                isPresented = false
            }
    }
}

extension View {
    func equipmentRestrictionToast(isPresented: Binding<Bool>) -> some View {
        modifier(EquipmentRestrictionToastModifier(isPresented: isPresented))
    }
}
