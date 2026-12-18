import Foundation

/// One entry in the Home top bar. Strength/Cardio week are reached from the
/// This Week panel's "More…" links, not from a hidden overflow menu.
public enum HomeMenuDestination: String, CaseIterable, Equatable, Sendable, Identifiable {
    case history
    case settings

    public var id: String { rawValue }
    public var accessibilityIdentifier: String { "home.\(rawValue)" }
}

/// The tab bar after Strength and Cardio moved out of the tab bar.
public enum RootTabItem: String, CaseIterable, Equatable, Sendable, Identifiable {
    case workout
    case progress
    case find

    public var id: String { rawValue }
}

public enum HomeToolbarPresentation {
    /// Grouped trailing glass actions, in shipping order.
    public static let menu: [HomeMenuDestination] = [.history, .settings]
    /// Visible tab-bar items, in shipping order.
    public static let tabs: [RootTabItem] = [.workout, .progress, .find]
}

public extension HomeHeaderPresentation {
    /// The Supporter badge is the only leading item; it is never tappable.
    var leadingItems: [TodayHeaderLeadingItem] {
        supporterBadge == nil ? [] : [.supporterBadge]
    }

    var menuItems: [HomeMenuDestination] { HomeToolbarPresentation.menu }
}

public enum TodayHeaderLeadingItem: Equatable, Sendable { case supporterBadge }
