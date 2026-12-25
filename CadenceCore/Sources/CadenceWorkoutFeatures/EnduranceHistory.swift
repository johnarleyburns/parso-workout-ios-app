import CadenceCore
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// Everything the distance page needs, read once and passed as plain values.
public struct EnduranceHistory: Equatable, Sendable {
    public var entries: [DistanceEntry]
    public var records: [BestEffortRecord]

    public init(entries: [DistanceEntry] = [], records: [BestEffortRecord] = []) {
        self.entries = entries
        self.records = records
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
                                                                  distance: row.distance) ?? [:]
                row.activityDetail = detail
            }
            if let efforts = detail.bestEfforts, !efforts.isEmpty { runs.append((row.id, row.start, efforts)) }
        }
        if context.hasChanges { try context.save() }
        return EnduranceHistory(entries: entries, records: BestEffortRecords.fastest(runs))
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
