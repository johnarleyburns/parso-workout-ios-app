import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

extension ExercisePickerView {
    var searchLoadKey: String {
        let stamp = newestExercise.first?.updatedAt.timeIntervalSince1970 ?? 0
        return "\(stamp)|\(settings.excludedEquipmentIDs.sorted().joined(separator: ","))"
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
