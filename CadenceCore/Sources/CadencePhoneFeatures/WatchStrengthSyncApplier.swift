#if canImport(SwiftData)
import CadenceFeatures
import Foundation
import SwiftData
import OSLog
import CadenceCore
import CadenceWorkoutFeatures

public enum HRCompletionDecision: Equatable, Sendable {
    case replace([HRSamplePoint])
    case keepExisting
    case rejectStale

    var label: String {
        switch self {
        case .replace: return "replace"
        case .keepExisting: return "keepExisting"
        case .rejectStale: return "rejectStale"
        }
    }
}

/// Monotonic merge policy for a completed session's HR series: never regress to less data.
public enum HRCompletionPolicy {
    public static func decide(existing: [HRSamplePoint], incoming: [HRSamplePoint],
                              incomingFinal: Int?, appliedFinal: Int?) -> HRCompletionDecision {
        guard !incoming.isEmpty else { return .keepExisting }
        if let incomingFinal, let appliedFinal, incomingFinal < appliedFinal { return .rejectStale }
        return incoming.count >= existing.count ? .replace(incoming) : .keepExisting
    }
}

public enum WatchStrengthSyncApplier {
    private static let log = Logger(subsystem: "guru.parso.cadence", category: "WatchStrengthSync")

    public enum AppliedAction: Equatable, Sendable {
        case logSet
        case endSession
        case discardSession
        case deleteExercise
        case deleteSet
        case updateSet
        case deleteHistory
        case ignored
    }

    @discardableResult
    public static func apply(userInfo: [String: Any],
                             in context: ModelContext,
                             phoneActiveID: UUID? = nil,
                             acceptedWatchRoute: WatchStrengthCompletionRoute? = nil,
                             intensityProfile: CardioIntensityProfile? = nil) throws -> AppliedAction {
        guard let action = userInfo["action"] as? String else { return .ignored }
        switch action {
        case "log_set":
            return try applyLogSet(userInfo, in: context)
        case "end_session":
            return try applyEndSession(userInfo, in: context, phoneActiveID: phoneActiveID,
                                       acceptedWatchRoute: acceptedWatchRoute,
                                       intensityProfile: intensityProfile)
        case "discard_session":
            return try applyDiscardSession(userInfo, in: context)
        case "delete_exercise":
            return try applyDeleteExercise(userInfo, in: context)
        case "delete_set":
            return try applyDeleteSet(userInfo, in: context)
        case "update_set":
            return try applyUpdateSet(userInfo, in: context)
        case "delete_history":
            return try applyDeleteHistory(userInfo, in: context)
        default:
            return .ignored
        }
    }

    /// Long-press delete from the Watch "My Workouts" history. The Watch sends
    /// either a strength session id or a cardio record id; the phone soft-deletes
    /// the same record so a later history sync cannot resurrect it.
    private static func applyUpdateSet(_ info: [String: Any],
                                       in context: ModelContext) throws -> AppliedAction {
        guard let setID = uuid(info["set_id"]),
              let weight = info["weight"] as? Double,
              let reps = info["reps"] as? Int, reps > 0,
              let set = try fetchSet(id: setID, in: context).first else { return .ignored }
        set.weight = weight
        set.reps = reps
        set.updatedAt = date(info["timestamp"]) ?? Date()
        try context.save()
        return .updateSet
    }

