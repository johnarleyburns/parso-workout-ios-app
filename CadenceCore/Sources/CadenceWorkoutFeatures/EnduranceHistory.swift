import CadenceCore
import CadenceFeatures
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// Everything the distance page needs, read once and passed as plain values.
public struct EnduranceHistory: Equatable, Sendable {
    public var entries: [DistanceEntry]
    public var records: [BestEffortRecord]
    /// Triathlons and the like, newest first.
    public var races: [EnduranceRace]

    public init(entries: [DistanceEntry] = [], records: [BestEffortRecord] = [], races: [EnduranceRace] = []) {
        self.entries = entries
        self.records = records
        self.races = races
    }

    public var sports: [CardioType] { DistanceTotals.sports(in: entries) }
    public var recent: RecentTraining { RecentTraining(entries: entries) }

#if canImport(SwiftData)
    /// Reads the whole history. Call it off the main thread with its own context.
    /// Runs recorded before best efforts existed get theirs worked out here, once.
    /// Workouts since a pair of shoes or a bike became the default get it, from
    /// any watch or app, unless someone chose for that workout by hand.
    public static func load(_ context: ModelContext, gear: [GearItem] = []) throws -> EnduranceHistory {
        let defaults = gear.filter { $0.isDefault && !$0.isRetired }
        let rows = try context.fetch(FetchDescriptor<CardioWorkout>(predicate: #Predicate { $0.deletedAt == nil }))
        var entries: [DistanceEntry] = []
        var runs: [(id: UUID, date: Date, efforts: [String: TimeInterval])] = []
        entries.reserveCapacity(rows.count)
        for row in rows where row.end != nil {
            if let kind = GearItem.kind(for: row.typeValue),
               let item = defaults.first(where: { $0.kind == kind && row.start >= ($0.defaultSince ?? .distantFuture) }) {
                var detail = row.activityDetail
                if detail.gearID == nil, detail.gearChosen != true {
                    detail.gearID = item.id
                    row.activityDetail = detail
                }
            }
            entries.append(DistanceEntry(row))
            guard row.typeValue == .run, (row.distance ?? 0) >= 1_000 else { continue }
            var detail = row.activityDetail
            if detail.bestEfforts == nil {
                let route = row.routeFixes
                guard route.count > 1 else { continue }
                detail.bestEfforts = CardioRouteStore.bestEfforts(type: .run, route: route, pauses: detail.pauses,
                                                                  distance: row.distance)
                row.activityDetail = detail
            }
            if let efforts = detail.bestEfforts, !efforts.isEmpty { runs.append((row.id, row.start, efforts)) }
        }
        if context.hasChanges { try context.save() }
        return EnduranceHistory(entries: entries, records: BestEffortRecords.fastest(runs),
                                races: EnduranceRace.all(in: rows))
    }
#endif
}

/// A finished race as one result: every sport, the changes between them, the total.
public struct EnduranceRace: Equatable, Sendable, Identifiable {
    public let id: UUID
    /// Any leg's page shows the whole race; this is the first one's.
    public let firstWorkoutID: UUID
    public let result: MultisportResult

    public init(id: UUID, firstWorkoutID: UUID, result: MultisportResult) {
        self.id = id
        self.firstWorkoutID = firstWorkoutID
        self.result = result
    }

    public var start: Date { result.legs.first?.start ?? .distantPast }
    public var meters: Double { result.legs.reduce(0) { $0 + $1.meters } }

    /// The race as one line of a distance total. Its time includes the changes.
    public var entry: DistanceEntry {
        DistanceEntry(type: .other, start: start, meters: meters, movingSeconds: result.totalSeconds)
    }

    /// "Swim 12:01 · T1 1:40 · Cycle 41:12 · T2 0:58 · Run 24:30"
    public var breakdown: String {
        result.rows.map { row in
            switch row {
            case .leg(let leg): return "\(leg.type.displayName) \(Format.duration(leg.seconds))"
            case .transition(let number, let seconds): return "T\(number) \(Format.duration(seconds))"
            }
        }.joined(separator: " · ")
    }

#if canImport(SwiftData)
    static func all(in workouts: [CardioWorkout]) -> [EnduranceRace] {
        var legs: [UUID: [CardioWorkout]] = [:]
        for workout in workouts where workout.activityDetailData.contains("raceID") {
            guard let race = workout.activityDetail.multisport else { continue }
            legs[race.raceID, default: []].append(workout)
        }
        return legs.compactMap { id, workouts -> EnduranceRace? in
            // One sport on its own is just that workout.
            guard workouts.count > 1, let first = workouts.min(by: { $0.start < $1.start }),
                  let result = MultisportResult(workouts: workouts, raceID: id) else { return nil }
            return EnduranceRace(id: id, firstWorkoutID: first.id, result: result)
        }.sorted { $0.start > $1.start }
    }
#endif
}

/// Distance so far this week against the goal for one sport.
public struct WeeklyDistanceProgress: Equatable, Sendable, Identifiable {
    public let type: CardioType
    public let meters: Double
    public let goal: Double
    public var id: CardioType { type }
    public var fraction: Double { goal > 0 ? min(1, meters / goal) : 0 }
    public var isReached: Bool { goal > 0 && meters >= goal }
    public var remaining: Double { max(0, goal - meters) }

    public static func all(goals: [String: Double], entries: [DistanceEntry], now: Date = Date(),
                           calendar: Calendar = .current) -> [WeeklyDistanceProgress] {
        goals.compactMap { raw, goal -> WeeklyDistanceProgress? in
            guard goal > 0, let type = CardioType(rawValue: raw) else { return nil }
            let total = DistanceTotals.current(entries, type: type, period: .week, now: now, calendar: calendar)
            return WeeklyDistanceProgress(type: type, meters: total?.meters ?? 0, goal: goal)
        }.sorted { $0.type.rawValue < $1.type.rawValue }
    }
}
