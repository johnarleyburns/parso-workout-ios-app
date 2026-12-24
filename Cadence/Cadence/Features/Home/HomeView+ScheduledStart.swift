import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ScheduledWorkoutStartTarget: Equatable {
    let recordID: UUID
    let occurrenceDayKey: String
}

extension HomeView {
    /// Starts a saved scheduled snapshot through the existing reviewed plan or
    /// cardio setup flow. Yoga payloads resolve against the bundled catalog plus
    /// any local custom poses before presenting the shared player.
    /// Opens the scheduled workout directly in its plan/start surface. There
    /// is no intermediate read-only preview page.
    func openPlannedWorkout(_ id: UUID) {
        guard let record = scheduledWorkouts.first(where: { $0.id == id }) else { return }
        startScheduledWorkout(record)
    }

    func todayScheduledExerciseNames(_ item: HomeTodayScheduledItem) -> [String] {
        scheduledWorkouts.first(where: { $0.id == item.recordID }).map {
            HomeTodaySchedulePresenter.exerciseNames(payload: $0.payloadData, version: $0.payloadVersion)
        } ?? []
    }

    func startScheduledWorkout(_ record: ScheduledWorkout,
                               occurrenceDayKey: String = "") {
        if ScheduledWorkoutStore.isYogaPayload(record.payloadData,
                                               version: record.payloadVersion) {
            guard active.liveWorkout.active == nil else {
                showWorkoutConflict = true
                return
            }
            Task { @MainActor in
                let customPoses = (try? context.fetch(FetchDescriptor<CustomYogaPose>(
                    predicate: #Predicate { $0.deletedAt == nil }))) ?? []
                guard let baseCatalog = try? await YogaCatalogCache.shared.catalog() else {
                    routeFailure = .scheduledWorkout(record.id)
                    return
                }
                let catalog = baseCatalog.adding(customPoses: customPoses.map(\.yogaPose))
                guard let plan = try? ScheduledWorkoutStore.decodeYogaPlan(
                    record.payloadData, version: record.payloadVersion, catalog: catalog) else {
                    routeFailure = .scheduledWorkout(record.id)
                    return
                }
                scheduledYogaLaunch = ScheduledYogaLaunch(recordID: record.id,
                                                          occurrenceDayKey: occurrenceDayKey,
                                                          plan: plan,
                                                          catalog: catalog)
            }
            return
        }
        if let cardio = try? ScheduledWorkoutStore.decodeCardioType(record.payloadData,
                                                                    version: record.payloadVersion) {
            guard active.liveWorkout.active == nil else {
                showWorkoutConflict = true
                return
            }
            start(WorkoutType(rawValue: cardio.rawValue) ?? .other)
            return
        }
        guard let plan = try? ScheduledWorkoutStore.decode(record.payloadData,
                                                           version: record.payloadVersion) else {
            routeFailure = .scheduledWorkout(record.id)
            #if DEBUG
            routeDiagnostics = HomeRouteDiagnostics(
                route: "HomeRoute.workoutEditor",
                source: "scheduled-workout",
                requestID: UUID(),
                failureReason: String(localized: "Scheduled workout payload could not be decoded"))
            #endif
            return
        }
        scheduledWorkoutBeingStarted = ScheduledWorkoutStartTarget(
            recordID: record.id, occurrenceDayKey: occurrenceDayKey)
        workoutEditorPlan = plan
    }
}
