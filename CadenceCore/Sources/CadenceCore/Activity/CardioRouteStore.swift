import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// The route of a Watch workout, sent to the phone as a file because a long run
/// is far larger than a Watch message may be. It carries the workout's own id,
/// so a repeated or late delivery is harmless.
public struct WatchRouteFile: Codable, Equatable, Sendable {
    public static let metadataKey = "cardioRouteWorkoutID"
    public static let acknowledgement = "cardio_route_ack"

    public let workoutID: UUID
    private let t: [Double]
    private let lat: [Double]
    private let lon: [Double]
    private let elevation: [Double]

    public init(workoutID: UUID, route: [LocationFix]) {
        self.workoutID = workoutID
        t = route.map { ($0.t * 10).rounded() / 10 }
        lat = route.map(\.lat)
        lon = route.map(\.lon)
        elevation = route.map { ($0.elevation * 10).rounded() / 10 }
    }

    public var route: [LocationFix] {
        let count = min(t.count, lat.count, lon.count, elevation.count)
        return (0..<count).map { LocationFix(t: t[$0], lat: lat[$0], lon: lon[$0], elevation: elevation[$0]) }
    }

    public func encoded() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> WatchRouteFile {
        try PropertyListDecoder().decode(WatchRouteFile.self, from: data)
    }
}

public enum CardioRouteStore {
    /// Best efforts only mean something for running.
    public static func bestEfforts(type: CardioType, route: [LocationFix], pauses: [CardioPause],
                                   distance: Double?) -> [String: TimeInterval] {
        guard type == .run else { return [:] }
        return RouteAnalysis(route: route, pauses: pauses, statedDistance: distance).bestEfforts()
    }

    #if canImport(SwiftData)
    public enum AttachResult: Equatable, Sendable { case attached, alreadyPresent, workoutMissing }

    /// Adds a route that arrived after its workout.
    public static func attach(_ file: WatchRouteFile, in context: ModelContext) throws -> AttachResult {
        let id = file.workoutID
        guard let workout = try context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.id == id })).first else { return .workoutMissing }
        guard workout.orderedRouteSamples.isEmpty else { return .alreadyPresent }
        let route = file.route
        guard route.count > 1 else { return .alreadyPresent }
        for fix in route {
            context.insert(RouteSample(t: fix.t, lat: fix.lat, lon: fix.lon, elevation: fix.elevation, cardio: workout))
        }
        var detail = workout.activityDetail
        detail.bestEfforts = bestEfforts(type: workout.typeValue, route: route, pauses: detail.pauses,
                                         distance: workout.distance)
        workout.activityDetail = detail
        workout.updatedAt = Date()
        try context.save()
        return .attached
    }
    #endif
}
