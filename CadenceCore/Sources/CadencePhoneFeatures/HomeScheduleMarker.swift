import Foundation

/// Remembers whether today has a scheduled workout, so Home can hold its place
/// from the first frame instead of moving everything down when it loads.
public enum HomeScheduleMarker {
    static let key = "home.scheduledDay"

    public static func record(_ scheduled: Bool, on date: Date, calendar: Calendar = .current,
                              defaults: UserDefaults = .standard) {
        if scheduled {
            defaults.set(calendar.startOfDay(for: date).timeIntervalSinceReferenceDate, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    public static func isScheduled(on date: Date, calendar: Calendar = .current,
                                   defaults: UserDefaults = .standard) -> Bool {
        guard let day = defaults.object(forKey: key) as? Double else { return false }
        return day == calendar.startOfDay(for: date).timeIntervalSinceReferenceDate
    }
}
