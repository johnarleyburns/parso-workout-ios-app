import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation

/// How a past cardio workout was set up, so its start page opens the same way.
public struct CardioStartPreset: Codable, Equatable, Sendable {
    public var type: CardioType
    public var customTitle: String?
    public var goalMeters: Double?
    public var indoors: Bool
    /// Nil is steady state.
    public var intervalPlan: IntervalPlan?

    public init(type: CardioType, customTitle: String? = nil, goalMeters: Double? = nil,
                indoors: Bool? = nil, intervalPlan: IntervalPlan? = nil) {
        self.type = type
        self.customTitle = customTitle
        self.goalMeters = goalMeters
        self.indoors = indoors ?? !type.usesGPS
        self.intervalPlan = intervalPlan
    }

    public var mode: CardioTrainingMode { intervalPlan == nil ? .steady : .intervals }

    /// A listed protocol by its name, or the same custom rounds again.
    public static func plan(for summary: IntervalSummary) -> IntervalPlan {
        if let known = IntervalProtocolCatalog.all.first(where: { $0.plan.name == summary.protocolName }) {
            return known.plan
        }
        return .custom(name: summary.protocolName, warmup: summary.warmupSeconds, rounds: max(1, summary.rounds),
                       work: summary.workSeconds, rest: summary.restSeconds, cooldown: summary.cooldownSeconds)
    }
}

/// "Recent" on Today, above Start: the last different workouts, one tap from
/// their start page. Empty, and so hidden, after 12 weeks without a workout.
public enum HomeRecentPresenter {
    public static let limit = 4
    public static let weeks = 12

    /// What a tile opens.
    public enum Target: Codable, Equatable, Sendable {
        /// The past session, to repeat.
        case strength(UUID)
        case cardio(CardioStartPreset)
        case race(MultisportRaceKind, poolLengthMeters: Double?)
        case yoga(routineID: String?)
    }

    public struct Item: Codable, Equatable, Identifiable, Sendable {
        /// Workouts with the same id are the same tile.
        public let id: String
        public let title: String
        public let symbol: String
        public let date: Date
        public let target: Target

        public init(id: String, title: String, symbol: String, date: Date, target: Target) {
            self.id = id
            self.title = title
            self.symbol = symbol
            self.date = date
            self.target = target
        }
    }

    public static func since(_ now: Date) -> Date {
        now.addingTimeInterval(-Double(weeks) * 7 * 86_400)
    }

    /// Newest first, each routine or activity once, with its latest settings.
    public static func latest(_ all: [Item], now: Date = Date()) -> [Item] {
        let start = since(now)
        var seen: Set<String> = []
        return Array(all.filter { $0.date >= start }
            .sorted { $0.date > $1.date }
            .filter { seen.insert($0.id).inserted }
            .prefix(limit))
    }

    public static func strength(id: UUID, title: String, exercises: [String], date: Date) -> Item {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return Item(id: "strength." + (name.isEmpty ? exercises.joined(separator: "|") : name).lowercased(),
                    title: name.isEmpty ? String(localized: "Strength", bundle: FeatureLocalization.bundle) : name,
                    symbol: "dumbbell.fill", date: date, target: .strength(id))
    }

    public static func cardio(_ preset: CardioStartPreset, date: Date) -> Item {
        let title = preset.customTitle ?? (preset.type == .other ? preset.intervalPlan?.name : nil)
            ?? preset.type.displayName
        return Item(id: "cardio.\(preset.type.rawValue)." + (preset.type == .other ? title.lowercased() : ""),
                    title: title, symbol: preset.type.symbol, date: date, target: .cardio(preset))
    }

    public static func race(_ kind: MultisportRaceKind, poolLengthMeters: Double?, date: Date) -> Item {
        Item(id: "race.\(kind.rawValue)", title: MultisportResult.name(kind),
             symbol: "figure.mixed.cardio", date: date,
             target: .race(kind, poolLengthMeters: poolLengthMeters))
    }

    public static func yoga(routineID: String?, title: String?, date: Date) -> Item {
        let name = title.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Yoga", bundle: FeatureLocalization.bundle)
        return Item(id: "yoga." + (routineID ?? name.lowercased()), title: name,
                    symbol: "figure.yoga", date: date, target: .yoga(routineID: routineID))
    }

    // MARK: From history

    public static func items(sessions: [WorkoutSession], cardio workouts: [CardioWorkout],
                             mindfulness: [MindfulnessSession], now: Date = Date()) -> [Item] {
        let lifted = sessions
            .filter { $0.countsAsStrengthHistory && !$0.isResumable && $0.hasSets }
            .map { strength(id: $0.id, title: $0.title, exercises: $0.exercisesInOrder.map(\.name), date: $0.date) }
        // A triathlon is saved as its legs but is one thing to start again.
        let pools = workouts.reduce(into: [UUID: Double]()) { found, workout in
            guard let leg = workout.activityDetail.multisport else { return }
            if let pool = workout.activityDetail.poolLengthMeters { found[leg.raceID] = pool }
        }
        let moved = workouts
            .filter { $0.deletedAt == nil && $0.end != nil && $0.importedWorkoutKind?.isStrength != true }
            .map { workout -> Item in
                if let leg = workout.activityDetail.multisport {
                    return race(leg.race, poolLengthMeters: pools[leg.raceID], date: workout.start)
                }
                return self.cardio(preset(for: workout), date: workout.start)
            }
        let practiced = mindfulness
            .filter { $0.endedAt != nil && $0.kind == .yoga }
            .map { yoga(routineID: $0.routineID, title: $0.routineTitle, date: $0.start) }
        return latest(lifted + moved + practiced, now: now)
    }

    static func preset(for workout: CardioWorkout) -> CardioStartPreset {
        let type = workout.typeValue
        let title = workout.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        // Only a workout this phone recorded says where it was: no route, indoors.
        let hasRoute = workout.trackArchive != nil || !(workout.routeSamples ?? []).isEmpty
        let recordedHere = workout.sourceValue != .watch && workout.originValue == .cladironRecorded
        return CardioStartPreset(
            type: type, customTitle: title.flatMap { $0.isEmpty ? nil : $0 },
            goalMeters: workout.targetDistance,
            indoors: type.usesGPS ? recordedHere && !hasRoute : !hasRoute,
            intervalPlan: workout.intervalSummary.map(CardioStartPreset.plan(for:)))
    }
}
