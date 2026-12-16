import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    private static let activeScheduledOccurrenceKey = "watch.activeScheduledOccurrence"

    /// Persisted provenance for the active Watch cardio session started from
    /// a scheduled occurrence. UserDefaults keeps it across relaunch and
    /// inactivity auto-finish without adding persisted schema to the Watch.
    var activeScheduledOccurrence: WatchScheduledOccurrenceProvenance? {
        get {
            UserDefaults.standard.data(forKey: Self.activeScheduledOccurrenceKey)
                .flatMap(WatchScheduledOccurrenceProvenance.decode)
        }
        set {
            if let newValue, let data = newValue.encoded() {
                UserDefaults.standard.set(data, forKey: Self.activeScheduledOccurrenceKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.activeScheduledOccurrenceKey)
            }
        }
    }

    func setActiveScheduledOccurrence(_ provenance: WatchScheduledOccurrenceProvenance?) {
        activeScheduledOccurrence = provenance
    }
}
