import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension SessionView {
    func updateLiveActivityNextSet() {
        guard isActiveSession,
              let target = nextUpTarget,
              let exercise = exerciseForID(target.ctx.exerciseID) else {
            active.nextExercise = nil
            active.nextSetSummary = nil
            active.nextSetToken = nil
            return
        }
        let pending = target.pending
        let load = loadText(pending, exercise: exercise)
        active.nextExercise = target.ctx.name
        let who = pending.performerID == nil ? nil : pending.performerName
        active.nextSetSummary = who.map {
            "\(target.ctx.name) · \($0) · \(load) × \(pending.targetReps)"
        } ?? "\(target.ctx.name) · \(load) × \(pending.targetReps)"
        active.nextSetToken = pending.id
    }

    func applyLiveActivityAction(_ action: CadencePlatformRequestStore.LiveActivityAction,
                                 token: String? = nil) {
        recordActivity()
        switch action {
        case .logPlannedSet:
            if let context = cache.state.contexts.first(where: { context in
                context.pendingSets.contains { token == nil || $0.id == token }
            }),
               let pending = context.pendingSets.first(where: { token == nil || $0.id == token }),
               let exercise = exerciseForID(context.exerciseID) {
                logPendingSetV2(pending, for: exercise)
            } else if let target = nextUpTarget,
                      token == nil || target.pending.id == token,
                      let exercise = exerciseForID(target.ctx.exerciseID) {
                logPendingSetV2(target.pending, for: exercise)
            }
        case .addRest:
            rest.add(30)
            active.restEndsAt = rest.endsAt
            syncRestAlarm(to: rest.endsAt)
        case .skipRest:
            rest.skip()
            active.restEndsAt = nil
            syncRestAlarm(to: nil)
        }
    }
}
