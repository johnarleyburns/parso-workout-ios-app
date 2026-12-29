import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// What an import from another strength app did, so it can be shown and undone.
public struct WorkoutLogImportResult: Codable, Equatable, Sendable {
    public var sessionIDs: [UUID] = []
    public var sets = 0
    public var cardio = ActivityImportResult()
    public var alreadyHere = 0
    /// Exercises Cladiron did not have, added as the person's own.
    public var newExercises: [String] = []
    public var newExerciseIDs: [UUID] = []
    public init() {}
    public var addedAnything: Bool { !sessionIDs.isEmpty || !cardio.addedIDs.isEmpty }
}

public extension WorkoutLogFile {
    private var exerciseNames: [String] {
        var seen: Set<String> = []
        return workouts.flatMap { $0.exercises.map(\.name) }.filter { seen.insert($0).inserted }
    }

    /// Exercises Cladiron does not know by any name.
    var unknownExercises: [String] { exerciseNames.filter { WorkoutLogNames.template(for: $0) == nil } }

    /// Whether some weights may be for one of two dumbbells.
    var hasPairedWeights: Bool { exerciseNames.contains { Self.isPaired(WorkoutLogNames.mode(for: $0)) } }

    internal static func isPaired(_ mode: LoadAccountingMode?) -> Bool { mode == .dualDumbbell || mode == .dualKettlebell }
}

extension WorkoutLogNames {
    static func mode(for name: String) -> LoadAccountingMode? {
        let template = template(for: name)
        return Exercise.defaultLoadAccountingMode(equipment: template?.equipment ?? equipment(in: name),
                                                  isLateral: template?.isLateral ?? false, name: template?.name ?? name)
    }
}

/// How a weight from another app is stored here, where a barbell set holds its
/// plates and its bar apart and a pair of dumbbells counts together.
struct WorkoutLogLoad: Equatable {
    var weight: Double
    var bar = 0.0
    var mode: LoadAccountingMode?

    init(kilograms: Double, mode: LoadAccountingMode?, barKg: Double, doublesPairs: Bool) {
        self.mode = mode
        weight = kilograms
        if mode == .barbell {
            // Lighter than the bar: someone used a lighter bar, so the total is kept as it is.
            if barKg > 0, kilograms >= barKg - 0.05 { bar = barKg; weight = max(0, kilograms - barKg) } else { self.mode = nil }
        } else if doublesPairs, WorkoutLogFile.isPaired(mode) {
            weight = kilograms * 2
        }
    }
}

#if canImport(SwiftData)
/// Saves workouts from another app next to what is already here. Used on one
/// thread with its own context.
public final class WorkoutLogImportSession {
    private let context: ModelContext
    private let doublesPairs: Bool
    private let cardio: ActivityImportSession
    private var knownIDs: Set<UUID> = []
    /// Starts of the workouts already here, in whole minutes.
    private var knownMinutes: Set<Int> = []
    private var exercises: [String: Exercise] = [:]
    private var result = WorkoutLogImportResult()
    private var unsaved = 0

    public init(context: ModelContext, doublesPairs: Bool) throws {
        self.context = context
        self.doublesPairs = doublesPairs
        cardio = try ActivityImportSession(context: context, profile: nil)
        for session in try context.fetch(FetchDescriptor<WorkoutSession>()) {
            // A deleted copy still counts: importing again must not bring it back.
            knownIDs.insert(session.id)
            if session.deletedAt == nil { knownMinutes.insert(Self.minute(session.date)) }
        }
    }

    private static func minute(_ date: Date) -> Int { Int((date.timeIntervalSince1970 / 60).rounded(.down)) }

    public func add(_ workout: WorkoutLogFile.Workout) throws {
        for (index, row) in workout.cardio.enumerated() {
            try cardio.add(ExportCardio(
                id: WorkoutLogID.uuid("\(workout.id)|cardio|\(index)"), type: row.type.rawValue, start: workout.start,
                end: workout.start.addingTimeInterval(row.seconds), distanceMeters: row.meters, activeEnergyKcal: nil,
                avgHeartRate: nil, source: CardioSource.iphone.rawValue,
                customTitle: row.type == .other ? row.name : nil))
        }
        guard !workout.exercises.isEmpty else { return }
        guard !knownIDs.contains(workout.id), !knownMinutes.contains(Self.minute(workout.start)) else {
            result.alreadyHere += 1
            return
        }
        let session = WorkoutSession(id: workout.id, title: workout.title, date: workout.start, endedAt: workout.end,
                                     notes: workout.notes, isLogged: true)
        context.insert(session)
        var order = 0
        for logged in workout.exercises {
            let exercise = try exercise(named: logged.name)
            let mode = exercise.resolvedLoadAccountingMode
            for set in logged.sets {
                let load = WorkoutLogLoad(kilograms: set.weight, mode: mode, barKg: exercise.effectiveDefaultBarWeightKg,
                                          doublesPairs: doublesPairs)
                context.insert(SetEntry(weight: load.weight, reps: set.reps, order: order,
                                        usesBodyweight: exercise.equipmentValue == .bodyweight, rpe: set.rpe, note: set.note,
                                        completedAt: workout.start.addingTimeInterval(Double(order)), session: session,
                                        exercise: exercise, barWeightKg: load.bar, loadAccountingMode: load.mode?.rawValue,
                                        kind: set.kind))
                order += 1
            }
        }
        knownIDs.insert(workout.id)
        knownMinutes.insert(Self.minute(workout.start))
        result.sessionIDs.append(workout.id)
        result.sets += order
        unsaved += 1
        if unsaved >= 25 { try context.save(); unsaved = 0 }
    }

    public func finish() throws -> WorkoutLogImportResult {
        try context.save()
        result.cardio = try cardio.finish()
        result.alreadyHere += result.cardio.alreadyHere
        return result
    }

    private func exercise(named name: String) throws -> Exercise {
        if let found = exercises[name] { return found }
        let template = WorkoutLogNames.template(for: name)
        let ours = template?.name ?? name
        let here = try WorkoutRepository.allExercises(context)
        let isNew = template == nil && !here.contains { $0.name.compare(ours, options: .caseInsensitive) == .orderedSame }
        let exercise = try WorkoutRepository.findOrCreateExercise(
            named: ours, equipment: template == nil ? WorkoutLogNames.equipment(in: name) : nil, in: context)
        if isNew {
            result.newExercises.append(exercise.name)
            result.newExerciseIDs.append(exercise.id)
        }
        exercises[name] = exercise
        return exercise
    }

    /// Takes back only what one import added. An added exercise stays if it has been used since.
    public static func undo(_ result: WorkoutLogImportResult, in context: ModelContext) throws -> Int {
        let ids = Set(result.sessionIDs), exerciseIDs = Set(result.newExerciseIDs)
        var removed = 0
        for session in try context.fetch(FetchDescriptor<WorkoutSession>()) where ids.contains(session.id) {
            for set in session.sets ?? [] { context.delete(set) }
            context.delete(session)
            removed += 1
        }
        try context.save()
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) where exerciseIDs.contains(exercise.id) {
            // Asked of the store: right after a delete, `exercise.sets` can still list the removed sets.
            let id: UUID? = exercise.id
            let used = try context.fetchCount(FetchDescriptor<SetEntry>(predicate: #Predicate { $0.exerciseID == id }))
            if used == 0 { context.delete(exercise) }
        }
        return try removed + ActivityImportSession.undo(result.cardio, in: context)
    }
}
#endif
