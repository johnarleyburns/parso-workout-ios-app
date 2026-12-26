import Testing
import HealthKit
@testable import Cadence_Watch_App_Watch_App

struct WatchHomeChromeTests {
    @Test("The launcher describes its purpose in the native navigation title")
    func launcherNavigationTitleIsWorkout() {
        #expect(WatchHomeChrome.navigationTitle == "Workout")
    }
    @Test("The full home catalog records and recovers elliptical and stair workouts correctly")
    @MainActor
    func extendedCardioTypesPreserveHealthKitIdentity() {
        #expect(WatchWorkoutManager.activityType(for: "elliptical") == .elliptical)
        #expect(WatchWorkoutManager.activityType(for: "stairClimber") == .stairClimbing)
        #expect(WatchWorkoutManager.rawType(for: .elliptical) == "elliptical")
        #expect(WatchWorkoutManager.activityType(for: "dance") == .cardioDance)
        #expect(WatchWorkoutManager.rawType(for: .cardioDance) == "dance")
        #expect(WatchWorkoutManager.rawType(for: .stairClimbing) == "stairClimber")
    }

}
