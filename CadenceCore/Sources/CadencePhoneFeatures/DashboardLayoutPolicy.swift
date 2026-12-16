import CadenceFeatures
import Foundation

/// Phone/tablet dashboard width, hero precedence and master/detail selection.
/// Pure value decisions so views never branch on screen model names.
public enum DashboardLayoutPolicy {
    public enum WidthMode: Equatable, Sendable {
        case single
        case centered
        case split
        case cappedSplit
    }

    public struct Layout: Equatable, Sendable {
        public let mode: WidthMode
        public let pagePadding: Double
        public let insideWidth: Double
        public let leadingWidth: Double?
        public let detailWidth: Double?
        public let columnGap: Double
        public let columns: Int
    }

    public enum HeroKind: Equatable, Sendable {
        case resume
        case plan
        case recommendation
        case rest
        case none
    }

    public struct ScheduledCandidate: Equatable, Sendable {
        public let id: String
        public let scheduledTime: Date
        public let order: Int
        public let isEligibleToday: Bool

        public init(id: String, scheduledTime: Date, order: Int = 0,
                    isEligibleToday: Bool = true) {
            self.id = id
            self.scheduledTime = scheduledTime
            self.order = order
            self.isEligibleToday = isEligibleToday
        }
    }

    public enum HeroSelection: Equatable, Sendable {
        case resume
        case plan(id: String)
        case recommendation
        case rest
        case none
    }

    public static let centeredMaxWidth: Double = 680
    public static let splitMinWidth: Double = 840
    public static let cappedInsideWidth: Double = 1200
    public static let columnGap: Double = 24
    public static let minimumLeadingWidth: Double = 320
    public static let maximumLeadingWidth: Double = 420

    public static func resolve(availableWidth: Double, isAccessibilitySize: Bool) -> Layout {
        let width = max(0, availableWidth)
        let padding: Double = width < 600 ? 16 : 24
        if isAccessibilitySize {
            let inside = max(0, width - padding * 2)
            return Layout(mode: .single, pagePadding: padding, insideWidth: inside,
                          leadingWidth: nil, detailWidth: nil, columnGap: 0, columns: 1)
        }
        if width < 600 {
            let inside = max(0, width - padding * 2)
            return Layout(mode: .single, pagePadding: padding, insideWidth: inside,
                          leadingWidth: nil, detailWidth: nil, columnGap: 0, columns: 1)
        }
        if width < splitMinWidth {
            let inside = min(max(0, width - padding * 2), centeredMaxWidth)
            return Layout(mode: .centered, pagePadding: padding, insideWidth: inside,
                          leadingWidth: nil, detailWidth: nil, columnGap: 0, columns: 1)
        }
        let inside = min(max(0, width - padding * 2), cappedInsideWidth)
        let leading = min(maximumLeadingWidth,
                          max(minimumLeadingWidth, inside * 0.36))
        let detail = max(0, inside - leading - columnGap)
        let mode: WidthMode = inside < cappedInsideWidth ? .split : .cappedSplit
        return Layout(mode: mode, pagePadding: padding, insideWidth: inside,
                      leadingWidth: leading, detailWidth: detail, columnGap: columnGap,
                      columns: 2)
    }

    /// Precedence from §4: active/resumable → earliest eligible scheduled item
    /// today → eligible recommendation → existing rest-day state.
    public static func heroKind(resume: Bool, plan: Bool,
                                recommendation: Bool, rest: Bool) -> HeroKind {
        if resume { return .resume }
        if plan { return .plan }
        if recommendation { return .recommendation }
        if rest { return .rest }
        return .none
    }

    public static func selectHero(resume: Bool,
                                  scheduled: [ScheduledCandidate],
                                  hasRecommendation: Bool,
                                  hasRestState: Bool) -> HeroSelection {
        if resume { return .resume }
        if let first = scheduled.filter(\.isEligibleToday).sorted(by: {
            if $0.scheduledTime != $1.scheduledTime {
                return $0.scheduledTime < $1.scheduledTime
            }
            return $0.order < $1.order
        }).first {
            return .plan(id: first.id)
        }
        if hasRecommendation { return .recommendation }
        if hasRestState { return .rest }
        return .none
    }

    /// Exactly one active detail: keep the selection while it still exists;
    /// otherwise fall back to the first available non-destructive item. Nil
    /// only when no detail exists.
    public static func activeDetail(selected: String?, available: [String],
                                    nonDestructive: Set<String>? = nil) -> String? {
        if let selected, available.contains(selected) { return selected }
        if let nonDestructive {
            return available.first { nonDestructive.contains($0) }
                ?? available.first
        }
        return available.first
    }
}
