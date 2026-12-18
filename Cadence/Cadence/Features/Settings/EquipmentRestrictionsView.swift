import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Global equipment availability. Reachable from Settings and as a sheet from
/// Workout Plan, Workout, and Find. Exclusions persist; Reset restores every
/// catalog item.
struct EquipmentRestrictionsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var onDone: (() -> Void)? = nil

    @State private var query = ""
    @State private var infoItem: EquipmentCatalogItem?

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

    private var columnCount: Int {
        AdaptiveGridLayout.columnCount(isRegularWidth: horizontalSizeClass == .regular,
                                       isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Available equipment") {
                    Text("\(allowedCount) of \(EquipmentCatalog.allIDs.count)")
                        .cadenceFont(.bodySemibold)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityIdentifier("equipmentRestrictions.count")
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
            } footer: {
                Text("Checked equipment is available when Cladiron suggests workouts, regenerates this workout, adds exercises, and searches Find. Uncheck anything you won't have — for example a hotel gym with dumbbells and a bench.")
            }

            Section("Equipment") {
                if items.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                equipmentRows(items)
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Search equipment")
        .navigationTitle("Restrict Equipment")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        settings.resetEquipmentRestrictions()
                    } label: {
                        Label("Reset to all equipment", systemImage: "arrow.counterclockwise")
                    }
                    .disabled(settings.excludedEquipmentIDs.isEmpty)
                    .accessibilityIdentifier("equipmentRestrictions.reset")

                    Button {
                        settings.clearEquipmentRestrictions()
                    } label: {
                        Label("Clear all equipment", systemImage: "xmark.circle")
                    }
                    .disabled(settings.excludedEquipmentIDs.count == EquipmentCatalog.allIDs.count)
                    .accessibilityIdentifier("equipmentRestrictions.clearAll")
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                }
                .cadenceStableMenu()
                .accessibilityLabel(Text("Equipment"))
            }
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { onDone() }
                        .accessibilityIdentifier("equipmentRestrictions.done")
                }
            }
        }
        .accessibilityIdentifier("equipmentRestrictions.root")
        .sheet(item: $infoItem) { item in
            EquipmentRestrictionInfoSheet(item: item)
        }
    }

    @ViewBuilder
    private func equipmentRows(_ items: [EquipmentCatalogItem]) -> some View {
        if columnCount > 1 {
            ForEach(Array(AdaptiveGridLayout.rows(items, columns: columnCount).enumerated()),
                    id: \.offset) { _, pair in
                HStack(alignment: .top, spacing: 16) {
                    if pair.count == 2 {
                        equipmentRow(pair[0])
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        equipmentRow(pair[1])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let only = pair.first {
                        equipmentRow(only)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
            }
        } else {
            ForEach(items) { item in
                equipmentRow(item)
            }
        }
    }

    private func equipmentRow(_ item: EquipmentCatalogItem) -> some View {
        HStack(spacing: 8) {
            Toggle(isOn: Binding(
                get: { settings.isEquipmentAllowed(item.id) },
                set: { settings.setEquipmentAllowed(item.id, $0) }
            )) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(item.label())
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(equipmentCountText(item))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .accessibilityIdentifier("equipmentRestrictions.item.\(item.id)")
            .accessibilityLabel(item.label())
            .accessibilityValue(settings.isEquipmentAllowed(item.id)
                                ? String(localized: "On")
                                : String(localized: "Off"))
            Button { infoItem = item } label: {
                Image(systemName: "info.circle")
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("equipmentRestrictions.info.\(item.id)")
            .accessibilityLabel(Text("About \(item.label())"))
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }

    private func equipmentCountText(_ item: EquipmentCatalogItem) -> String {
        let count = EquipmentCatalog.exerciseCount(for: item.id)
        return count == 1 ? String(localized: "1 exercise") : String(localized: "\(count) exercises")
    }
}

struct EquipmentRestrictionInfoSheet: View {
    let item: EquipmentCatalogItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]
    @State private var detailExercise: Exercise?

    private var exercises: [Exercise] {
        allExercises
            .filter { $0.requiredSetup.contains(item.id) }
            .sorted {
                $0.name.localizedExerciseName.localizedCaseInsensitiveCompare(
                    $1.name.localizedExerciseName) == .orderedAscending
            }
    }

    private var columnCount: Int {
        AdaptiveGridLayout.columnCount(isRegularWidth: horizontalSizeClass == .regular,
                                       isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
    }

    @ViewBuilder
    private func exerciseRows(_ exercises: [Exercise]) -> some View {
        if columnCount > 1 {
            ForEach(Array(AdaptiveGridLayout.rows(exercises, columns: columnCount).enumerated()),
                    id: \.offset) { _, pair in
                HStack(alignment: .top, spacing: 16) {
                    if pair.count == 2 {
                        exerciseRow(pair[0])
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        exerciseRow(pair[1])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let only = pair.first {
                        exerciseRow(only)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
            }
        } else {
            ForEach(exercises) { exercise in
                exerciseRow(exercise)
            }
        }
    }

    private func exerciseRow(_ exercise: Exercise) -> some View {
        HStack(spacing: 8) {
            Text(exercise.name.localizedExerciseName)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 8)
            Button { detailExercise = exercise } label: {
                Image(systemName: "info.circle")
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("How to do \(exercise.name.localizedExerciseName)"))
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Exercises in the catalog using \(item.label())")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if exercises.isEmpty {
                    Section {
                        ContentUnavailableView("No exercises use this equipment", systemImage: "checklist")
                    }
                } else {
                    Section {
                        exerciseRows(exercises)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(item.label())
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceToolbarIconButton(
                        systemImage: "chevron.backward",
                        label: "Back",
                        accessibilityIdentifier: "equipmentRestrictions.infoBack") {
                            dismiss()
                        }
                }
            }
            .sheet(item: $detailExercise) { exercise in
                NavigationStack {
                    ExerciseDetailView(exercise: exercise)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { detailExercise = nil }
                            }
                        }
                }
            }
        }
        .accessibilityIdentifier("equipmentRestrictions.info")
    }
}

struct EquipmentRestrictionsToast: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "checklist")
            .cadenceFont(.body)
            .foregroundStyle(CadenceTheme.textPrimary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(CadenceTheme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(CadenceTheme.separator))
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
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
