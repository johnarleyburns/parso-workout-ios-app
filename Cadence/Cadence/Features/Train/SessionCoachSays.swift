import Foundation
import CadenceCore
import CadencePhoneFeatures

extension SessionView {
    var liveStrengthCoachSaysContext: CoachSaysContext {
        CoachSaysContexts.strength(session: session, prHeadline: prMoment?.headline)
    }
}
