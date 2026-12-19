import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    @discardableResult
    func addSet(to exercise: Exercise, weightKg requestedWeightKg: Double, reps: Int,
                rpe: Double?, isWarmup: Bool, usesBodyweight requestedUsesBodyweight: Bool = false,
                note: String?, performedBy: Person? = nil,
                kind: SetKind = .working,
                barWeightKg: Double? = nil) -> SetEntry? {
        let normalized = SessionViewModel.normalizedSetEntry(
            exercise: exercise,
            requestedWeightKg: requestedWeightKg,
            requestedUsesBodyweight: requestedUsesBodyweight)
        let weightKg = normalized.weightKg
        let usesBodyweight = normalized.usesBodyweight
        recordActivity()
        let person = (performedBy?.isMe ?? true) ? nil : performedBy
        let priorOwnerSamples = (exercise.sets ?? [])
            .filter { $0.session?.id != session.id && $0.isOwnerSet }
            .map { SetSample.from($0) }
        // The current session is part of the comparison. The old repository
        // query excluded the whole session, so equal/lower follow-up sets could
        // announce the same PR repeatedly.
        let earlierOwnerSamples = (exercise.sets ?? [])
            .filter { $0.session?.id == session.id && $0.isOwnerSet }
            .sorted { $0.order < $1.order }
            .map { SetSample.from($0) }
        let priorPR = PRCalculator.best(priorOwnerSamples, rule: settings.prRule, formula: settings.formula)
        let priorPRSample = PRCalculator.bestSample(priorOwnerSamples, rule: settings.prRule, formula: settings.formula)
        let isPR = person == nil && PRCalculator.isNewPR(
            candidate: SetSample(weight: weightKg, reps: reps, isWarmup: isWarmup),
            previous: priorOwnerSamples + earlierOwnerSamples,
            rule: settings.prRule, formula: settings.formula)
        let when = session.isLogged ? session.date : Date()
        let savedSet = try? WorkoutRepository.addSet(to: session, exercise: exercise, weightKg: weightKg,
                                                     reps: reps, rpe: rpe, isWarmup: isWarmup,
                                                     usesBodyweight: usesBodyweight, note: note,
                                                     completedAt: when, performedBy: person,
                                                     kind: kind, barWeightOverrideKg: barWeightKg,
                                                     in: context)
        if savedSet != nil {
            postVolumeChange(date: when, delta: isWarmup || person != nil ? [:] : exercise.volumeCredits)
            refreshLiveVolume()
        }
        setLoggedRevision &+= 1
        // Celebration-kind cues (PR vs. plain set-logged) are gated through
        // CuePolicy/CelebrationCuePlayer so Settings → Celebrations (Off/Quiet/
        // Full) actually controls what fires here, instead of calling Haptics
        // unconditionally.
        let cuePlayer = CelebrationCuePlayer(celebrationStyle: settings.celebrationStyle)
        if isPR {
            if let kind = cuePlayer.decide(for: .loggedSet(isPersonalBest: true))?.kind {
                Haptics.play(kind)
            }
            UIAccessibility.post(notification: .announcement,
                                 argument: String(localized: "New best, \(exercise.name), \(Format.weight(weightKg, unit: settings.unit)) for \(reps)"))
            let sample = SetSample(weight: weightKg, reps: reps, date: when, isWarmup: isWarmup)
            let metric = PRCalculator.metric(sample, rule: settings.prRule, formula: settings.formula)
            let changeText: String = {
                guard let priorPR else { return "first \(settings.prRule.displayName.lowercased()) PR" }
                let delta = metric - priorPR
                let weeks = priorPRSample.map {
                    max(1, Int(ceil(max(0, when.timeIntervalSince($0.date)) / 604_800)))
                } ?? 1
                return "up \(Format.weight(abs(delta), unit: settings.unit)) in \(weeks) weeks"
            }()
            prMoment = PRMomentPresenter.moment(
                exercise: exercise.name,
                loadText: Format.weight(weightKg, unit: settings.unit),
                changeText: changeText,
                isNewPR: true,
                isWarmup: isWarmup,
                isPartnerSet: person != nil,
                performerName: person?.name)
            prEvent = PREvent(exerciseName: exercise.name, date: when,
                              kind: PRKind(rule: settings.prRule), value: metric,
                              reps: reps, weightKg: weightKg, previous: priorPR)
        } else {
            if let kind = cuePlayer.decide(for: .loggedSet(isPersonalBest: false))?.kind {
                Haptics.play(kind)
            }
            let performerText = person.map { " for \($0.name)" } ?? ""
            UIAccessibility.post(notification: .announcement,
                                 argument: String(localized: "Set logged, \(exercise.name), \(Format.weight(weightKg, unit: settings.unit)) for \(reps)\(performerText)"))
        }
        let performerIDForRest = person?.id // nil remains the owner identity
        let completedForRest = session.orderedSets.filter {
            $0.exercise?.id == exercise.id &&
            !$0.isWarmup &&
            setPerformedBy($0, performerID: performerIDForRest)
        }.count
        let plannedForRest = workingPlanCount(exercise, performerID: performerIDForRest)
        let isFinalSet = plannedForRest > 0 && completedForRest >= plannedForRest
        if isFinalSet, let partner = nextSupersetExercise(after: exercise,
                                                         performerID: performerIDForRest) {
            // Superset hand-off: scroll to the partner movement after the last
            // set, unless the next turn is another lifter on this same exercise.
            let handoff = restSecondsAfterLoggedSet(base: 1,
                                                    exercise: exercise,
                                                    performerID: performerIDForRest) == 0
            if !handoff {
                inspectedExerciseID = nil
                focusActivePending = true
                pendingScrollExerciseID = partner.id
            }
        }
        if settings.autoStartRest && !isWarmup && kind != .drop && !isManualLog
            && active.strengthSession?.id == session.id {
            // Rest policy resolves through the single pure resolver so the
            // set-rest vs exercise-transition distinction reaches the timer.
            // A plan's set ordinal is local to its performer; counting the
            // group would make the third combined set look like Me's final set.
            let performerID = performerIDForRest
            if let seconds = TransitionRestResolver.restAfterSet(
                prescriptions: session.plannedPrescriptions(forPerformerID: performerID),
                exerciseName: exercise.name,
                completedSetCount: completedForRest,
                isWarmup: isWarmup,
                fallbackSeconds: settings.restSeconds) {
                // A hand-off to another lifter is not rest for anyone; the
                // round wrap (or a solo session) gets the full rest.
                let adjusted = restSecondsAfterLoggedSet(base: seconds, exercise: exercise,
                                                         performerID: performerID)
                if adjusted > 0 {
                    rest.start(seconds: adjusted)
                    syncRestAlarm(to: rest.endsAt)
                } else {
                    rest.skip()
                    syncRestAlarm(to: nil)
                }
            }
        }
        return savedSet
    }

    func syncRestAlarm(to endsAt: Date?) {
        active.restEndsAt = endsAt
        guard settings.restAlertMode == .alarm, let endsAt else {
            RestAlarmCoordinator.shared.cancel()
            return
        }
        RestAlarmCoordinator.shared.schedule(endsAt: endsAt)
    }

    func postVolumeChange(date: Date, delta: [MuscleGroup: Double]) {
        guard !delta.isEmpty else { return }
        NotificationCenter.default.post(
            name: .workoutVolumeChanged,
            object: WorkoutVolumeChange(sessionID: session.id, date: date, delta: delta))
    }
}
