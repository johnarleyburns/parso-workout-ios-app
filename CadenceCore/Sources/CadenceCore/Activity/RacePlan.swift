import Foundation

public enum RaceGoal: String, Codable, CaseIterable, Sendable, Identifiable {
    case fiveK, tenK, halfMarathon, marathon, sprintTriathlon, olympicTriathlon
    public var id: String { rawValue }

    public var isTriathlon: Bool { self == .sprintTriathlon || self == .olympicTriathlon }

    /// Race distances in meters: swim, bike, run.
    public var swimMeters: Double { self == .sprintTriathlon ? 750 : self == .olympicTriathlon ? 1_500 : 0 }
    public var bikeMeters: Double { self == .sprintTriathlon ? 20_000 : self == .olympicTriathlon ? 40_000 : 0 }
    public var runMeters: Double {
        switch self {
        case .fiveK, .sprintTriathlon: return 5_000
        case .tenK, .olympicTriathlon: return 10_000
        case .halfMarathon: return 21_097.5
        case .marathon: return 42_195
        }
    }

    /// The longest run worth building up to.
    var longRunTarget: Double {
        switch self {
        case .fiveK, .sprintTriathlon: return 8_000
        case .tenK, .olympicTriathlon: return 14_000
        case .halfMarathon: return 18_000
        case .marathon: return 31_000
        }
    }

    var weeklyRunTarget: Double {
        switch self {
        case .fiveK: return 25_000
        case .tenK: return 35_000
        case .halfMarathon: return 42_000
        case .marathon: return 55_000
        case .sprintTriathlon: return 16_000
        case .olympicTriathlon: return 26_000
        }
    }

    /// Weeks of easing off before the race.
    var taperWeeks: Int { self == .halfMarathon || self == .marathon || self == .olympicTriathlon ? 2 : 1 }
}

public struct RacePlanSession: Codable, Equatable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case easy, long, hard, swim, bike, longBike, brick, race
    }
    public var id: UUID
    public var date: Date
    public var kind: Kind
    public var type: CardioType
    public var meters: Double
    /// Rough time, for the calendar.
    public var minutes: Int
    /// The Calendar entry made for it, once the plan was added.
    public var scheduledID: UUID?

    public init(id: UUID = UUID(), date: Date, kind: Kind, type: CardioType, meters: Double, minutes: Int,
                scheduledID: UUID? = nil) {
        self.id = id
        self.date = date
        self.kind = kind
        self.type = type
        self.meters = meters
        self.minutes = minutes
        self.scheduledID = scheduledID
    }
}

public struct RacePlanWeek: Codable, Equatable, Sendable, Identifiable {
    public enum Phase: String, Codable, Sendable { case build, lighter, taper, race }
    public var number: Int
    public var start: Date
    public var phase: Phase
    public var sessions: [RacePlanSession]
    public var id: Int { number }
    public func meters(of type: CardioType) -> Double {
        sessions.reduce(0) { $1.type == type && $1.kind != .race ? $0 + $1.meters : $0 }
    }
}

public struct RacePlan: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var goal: RaceGoal
    public var raceDate: Date
    public var createdAt: Date
    public var weeks: [RacePlanWeek]
    public var sessions: [RacePlanSession] { weeks.flatMap(\.sessions) }

    /// The evidence behind every rule the plan follows.
    public static func citationIDs(for goal: RaceGoal) -> [String] {
        var ids = ["frandsenRunningSpikes2025", "seilerPolarized2010", "bosquetTaper2007", "wangEnduranceTaper2023"]
        if goal == .marathon || goal == .halfMarathon { ids += ["dohertyMarathon2020", "knoppMarathonPlans2024"] }
        return ids
    }
}

/// What someone has been doing lately, from any watch or app.
public struct RecentTraining: Equatable, Sendable {
    public var longestRunMeters: Double
    public var weeklyRunMeters: Double
    public var easySecondsPerKilometer: Double
    public var longestRideMeters: Double
    public var longestSwimMeters: Double

    public init(longestRunMeters: Double = 0, weeklyRunMeters: Double = 0, easySecondsPerKilometer: Double = 420,
                longestRideMeters: Double = 0, longestSwimMeters: Double = 0) {
        self.longestRunMeters = longestRunMeters
        self.weeklyRunMeters = weeklyRunMeters
        self.easySecondsPerKilometer = easySecondsPerKilometer
        self.longestRideMeters = longestRideMeters
        self.longestSwimMeters = longestSwimMeters
    }

