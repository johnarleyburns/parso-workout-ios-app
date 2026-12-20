import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Bounded, off-main recent-cardio reader for the Watch Home rows. The old
/// unbounded `@Query` materialized all cardio history and mapped it during
/// every WatchRootView body evaluation.
enum WatchRecentCardioLoader {
    static let fetchLimit = 24

    static func load(from container: ModelContainer,
                     limit: Int = fetchLimit) async -> [WorkoutType] {
        let samples = await Task.detached(priority: .utility) {
            let context = ModelContext(container)
            var descriptor = FetchDescriptor<CardioWorkout>(
                sortBy: [SortDescriptor(\CardioWorkout.start, order: .reverse)])
            descriptor.fetchLimit = limit
            let workouts = (try? context.fetch(descriptor)) ?? []
            return workouts.map {
                WatchRecentCardioSample(
                    type: WorkoutType(cardioType: $0.typeValue),
                    isDeleted: $0.deletedAt != nil)
            }
        }.value
        return WatchRecentCardioMapping.types(from: samples)
    }
}

extension WatchRootView {
    func refreshRecentCardioTypes() async {
        let types = await WatchRecentCardioLoader.load(from: context.container)
        guard !Task.isCancelled else { return }
        if recentCardioTypes != types {
            recentCardioTypes = types
        }
    }
}
