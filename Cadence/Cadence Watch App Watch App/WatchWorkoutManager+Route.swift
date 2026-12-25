import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CoreLocation
import Foundation
import HealthKit
import WatchConnectivity

extension WatchWorkoutManager {
    /// Starts the route, pause and lap record with the cardio clock.
    func startRoute() {
        guard !simulatesHealthKit, let start = cardioSessionStart else { return }
        route.start(type: CardioType(rawValue: workoutType ?? "") ?? .other, usesGPS: gpsEnabled, at: start)
    }

    func recoverRoute() {
        guard let start = cardioSessionStart else { return }
        route.recover(type: CardioType(rawValue: workoutType ?? "") ?? .other, usesGPS: gpsEnabled, startedAt: start)
        if session?.state == .paused { route.pause() }
    }

    /// Distance for the screen and the saved workout.
    var measuredDistanceMeters: Double {
        isSwimSession ? distanceMeters : WatchDistanceSource.resolve(health: distanceMeters, route: route.distanceMeters)
    }

    func updateSplits() {
        guard cardioSessionStart != nil else { return }
        route.updateSplits(distanceMeters: measuredDistanceMeters,
                           spoken: UserDefaults.standard.bool(forKey: "settings.spokenCues"))
    }

    /// Finishes the Health workout and gives it its route.
    func finishHealthWorkout(_ builder: HKLiveWorkoutBuilder, save: Bool, endDate: Date) {
        let locations = route.stop()
        let healthStore = store
        builder.endCollection(withEnd: endDate) { @Sendable _, _ in
            guard save else { builder.discardWorkout(); return }
            builder.finishWorkout { @Sendable workout, _ in
                guard let workout, locations.count > 1 else { return }
                let routeBuilder = HKWorkoutRouteBuilder(healthStore: healthStore, device: nil)
                routeBuilder.insertRouteData(locations) { @Sendable inserted, _ in
                    guard inserted else { return }
                    routeBuilder.finishRoute(with: workout, metadata: nil) { @Sendable _, _ in }
                }
            }
        }
    }

    func activityDetail(for summary: SavedWorkoutSummary, endedAt: Date) -> CardioActivityDetail {
        var detail = route.detail(distanceMeters: summary.distanceMeters, movingSeconds: summary.duration,
                                  endedAt: endedAt)
        detail.poolLengthMeters = activeSwimSpec?.poolLengthMeters
        detail.multisport = race?.legStart == nil ? nil : race?.reference
        return detail
    }

    // MARK: To the phone

    func queueRoute(for completionID: UUID) -> Bool {
        let fixes = route.track.fixes
        guard fixes.count > 1 else { return false }
        return WatchRouteOutbox.save(WatchRouteFile(workoutID: completionID, route: fixes))
    }

    /// Sends every waiting route that is not already on its way.
    func flushPendingRoutes() {
        guard let session = wcSession, session.activationState == .activated else { return }
        let sending = Set(session.outstandingFileTransfers.compactMap {
            $0.file.metadata?[WatchRouteFile.metadataKey] as? String
        })
        for item in WatchRouteOutbox.pending() where !sending.contains(item.id) {
            session.transferFile(item.url, metadata: [WatchRouteFile.metadataKey: item.id])
        }
    }
}
