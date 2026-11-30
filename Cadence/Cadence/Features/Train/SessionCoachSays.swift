import Foundation
import CadenceCore
import CadencePhoneFeatures

extension SessionView {
    var liveStrengthCoachSaysContext: CoachSaysContext {
        CoachSaysContexts.strength(
            session: session,
            contexts: cache.state.contexts,
            unit: settings.unit,
            prHeadline: prMoment?.headline)
    }
}
