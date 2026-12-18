import Foundation
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension IntervalSetupView {
    var scheduleTitle: String {
        selectedPlan().name
    }

    var schedulePayloadData: Data {
        let saveType: CardioType = type == .hiit ? .other : (type.cardioType ?? .other)
        return (try? ScheduledWorkoutStore.encode(cardioType: saveType,
                                                  title: scheduleTitle)) ?? Data()
    }

    var scheduleDefaultMinutes: Int {
        ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: selectedPlan())
    }
}
