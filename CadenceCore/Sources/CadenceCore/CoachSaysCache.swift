import Foundation

/// A tiny daily cache for the Home and Progress Coach says copy. The cache is
/// keyed by the full context key, so any change in the underlying facts (a
/// completed workout, a new day, a different Progress section) misses the old
/// entry and generates fresh copy. Live workout/cardio surfaces do not use it.
public enum CoachSaysCache {
    private static let storageKey = "coachSays.cache.v1"
    private static let maximumEntries = 40

    private struct Entry: Codable {
        let text: String
        let storedAt: Date
    }

    public static func text(for key: String,
                            defaults: UserDefaults = .standard,
                            now: Date = Date(),
                            calendar: Calendar = .current) -> String? {
        guard let entry = entries(defaults: defaults)[key],
              calendar.isDate(entry.storedAt, inSameDayAs: now) else { return nil }
        return entry.text
    }

    public static func store(_ text: String,
                             for key: String,
                             defaults: UserDefaults = .standard,
                             now: Date = Date(),
                             calendar: Calendar = .current) {
        var all = entries(defaults: defaults)
        // Drop yesterday's entries so the cache cannot grow without bound.
        all = all.filter { calendar.isDate($0.value.storedAt, inSameDayAs: now) }
        if all.count >= maximumEntries {
            all = Dictionary(uniqueKeysWithValues: all
                .sorted { $0.value.storedAt > $1.value.storedAt }
                .prefix(maximumEntries - 1)
                .map { ($0.key, $0.value) })
        }
        all[key] = Entry(text: text, storedAt: now)
        guard let data = try? JSONEncoder().encode(all) else { return }
        defaults.set(data, forKey: storageKey)
    }

    public static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    private static func entries(defaults: UserDefaults) -> [String: Entry] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: Entry].self, from: data)
        else { return [:] }
        return decoded
    }
}
