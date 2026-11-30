import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    var searchLoadKey: String {
        let stamp = newestExercise.first?.updatedAt.timeIntervalSince1970 ?? 0
        return "\(stamp)|\(settings.excludedEquipmentIDs.sorted().joined(separator: ","))"
    }

    func handleSelectedGroupChange(_ old: MuscleGroup?, _ new: MuscleGroup?) {
        refreshSearchResults()
        guard !isFind else { return }
        // Group is the primary filter only by muscle group; in the equipment-first
        // flow it narrows, so the selected equipment must be preserved.
        if ExerciseBrowseFilterPolicy.resetsEquipmentOnGroupChange(
            mode: browseMode == .byMuscleGroup ? .byMuscleGroup : .byEquipment) {
            selectedEquipment = nil
        }
    }

    func handleSelectedTabChange(_ old: PickerTab, _ new: PickerTab) {
        guard !isFind else { return }
        if new == .browse { selectedEquipment = nil; selectedGroup = nil }
        if new != .browse { selectedGroup = nil; selectedEquipment = nil }
    }

    func handleBrowseModeChange(_ old: BrowseMode, _ new: BrowseMode) {
        if !isFind { selectedEquipment = nil; selectedGroup = nil }
    }

    @ViewBuilder
    var groupedResultsSection: some View {
        // Precomputed with the catalog; it used to be regrouped
        // and re-sorted on every redraw.
        ForEach(catalog.categorySections) { section in
            Section(section.category.displayName) {
                ForEach(section.entries) { (entry: ExerciseCatalogEntry) in
                    exerciseRow(entry)
                }
            }
        }
    }

    @ViewBuilder
    var filteredResultsSection: some View {
        Section(sectionTitle) {
            ForEach(filtered) { (entry: ExerciseCatalogEntry) in
                exerciseRow(entry)
            }
        }
    }

    var equipmentRestrictionsSheet: some View {
        NavigationStack {
            EquipmentRestrictionsView(onDone: {
                equipmentRestrictionsPresented = false
                equipmentRestrictionToast = true
            })
        }
    }
}
