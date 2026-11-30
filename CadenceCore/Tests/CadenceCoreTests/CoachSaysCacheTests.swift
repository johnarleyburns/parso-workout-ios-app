import Testing
import Foundation
@testable import CadenceCore

struct CoachSaysCacheTests {
    private func defaults() -> UserDefaults {
        let suite = "CoachSaysCacheTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func dailyCacheReturnsTheSameMessageAndExpiresTomorrow() {
        let store = defaults()
        let key = "week|2026-11-30|12-week-PR"
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        CoachSaysCache.store("Bench Press is up 5 kg.", for: key, defaults: store, now: now)
        #expect(CoachSaysCache.text(for: key, defaults: store, now: now) == "Bench Press is up 5 kg.")
        #expect(CoachSaysCache.text(for: key, defaults: store,
                                   now: now.addingTimeInterval(86_400)) == nil)
    }

    @Test func cacheMissesWhenTheFactsChange() {
        let store = defaults()
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        CoachSaysCache.store("Old week.", for: "week|a", defaults: store, now: now)
        #expect(CoachSaysCache.text(for: "week|b", defaults: store, now: now) == nil)
    }

    @Test func clearRemovesEveryEntry() {
        let store = defaults()
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        CoachSaysCache.store("Cached.", for: "key", defaults: store, now: now)
        CoachSaysCache.clear(defaults: store)
        #expect(CoachSaysCache.text(for: "key", defaults: store, now: now) == nil)
    }
}