    /// The last 30 days, the window the injury research used.
    public init(entries: [DistanceEntry], now: Date = Date()) {
        let recent = entries.filter { $0.start <= now && now.timeIntervalSince($0.start) <= 30 * 86_400 && $0.meters > 0 }
        let runs = recent.filter { $0.type == .run }
        longestRunMeters = runs.map(\.meters).max() ?? 0
        weeklyRunMeters = runs.reduce(0) { $0 + $1.meters } / (30.0 / 7)
        let meters = runs.reduce(0) { $0 + $1.meters }, seconds = runs.reduce(0) { $0 + $1.movingSeconds }
        easySecondsPerKilometer = meters >= 3_000 && seconds > 0 ? min(720, max(210, seconds / (meters / 1_000))) : 420
        longestRideMeters = recent.filter { $0.type == .cycle }.map(\.meters).max() ?? 0
        longestSwimMeters = recent.filter { $0.type == .swim }.map(\.meters).max() ?? 0
    }
}

public enum RacePlanBuilder {
    public enum Failure: Error, Equatable {
        case tooSoon
        case tooFar
    }

    public struct Request: Equatable, Sendable {
        public var goal: RaceGoal
        public var raceDate: Date
        /// Training days a week: 3...6 for running, 4...6 for triathlon.
        public var days: Int
        /// Calendar weekday of the long run, 1 = Sunday.
        public var longDay: Int
        public init(goal: RaceGoal, raceDate: Date, days: Int, longDay: Int) {
            self.goal = goal
            self.raceDate = raceDate
            self.days = days
            self.longDay = longDay
        }
    }

    public struct Proposal: Equatable, Sendable {
        public var plan: RacePlan
        /// The longest training run falls well short of what the race asks.
        public var isShortOnTime: Bool
        public var longestRunMeters: Double
    }

    public static let minimumWeeks = 3
    public static let maximumWeeks = 30
    /// A single run may be this much longer than the longest of the last 30 days.
    /// Someone with little recent running starts at 3 km.
    public static let longestStep = 1.10

