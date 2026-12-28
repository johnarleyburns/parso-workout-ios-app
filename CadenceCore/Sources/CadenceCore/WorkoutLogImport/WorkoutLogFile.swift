import Foundation

/// A workout history exported by another strength app as CSV: Strong, Hevy,
/// FitNotes or Fitbod. Reads the file only; `WorkoutLogImportSession` saves it.
public struct WorkoutLogFile: Sendable {
    public enum Source: String, Codable, Sendable, CaseIterable {
        case strong = "Strong", hevy = "Hevy", fitNotes = "FitNotes", fitbod = "Fitbod"
    }
    public enum Failure: Error, Equatable { case unknownFile, noWorkouts }

    public struct LoggedSet: Equatable, Sendable {
        public var weight: Double
        public var reps: Int
        public var rpe: Double?
        public var kind: SetKind
        public var note: String?
    }
    public struct LoggedExercise: Equatable, Sendable {
        public var name: String
        public var sets: [LoggedSet]
    }
    /// A run, ride or other cardio row. Distance is in meters.
    public struct LoggedCardio: Equatable, Sendable {
        public var type: CardioType
        public var name: String
        public var seconds: Double
        public var meters: Double?
    }
    public struct Workout: Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var start: Date
        public var end: Date?
        public var notes: String?
        public var exercises: [LoggedExercise]
        public var cardio: [LoggedCardio]
        public var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    }

    public let source: Source
    /// The weight unit the file names. Older Strong files do not say, so the person is asked.
    public let declaredUnit: MeasurementUnitPreference?
    /// Oldest first.
    public let workouts: [Workout]
    /// Planks and other sets with a time but no repetitions, which Cladiron does not log.
    public let timedSets: Int
    public var setCount: Int { workouts.reduce(0) { $0 + $1.setCount } }

    /// `unit` is used for weights and distances only where the file names none.
    public init(data: Data, unit: MeasurementUnitPreference, timeZone: TimeZone = .current) throws {
        guard var table = WorkoutLogTable(data) else { throw Failure.unknownFile }
        guard let source = table.source else { throw Failure.unknownFile }
        self.source = source
        declaredUnit = table.declaredUnit
        table.fallbackUnit = unit
        let dates = WorkoutLogDates(timeZone: timeZone)
        var order: [String] = [], byKey: [String: Workout] = [:], timed = 0
        for row in table.rows {
            guard let name = table.text(row, .exercise), let dateText = table.text(row, .date),
                  let start = dates.date(dateText) else { continue }
            let title = table.text(row, .title)
            // FitNotes and Fitbod have no workouts, only days.
            let day = source == .fitNotes || source == .fitbod
            let key = day ? String(dateText.prefix(10)) : "\(dateText)|\(title ?? "")"
            if byKey[key] == nil {
                order.append(key)
                byKey[key] = Workout(id: WorkoutLogID.uuid("\(source.rawValue)|\(key)"),
                                     title: title ?? source.rawValue, start: start,
                                     end: table.end(row, start: start, dates: dates),
                                     notes: table.text(row, .workoutNotes), exercises: [], cardio: [])
            }
            let seconds = table.seconds(row), meters = table.meters(row)
            let reps = table.number(row, .reps).map { Int(min(10_000, max(0, $0))) } ?? 0
            if reps > 0 {
                guard let kind = table.kind(row) else { continue }
                let effort = table.number(row, .rpe).flatMap { (1...10).contains($0) ? $0 : nil }
                let set = LoggedSet(weight: table.kilograms(row), reps: reps, rpe: effort, kind: kind,
                                    note: table.text(row, .notes))
                let found = byKey[key]?.exercises.firstIndex { $0.name == name }
                if let found { byKey[key]?.exercises[found].sets.append(set) } else {
                    byKey[key]?.exercises.append(LoggedExercise(name: name, sets: [set]))
                }
            } else if seconds > 0, let type = WorkoutLogNames.cardioType(name) {
                byKey[key]?.cardio.append(LoggedCardio(type: type, name: name, seconds: seconds, meters: meters))
            } else if seconds > 0, table.kind(row) != nil {
                timed += 1
            }
        }
        workouts = order.compactMap { byKey[$0] }.filter { !$0.exercises.isEmpty || !$0.cardio.isEmpty }
            .sorted { $0.start < $1.start }
        timedSets = timed
        guard !workouts.isEmpty else { throw Failure.noWorkouts }
    }
}

/// The same workout gets the same ID each time, so importing twice adds nothing twice.
enum WorkoutLogID {
    static func uuid(_ text: String) -> UUID {
        func hash(_ seed: UInt64) -> UInt64 {
            text.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
        }
        let high = hash(0xcbf2_9ce4_8422_2325), low = hash(0x9e37_79b9_7f4a_7c15)
        let b = [high, low].flatMap { value in (0..<8).map { UInt8(truncatingIfNeeded: value >> (56 - 8 * $0)) } }
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
}
