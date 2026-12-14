import Foundation
import CadenceCore

/// In-memory row while the routine builder edits a plan. Keeping it outside
/// the view file keeps the SwiftUI surface inside the 400-LOC guardrail.
struct CustomRoutineDraftItem: Identifiable {
    let id = UUID()
    var movement: String
    var sets: Int
    var reps: Int
    var note: String?
    var loadPercentage: Double?
    var distanceM: Double?
    var loadLb: Double?
    var loadLbFemale: Double?

    init(movement: String, sets: Int = 3, reps: Int = 8,
         note: String? = nil, loadPercentage: Double? = nil,
         distanceM: Double? = nil, loadLb: Double? = nil,
         loadLbFemale: Double? = nil) {
        self.movement = movement
        self.sets = sets
        self.reps = reps
        self.note = note
        self.loadPercentage = loadPercentage
        self.distanceM = distanceM
        self.loadLb = loadLb
        self.loadLbFemale = loadLbFemale
    }

    init(item: PlanItem) {
        self.init(movement: item.movement,
                  sets: max(1, item.targetSets ?? 3),
                  reps: max(1, item.reps ?? 8),
                  note: item.note,
                  loadPercentage: item.loadPercentage,
                  distanceM: item.distanceM,
                  loadLb: item.loadLb,
                  loadLbFemale: item.loadLbFemale)
    }
}