    public static func build(_ request: Request, recent: RecentTraining, now: Date = Date(),
                             calendar: Calendar = .current) throws -> Proposal {
        let today = calendar.startOfDay(for: now), race = calendar.startOfDay(for: request.raceDate)
        let raceWeek = calendar.dateInterval(of: .weekOfYear, for: race)?.start ?? race
        // The plan starts next week, so the first long run is never tomorrow.
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
              let first = calendar.date(byAdding: .weekOfYear, value: 1, to: thisWeek) else { throw Failure.tooSoon }
        let count = (calendar.dateComponents([.weekOfYear], from: first, to: raceWeek).weekOfYear ?? -1) + 1
        guard count >= minimumWeeks else { throw Failure.tooSoon }
        guard count <= maximumWeeks else { throw Failure.tooFar }

        let goal = request.goal
        let days = min(6, max(goal.isTriathlon ? 4 : 3, request.days))
        let taper = min(goal.taperWeeks, count - 2)
        // The race week itself is part of the easing off.
        let buildWeeks = count - taper
        var longest = max(3_000, recent.longestRunMeters)
        var volume = max(recent.weeklyRunMeters, longest * 1.8)
        var ride = max(10_000, recent.longestRideMeters), swim = max(400, recent.longestSwimMeters)
        var peakVolume = volume, peakRide = ride, peakSwim = swim
        var weeks: [RacePlanWeek] = []

        for index in 0..<count {
            guard let start = calendar.date(byAdding: .weekOfYear, value: index, to: first) else { continue }
            let phase: RacePlanWeek.Phase
            var longRun: Double, weekVolume: Double, weekRide = ride, weekSwim = swim
            if index == count - 1 {
                phase = .race
                (weekVolume, longRun) = (peakVolume * 0.4, 0)
                (weekRide, weekSwim) = (peakRide * 0.5, peakSwim * 0.6)
            } else if index >= buildWeeks {
                phase = .taper
                // Volume falls by roughly half over the taper; hard work stays in.
                (weekVolume, longRun) = (peakVolume * 0.6, longest * 0.6)
                (weekRide, weekSwim) = (peakRide * 0.6, peakSwim * 0.7)
            } else if index % 4 == 3 {
                phase = .lighter
                (weekVolume, longRun) = (volume * 0.75, longest * 0.75)
                (weekRide, weekSwim) = (ride * 0.75, swim * 0.8)
            } else {
                phase = .build
                if index > 0 {
                    longest = min(max(goal.longRunTarget, longest), longest * longestStep)
                    volume = min(max(goal.weeklyRunTarget, volume), volume * 1.08)
                    ride = min(max(goal.bikeMeters * 1.2, ride), ride * longestStep)
                    swim = min(max(goal.swimMeters * 1.3, swim), swim * longestStep)
                }
                (weekVolume, longRun, weekRide, weekSwim) = (max(volume, longest / 0.55), longest, ride, swim)
                (peakVolume, peakRide, peakSwim) = (max(peakVolume, weekVolume), max(peakRide, ride), max(peakSwim, swim))
            }
            let sessions = goal.isTriathlon
                ? triathlon(goal, phase: phase, start: start, race: race, days: days, longDay: request.longDay,
                            volume: weekVolume, longRun: longRun, ride: weekRide, swim: weekSwim, longest: longest,
                            pace: recent.easySecondsPerKilometer, calendar: calendar)
                : running(goal, phase: phase, start: start, race: race, days: days, longDay: request.longDay,
                          volume: weekVolume, longRun: longRun, longest: longest,
                          pace: recent.easySecondsPerKilometer, calendar: calendar)
            weeks.append(RacePlanWeek(number: index + 1, start: start, phase: phase, sessions: sessions))
        }
        // Two clear days before the race, even when it opens its week.
        let limit = calendar.date(byAdding: .day, value: -2, to: race) ?? race
        for index in weeks.indices {
            weeks[index].sessions.removeAll { $0.kind != .race && $0.date >= limit }
        }
        let plan = RacePlan(id: UUID(), goal: goal, raceDate: race, createdAt: now, weeks: weeks)
        return Proposal(plan: plan, isShortOnTime: longest < min(goal.longRunTarget, goal.runMeters) * 0.85,
                        longestRunMeters: longest)
    }

    // MARK: One week

