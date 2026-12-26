import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// What an activity page needs from its route, worked out once off the main
/// thread: a marathon has thousands of points.
struct ActivityAnalysis: Sendable {
    var route: [LocationFix] = []
    var splits: [RouteSplit] = []
    var pace: [RouteChartPoint] = []
    var elevation: [RouteChartPoint] = []
    var climbMeters: Double?
    var descentMeters: Double?
    var bestEfforts: [String: TimeInterval] = [:]

    @MainActor
    static func make(for workout: CardioWorkout, unit: DistanceUnitPreference) async -> ActivityAnalysis {
        let route = workout.routeFixes
        guard route.count > 1 else { return ActivityAnalysis(route: route) }
        let detail = workout.activityDetail
        let heartRate = workout.heartRatePoints
        let distance = workout.distance, isRun = workout.typeValue == .run
        return await Task.detached(priority: .userInitiated) {
            let analysis = RouteAnalysis(route: route, pauses: detail.pauses, heartRate: heartRate,
                                         statedDistance: distance)
            return ActivityAnalysis(
                route: route,
                splits: analysis.splits(every: DistanceFormat.unitMeters(unit)),
                pace: analysis.paceChart(),
                elevation: analysis.elevationChart(),
                climbMeters: analysis.hasElevation ? analysis.elevationGainMeters : nil,
                descentMeters: analysis.hasElevation ? analysis.elevationLossMeters : nil,
                bestEfforts: isRun ? detail.bestEfforts ?? analysis.bestEfforts() : [:])
        }.value
    }
}
