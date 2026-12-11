import Foundation
import Testing
@testable import CadenceCore

struct WatchMindfulnessCompletionTests {
    @Test func roundTripsStableIdentityAndPractice() throws {
        let id = UUID()
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let completion = WatchMindfulnessCompletion(
            id: id,
            kind: .yoga,
            start: start,
            endedAt: start.addingTimeInterval(600),
            plannedDurationSeconds: 600,
            practiceSeconds: 590,
            routineID: "sunrise-salute",
            routineTitle: "Sunrise Salute",
            completedSteps: 60,
            totalSteps: 60,
            source: .watch,
            isLogged: true,
            updatedAt: start.addingTimeInterval(601))
        let decoded = try WatchMindfulnessCompletion.decode(completion.encoded())
        #expect(decoded == completion)
        #expect(decoded.id == id)
        #expect(decoded.practiceSeconds == 590)
    }

    @Test func rejectsUnsupportedVersion() throws {
        let completion = WatchMindfulnessCompletion(
            kind: .yoga, start: Date(), endedAt: Date(),
            plannedDurationSeconds: 60, practiceSeconds: 60)
        let data = try completion.encoded()
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["version"] = WatchMindfulnessCompletion.currentVersion + 1
        let future = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: WatchMindfulnessCompletion.DecodeError.unsupportedVersion(2)) {
            _ = try WatchMindfulnessCompletion.decode(future)
        }
    }
}