    private static func applyDeleteHistory(_ info: [String: Any],
                                           in context: ModelContext) throws -> AppliedAction {
        var changed = false
        if let sessionID = uuid(info["session_id"]) {
            let descriptor = FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.id == sessionID })
            if let session = try context.fetch(descriptor).first,
               session.deletedAt == nil {
                try WorkoutRepository.softDeleteSession(session, in: context)
                changed = true
            }
        }
        if let cardioID = uuid(info["cardio_id"]) {
            let descriptor = FetchDescriptor<CardioWorkout>(
                predicate: #Predicate { $0.id == cardioID })
            if let cardio = try context.fetch(descriptor).first,
               cardio.deletedAt == nil {
                try WorkoutRepository.softDeleteCardio(cardio, in: context)
                changed = true
            }
        }
        return changed ? .deleteHistory : .ignored
    }

    private static func applyLogSet(_ info: [String: Any],
                                    in context: ModelContext) throws -> AppliedAction {
        guard let sessionID = uuid(info["session_id"]),
              let exerciseName = info["exercise"] as? String,
              let weight = info["weight"] as? Double,
              let reps = info["reps"] as? Int else { return .ignored }

        if let setID = uuid(info["set_id"]),
           !(try fetchSet(id: setID, in: context)).isEmpty {
            return .ignored
        }

        let completedAt = date(info["timestamp"]) ?? Date()
        let planPayload = watchPlanPayload(from: info)
        let provenance = WatchScheduledOccurrenceProvenance(userInfo: info)
        let session = try ensureSession(
            id: sessionID,
            title: info["session_title"] as? String,
            date: completedAt,
            plannedExerciseNames: info["planned_exercises"] as? [String],
            plannedRepLadder: info["planned_rep_ladder"] as? [Int],
            planKey: info["plan_key"] as? String,
            planPayload: planPayload,
            scheduledWorkoutID: provenance?.scheduledWorkoutID,
            scheduledOccurrenceDayKey: provenance?.occurrenceDayKey,
            in: context
        )
        if let provenance {
            _ = try? WatchScheduledOccurrenceLinker.startStrength(
                recordID: provenance.scheduledWorkoutID,
                sessionID: session.id,
                occurrenceDayKey: provenance.occurrenceDayKey,
                date: completedAt,
                in: context)
        }

        let exercise = try WorkoutRepository.findOrCreateExercise(named: exerciseName, in: context)
        let performer = try resolvedPerformer(info, in: context)
        let set = try WorkoutRepository.addSet(
            to: session,
            exercise: exercise,
            weightKg: weight,
            reps: reps,
            rpe: info["rpe"] as? Double,
            isWarmup: info["is_warmup"] as? Bool ?? false,
            performedBy: performer,
            in: context
        )
        if let setID = uuid(info["set_id"]) {
            set.id = setID
            try context.save()
        }
        return .logSet
    }

    private static func applyEndSession(_ info: [String: Any],
                                        in context: ModelContext,
                                        phoneActiveID: UUID?,
                                        acceptedWatchRoute: WatchStrengthCompletionRoute?,
                                        intensityProfile: CardioIntensityProfile?) throws -> AppliedAction {
        guard let sessionID = uuid(info["session_id"]) else { return .ignored }
        let envelope = StrengthCompletionEnvelope(userInfo: info)
        let persistedSession = try fetchSessions(id: sessionID, in: context).first
        let persisted = persistedSession.flatMap { s -> StrengthCompletionRecord? in
            guard let end = s.endedAt else { return nil }
            return StrengthCompletionRecord(sessionID: s.id, completionID: s.completionID.flatMap(UUID.init(uuidString:)),
                                            reason: s.endReasonRaw.flatMap(StrengthEndReason.init(rawValue:)),
                                            endedAt: end)
        }
        let completionDecision = WatchSessionEndPolicy.decide(incoming: envelope, persisted: persisted,
                                                    activeSessionID: phoneActiveID,
                                                    acceptedWatchRoute: acceptedWatchRoute)
        // Outcome only; never log workout content.
        Self.log.info("end_session completion decision=\(String(describing: completionDecision), privacy: .public)")
        guard completionDecision == .apply else { return .ignored }

        let endedAt = date(info["ended_at"]) ?? Date()
        let planPayload = watchPlanPayload(from: info)
        let provenance = WatchScheduledOccurrenceProvenance(userInfo: info)
        let session = try ensureSession(
            id: sessionID,
            title: info["session_title"] as? String,
            date: endedAt,
            plannedExerciseNames: (info["planned_exercises"] as? [String]) ?? (info["exercises"] as? [String]),
            plannedRepLadder: info["planned_rep_ladder"] as? [Int],
            planKey: info["plan_key"] as? String,
            planPayload: planPayload,
            scheduledWorkoutID: provenance?.scheduledWorkoutID,
            scheduledOccurrenceDayKey: provenance?.occurrenceDayKey,
            in: context
        )
        // Terminal state dominates: a late/duplicate end may merge HR but never move the end/reason.
        let alreadyTerminal = persisted != nil
        if !alreadyTerminal { session.endedAt = endedAt }
        if alreadyTerminal {
            // keep existing end timestamp, reason and completion identity
        } else if envelope.isValidInactivity {
            session.endReasonRaw = StrengthEndReason.inactivity.rawValue
            session.completionID = envelope.completionID?.uuidString
        } else if let id = envelope.completionID {
            session.completionID = id.uuidString
        }
        if let cooldown = info["cooldown_seconds"] as? Int {
            session.cooldownSeconds = Double(cooldown)
        }
        // Unknown (zero) window, e.g. end_session arriving before any set: bound only by sanity checks.
        let known = max(session.duration, endedAt.timeIntervalSince(session.date))
        let window: TimeInterval? = known > 0 ? known : nil
        let samples = WatchStrengthHeartRate.decode(info[WatchStrengthHeartRate.transportKey], duration: window)
        let incomingFinal = info["hr_final_sequence"] as? Int
        let existing = session.hrSamplePoints
        let appliedFinal = session.hrAppliedFinalSequence >= 0 ? session.hrAppliedFinalSequence : nil
        let decision = HRCompletionPolicy.decide(existing: existing, incoming: samples,
                                                 incomingFinal: incomingFinal, appliedFinal: appliedFinal)
        var changedHeartRate = false
        switch decision {
        case .replace(let accepted):
            changedHeartRate = accepted != existing
            // Preserve a user-confirmed manual cardio override; the measured series is still stored.
            let manual = session.isManualCardioMinutesOverride
            let explicit = session.hasManualCardioMinutesOverride
            let manualSummary = session.intensitySummary
            let source: HeartRateSource = (info["hr_source"] as? String).flatMap(HeartRateSource.init(rawValue:)) ?? .watchHealthKit
            session.recordHeartRate(accepted, profile: intensityProfile ?? .ageEstimated(age: nil),
                                    source: source,
                                    at: date(info["hr_captured_at"]) ?? Date())
            if manual {
                session.hasManualCardioMinutesOverride = explicit
                session.intensitySummary = manualSummary
            }
            if let incomingFinal { session.hrAppliedFinalSequence = max(incomingFinal, appliedFinal ?? -1) }
            session.hrCompletionPending = false
        case .keepExisting:
            if existing.isEmpty { session.hrCompletionPending = true }
        case .rejectStale:
            break
        }
        Self.log.info("end_session HR outcome=\(String(describing: decision.label), privacy: .public) incoming=\(samples.count) existing=\(existing.count) final=\(incomingFinal ?? -1)")
        session.updatedAt = Date()
        try context.save()
        if let provenance {
            _ = try? WatchScheduledOccurrenceLinker.completeStrength(
                recordID: provenance.scheduledWorkoutID,
                sessionID: session.id,
                occurrenceDayKey: provenance.occurrenceDayKey,
                date: endedAt,
                in: context)
        }
        if changedHeartRate {
            NotificationCenter.default.post(name: .workoutHeartRateFinalized, object: session.id)
        }
        return .endSession
    }

    private static func applyDiscardSession(_ info: [String: Any],
                                            in context: ModelContext) throws -> AppliedAction {
        guard let sessionID = uuid(info["session_id"]) else { return .ignored }
        let sessions = try fetchSessions(id: sessionID, in: context)
        let payloadProvenance = WatchScheduledOccurrenceProvenance(userInfo: info)
        let provenance = sessions.compactMap {
            WatchScheduledOccurrenceProvenance(workoutSession: $0)
        }.first ?? payloadProvenance
        for session in sessions {
            context.delete(session)
        }
        try context.save()
        if let provenance {
            _ = try? WatchScheduledOccurrenceLinker.abandonStrength(
                recordID: provenance.scheduledWorkoutID,
                sessionID: sessionID,
                occurrenceDayKey: provenance.occurrenceDayKey,
                date: Date(),
                in: context)
        }
        return .discardSession
    }

    private static func applyDeleteExercise(_ info: [String: Any],
                                            in context: ModelContext) throws -> AppliedAction {
        guard let sessionID = uuid(info["session_id"]),
              let name = info["exercise"] as? String,
              let session = try fetchSessions(id: sessionID, in: context).first else { return .ignored }

        if let exercise = session.exercisesInOrder.first(where: {
            $0.name.compare(name, options: .caseInsensitive) == .orderedSame
        }) {
            try WorkoutRepository.removeExercise(exercise, from: session, in: context)
        } else {
            try WorkoutRepository.removePlannedExercise(named: name, from: session, in: context)
        }
        return .deleteExercise
    }

    private static func applyDeleteSet(_ info: [String: Any],
                                       in context: ModelContext) throws -> AppliedAction {
        guard let setID = uuid(info["set_id"]),
              let set = try fetchSet(id: setID, in: context).first else { return .ignored }
        try WorkoutRepository.deleteSet(set, in: context)
        return .deleteSet
    }

    private static func ensureSession(id: UUID,
                                      title: String?,
                                      date: Date,
                                      plannedExerciseNames: [String]?,
                                      plannedRepLadder: [Int]?,
                                      planKey: String?,
                                      planPayload: WatchPlanPayload?,
                                      scheduledWorkoutID: UUID?,
                                      scheduledOccurrenceDayKey: String?,
                                      in context: ModelContext) throws -> WorkoutSession {
        if let existing = try fetchSessions(id: id, in: context).first {
            applySessionMetadata(existing,
                                 title: title,
                                 plannedExerciseNames: plannedExerciseNames,
                                 plannedRepLadder: plannedRepLadder,
                                 planKey: planKey,
                                 planPayload: planPayload,
                                 scheduledWorkoutID: scheduledWorkoutID,
                                 scheduledOccurrenceDayKey: scheduledOccurrenceDayKey,
                                 in: context)
            try context.save()
            return existing
        }

        let cleanedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let session = try WorkoutRepository.createSession(
            title: cleanedTitle?.isEmpty == false ? cleanedTitle! : "Strength",
            date: date,
            in: context
        )
        session.id = id
        session.originDevice = "watch"
        applySessionMetadata(session,
                             title: title,
                             plannedExerciseNames: plannedExerciseNames,
                             plannedRepLadder: plannedRepLadder,
                             planKey: planKey,
                             planPayload: planPayload,
                             scheduledWorkoutID: scheduledWorkoutID,
                             scheduledOccurrenceDayKey: scheduledOccurrenceDayKey,
                             in: context)
        try context.save()
        return session
    }

    private static func applySessionMetadata(_ session: WorkoutSession,
                                             title: String?,
                                             plannedExerciseNames: [String]?,
                                             plannedRepLadder: [Int]?,
                                             planKey: String?,
                                             planPayload: WatchPlanPayload?,
                                             scheduledWorkoutID: UUID?,
                                             scheduledOccurrenceDayKey: String?,
                                             in context: ModelContext) {
        if let title {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { session.title = trimmed }
        }
        if let plannedExerciseNames {
            var resolved: [String] = []
            var seen = Set<String>()
            for name in plannedExerciseNames {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let exercise = try? WorkoutRepository.findOrCreateExercise(named: trimmed, in: context)
                let canonical = exercise?.name ?? trimmed
                guard seen.insert(ExerciseLibrary.lookupKey(canonical)).inserted else { continue }
                resolved.append(canonical)
            }
            if !resolved.isEmpty || session.plannedExerciseNames.isEmpty {
                session.plannedExerciseNames = resolved
            }
        }
        if let plannedRepLadder {
            session.plannedRepLadder = plannedRepLadder.filter { $0 > 0 }
        }
        if let planKey { session.planKey = planKey }
        if let scheduledWorkoutID { session.scheduledWorkoutID = scheduledWorkoutID }
        if let scheduledOccurrenceDayKey { session.scheduledOccurrenceDayKey = scheduledOccurrenceDayKey }
        if let planPayload {
            session.planSessionID = planPayload.planSessionID
            if let strength = planPayload.strength {
                if !strength.exerciseNames.isEmpty {
                    session.plannedExerciseNames = strength.exerciseNames
                }
                if !strength.repLadder.isEmpty {
                    session.plannedRepLadder = strength.repLadder
                }
                if !strength.prescriptions.isEmpty {
                    session.plannedPrescriptions = strength.prescriptions
                }
            }
        }
        session.updatedAt = Date()
    }

    private static func watchPlanPayload(from info: [String: Any]) -> WatchPlanPayload? {
        guard let raw = info[WatchPlanPayload.transportKey] as? [String: Any] else { return nil }
        return WatchPlanPayload(propertyList: raw)
    }

    private static func resolvedPerformer(_ info: [String: Any],
                                          in context: ModelContext) throws -> Person? {
        if let personID = uuid(info["performed_by_id"]),
           let existing = try context.fetch(FetchDescriptor<Person>(
            predicate: #Predicate { $0.id == personID }
           )).first {
            return existing
        }
        if let name = info["performed_by"] as? String {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return try WorkoutRepository.findOrCreatePerson(named: trimmed, in: context)
            }
        }
        return nil
    }

    private static func fetchSessions(id: UUID, in context: ModelContext) throws -> [WorkoutSession] {
        try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.id == id }
        ))
    }

    private static func fetchSet(id: UUID, in context: ModelContext) throws -> [SetEntry] {
        try context.fetch(FetchDescriptor<SetEntry>(
            predicate: #Predicate { $0.id == id }
        ))
    }

    private static func uuid(_ value: Any?) -> UUID? {
        if let uuid = value as? UUID { return uuid }
        if let string = value as? String { return UUID(uuidString: string) }
        return nil
    }

    private static func date(_ value: Any?) -> Date? {
        if let date = value as? Date { return date }
        if let seconds = value as? Double { return Date(timeIntervalSince1970: seconds) }
        if let seconds = value as? Int { return Date(timeIntervalSince1970: TimeInterval(seconds)) }
        return nil
    }
}
#endif
