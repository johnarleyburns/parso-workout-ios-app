import Foundation
import Testing
@testable import CadenceFeatures

struct RatingPromptTests {
    @Test func asksAfterTheFifthWorkoutOncePerVersionAndNotOften() {
        let defaults = UserDefaults(suiteName: "rating-\(UUID().uuidString)")!
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func finish(_ version: String, day: Double) -> Bool {
            RatingPrompt.workoutFinished(version: version, now: start.addingTimeInterval(day * 86_400), defaults: defaults)
        }
        #expect((1...4).allSatisfy { !finish("1.1", day: Double($0)) })
        #expect(finish("1.1", day: 5))
        #expect(!finish("1.1", day: 6))
        #expect(!finish("1.1", day: 300))
        #expect(!finish("1.2", day: 60))
        #expect(finish("1.2", day: 130))
    }
}
