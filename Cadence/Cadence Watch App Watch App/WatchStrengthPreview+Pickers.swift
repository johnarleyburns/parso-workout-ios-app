import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchStrengthPreview {
    var repDefaults: some View {
        WatchPreviewRepPicker(reps: Binding(get: { setup.repOverride ?? WatchStrengthPreviewDefaults.fallbackReps },
                                            set: { setup.repOverride = $0 }))
    }

    var partnerPicker: some View { WatchPreviewPartnerPicker(setup: $setup) }

    var restPicker: some View {
        WatchPreviewRestPicker(seconds: Binding(get: { setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds },
                                                set: { setup.restSeconds = $0 }))
    }
}
