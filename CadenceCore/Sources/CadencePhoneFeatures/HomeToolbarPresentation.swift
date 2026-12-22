import Foundation

/// One entry in the Today header overflow menu. History moved to Progress;
/// the date moved to the weather row, and removed Today destinations remain
/// reachable here.
public enum HomeMenuDestination: String, CaseIterable, Equatable, Sendable, Identifiable {
    case routines
    case yoga
    case savedWorkouts
    case thisWeek
    case fillGaps
    case easyOptions
    case settings

    public var id: String { rawValue }
    public var accessibilityIdentifier: String {
        self == .settings ? "home.settings" : "home.more.\(rawValue)"
    }
}

/// The tab bar after Strength and Cardio moved out of the tab bar.
public enum RootTabItem: String, CaseIterable, Equatable, Sendable, Identifiable {
    case workout
    case progress
    case find

    public var id: String { rawValue }
}

public enum HomeToolbarPresentation {
    /// Today overflow destinations in shipping order.
    public static let menu: [HomeMenuDestination] = [
        .routines, .yoga, .savedWorkouts, .thisWeek, .fillGaps, .easyOptions, .settings
    ]
    /// Visible tab-bar items, in shipping order.
    public static let tabs: [RootTabItem] = [.workout, .progress, .find]
}

public extension HomeHeaderPresentation {
    /// The heart-only Supporter badge is the only leading item on Today.
    var leadingItems: [TodayHeaderLeadingItem] {
        supporterBadge == nil ? [] : [.supporterBadge]
    }

    var menuItems: [HomeMenuDestination] { HomeToolbarPresentation.menu }
}

public enum TodayHeaderLeadingItem: Equatable, Sendable { case supporterBadge }
