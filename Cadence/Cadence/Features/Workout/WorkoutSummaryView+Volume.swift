import SwiftUI
import CadenceCore
import CadencePhoneFeatures

extension WorkoutSummaryView {
    var summaryVolumePerformers: [VolumeSummaryPerformer] {
        let values = data.volumeByPerformer.isEmpty ? ["Me": data.volume] : data.volumeByPerformer
        let names = values.keys.sorted { left, right in
            if left == "Me" { return true }
            if right == "Me" { return false }
            return left.localizedCaseInsensitiveCompare(right) == .orderedAscending
        }
        return names.map { name in
            name == "Me"
                ? .owner
                : VolumeSummaryPerformer(id: "summary.\(name)", name: name)
        }
    }

    var summaryVolumeStates: [String: LiveWorkoutVolumeState] {
        let values = data.volumeByPerformer.isEmpty ? ["Me": data.volume] : data.volumeByPerformer
        return Dictionary(uniqueKeysWithValues: values.map { name, volume in
            let key = name == "Me" ? VolumeSummaryPerformer.ownerKey : "summary.\(name)"
            return (key, LiveWorkoutVolumeState(current: volume))
        })
    }

}
