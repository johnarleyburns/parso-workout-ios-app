import Foundation
import CadenceFeatures

/// Local-time greeting shown as the Today screen title. Five buckets keep the
/// midday greeting distinct from morning and afternoon.
public enum TodayGreeting: String, CaseIterable, Hashable, Sendable {
    case goodMorning
    case goodDay
    case goodAfternoon
    case goodEvening
    case goodNight

    public init(hour: Int) {
        let value = ((hour % 24) + 24) % 24
        switch value {
        case 5..<12: self = .goodMorning
        case 12..<14: self = .goodDay
        case 14..<17: self = .goodAfternoon
        case 17..<21: self = .goodEvening
        default: self = .goodNight
        }
    }

    public init(date: Date, calendar: Calendar = .current) {
        self.init(hour: calendar.component(.hour, from: date))
    }

    public var title: String {
        switch self {
        case .goodMorning:
            String(localized: "Good morning", bundle: FeatureLocalization.bundle)
        case .goodDay:
            String(localized: "Good day", bundle: FeatureLocalization.bundle)
        case .goodAfternoon:
            String(localized: "Good afternoon", bundle: FeatureLocalization.bundle)
        case .goodEvening:
            String(localized: "Good evening", bundle: FeatureLocalization.bundle)
        case .goodNight:
            String(localized: "Good night", bundle: FeatureLocalization.bundle)
        }
    }
}