    /// Days of the week in order, the long day last, hard days apart from it.
    private static func dates(start: Date, longDay: Int, calendar: Calendar) -> [Int: Date] {
        // Offset 0 is the long day; -1 is the day before it, and so on.
        var result: [Int: Date] = [:]
        for day in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: day, to: start) else { continue }
            let weekday = calendar.component(.weekday, from: date)
            result[(weekday - longDay + 7) % 7] = date
        }
        return result
    }

    private static func running(_ goal: RaceGoal, phase: RacePlanWeek.Phase, start: Date, race: Date, days: Int,
                                longDay: Int, volume: Double, longRun: Double, longest: Double, pace: Double,
                                calendar: Calendar) -> [RacePlanSession] {
        // Days after the long run that hold the others: hard on 3, a second hard on 5.
        let slots: [Int] = [3: [3, 5], 4: [2, 3, 5], 5: [1, 3, 4, 5], 6: [1, 2, 3, 4, 5]][days] ?? [3, 5]
        let when = dates(start: start, longDay: longDay, calendar: calendar)
        var sessions: [RacePlanSession] = []
        // Easy running is most of the week; hard work stays near a fifth.
        let hardSlots: Set<Int> = days >= 5 && phase == .build ? [3, 5] : [3]
        let others = max(0, volume - longRun)
        let hardMeters = min(others * 0.5, volume * 0.2 / Double(hardSlots.count) * 1.4, longest)
        let easySlots = slots.filter { !hardSlots.contains($0) }
        let easyMeters = easySlots.isEmpty ? 0
            : min((others - hardMeters * Double(hardSlots.count)) / Double(easySlots.count), longest)
        for slot in slots {
            guard let date = when[slot] else { continue }
            let hard = hardSlots.contains(slot)
            add(hard ? .hard : .easy, .run, hard ? hardMeters : easyMeters, date, pace, to: &sessions)
        }
        if longRun > 0, let date = when[0] { add(.long, .run, longRun, date, pace, to: &sessions) }
        return finish(sessions, goal: goal, phase: phase, race: race, pace: pace, calendar: calendar)
    }

    private static func triathlon(_ goal: RaceGoal, phase: RacePlanWeek.Phase, start: Date, race: Date, days: Int,
                                  longDay: Int, volume: Double, longRun: Double, ride: Double, swim: Double,
                                  longest: Double, pace: Double, calendar: Calendar) -> [RacePlanSession] {
        let when = dates(start: start, longDay: longDay, calendar: calendar)
        var sessions: [RacePlanSession] = []
        func put(_ kind: RacePlanSession.Kind, _ type: CardioType, _ meters: Double, on slot: Int) {
            if let date = when[slot] { add(kind, type, meters, date, pace, to: &sessions) }
        }
        put(.swim, .swim, swim, on: 2)
        put(.hard, .run, min(max(3_000, (volume - longRun) * 0.6), longest), on: 4)
        // The ride before the long run day ends with a short run off the bike.
        put(phase == .lighter || phase == .race ? .longBike : .brick, .cycle, ride, on: 6)
        if days >= 5 { put(.bike, .cycle, ride * 0.6, on: 3) }
        if days >= 6 { put(.swim, .swim, swim * 0.8, on: 5) }
        if longRun > 0 { put(.long, .run, longRun, on: 0) }
        return finish(sessions, goal: goal, phase: phase, race: race, pace: pace, calendar: calendar)
    }

    private static func add(_ kind: RacePlanSession.Kind, _ type: CardioType, _ meters: Double, _ date: Date,
                            _ pace: Double, to sessions: inout [RacePlanSession]) {
        let step = type == .swim ? 50.0 : 500.0
        // Rounded down: the limit on a single run is a limit.
        let rounded = max(type == .swim ? 300 : 2_000, (meters / step).rounded(.down) * step)
        sessions.append(RacePlanSession(id: UUID(), date: date, kind: kind, type: type, meters: rounded,
                                        minutes: minutes(rounded, type: type, pace: pace)))
    }

    private static func finish(_ sessions: [RacePlanSession], goal: RaceGoal, phase: RacePlanWeek.Phase, race: Date,
                               pace: Double, calendar: Calendar) -> [RacePlanSession] {
        guard phase == .race else { return sessions.sorted { $0.date < $1.date } }
        var kept = sessions.sorted { $0.date < $1.date }
        let total = minutes(goal.runMeters, type: .run, pace: pace) + minutes(goal.bikeMeters, type: .cycle, pace: pace)
            + minutes(goal.swimMeters, type: .swim, pace: pace)
        kept.append(RacePlanSession(id: UUID(), date: race, kind: .race, type: goal.isTriathlon ? .other : .run,
                                    meters: goal.runMeters + goal.bikeMeters + goal.swimMeters, minutes: total))
        return kept
    }

    static func minutes(_ meters: Double, type: CardioType, pace: Double) -> Int {
        let perKilometer: Double
        switch type {
        case .cycle: perKilometer = 150
        case .swim: perKilometer = 1_500
        default: perKilometer = pace
        }
        return Int((meters / 1_000 * perKilometer / 60).rounded(.up))
    }
}

/// Which sessions are done, counted from any workout in the history: phone,
/// Apple Watch, Garmin through Apple Health, or an imported file.
public enum RacePlanProgress {
    public enum State: String, Equatable, Sendable { case done, missed, today, upcoming }

    public static func states(_ plan: RacePlan, entries: [DistanceEntry], now: Date = Date(),
                              calendar: Calendar = .current) -> [UUID: State] {
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.start) }
        var result: [UUID: State] = [:]
        for session in plan.sessions {
            let day = calendar.startOfDay(for: session.date)
            // A day early or late still counts; life happens.
            let near = [0, -1, 1].flatMap { offset in
                calendar.date(byAdding: .day, value: offset, to: day).flatMap { byDay[$0] } ?? []
            }
            // A triathlon arrives as one workout per sport.
            let done = session.type == .other
                ? near.reduce(0) { $0 + $1.meters } >= session.meters * 0.7
                : near.contains { $0.type == session.type && $0.meters >= session.meters * 0.7 }
            result[session.id] = done ? .done : day < today ? .missed : day == today ? .today : .upcoming
        }
        return result
    }
}
