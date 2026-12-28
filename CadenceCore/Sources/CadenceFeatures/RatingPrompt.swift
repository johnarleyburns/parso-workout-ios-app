import Foundation

/// Decides when to ask for an App Store rating: after a finished workout, from the
/// fifth one on, once per version and at least four months apart. Apple shows its
/// own rating window at most three times a year and may show nothing.
public enum RatingPrompt {
    static let finishedKey = "ratingPrompt.finishedWorkouts"
    static let versionKey = "ratingPrompt.lastVersion"
    static let dateKey = "ratingPrompt.lastDate"
    static let firstWorkouts = 5
    static let spacing: TimeInterval = 120 * 86_400

    /// Counts the workout and returns whether to ask now.
    public static func workoutFinished(version: String, now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        let finished = defaults.integer(forKey: finishedKey) + 1
        defaults.set(finished, forKey: finishedKey)
        guard finished >= firstWorkouts, defaults.string(forKey: versionKey) != version else { return false }
        if let last = defaults.object(forKey: dateKey) as? Date, now.timeIntervalSince(last) < spacing { return false }
        defaults.set(version, forKey: versionKey)
        defaults.set(now, forKey: dateKey)
        return true
    }
}
