import CadenceCore
import Foundation

/// One prepared row of the Watch's in-workout pose list.
public struct WatchYogaPoseListRow: Identifiable, Equatable, Sendable {
    public let index: Int
    public let number: String
    public let name: String
    public var id: Int { index }

    public init(index: Int, name: String) {
        self.index = index
        self.number = String(index + 1)
        self.name = name
    }

    public static func rows(plan: YogaRoutinePlan, localeIdentifier: String) -> [WatchYogaPoseListRow] {
        plan.steps.enumerated().map { index, step in
            WatchYogaPoseListRow(index: index, name: step.pose.text(for: localeIdentifier).name)
        }
    }
}

/// The routine clock behind the open pose list. It runs on wall-clock time, so
/// skipped seconds are caught up at the next pose or when the list closes.
public enum WatchYogaPoseListClock {
    public static func appliesTime(listIsOpen: Bool, elapsed: Int, remainingInPose: Int) -> Bool {
        !listIsOpen || elapsed >= remainingInPose
    }
}

/// Every pose photo has the same height; only its width follows the photo.
public enum WatchYogaPoseImageLayout {
    public static let height: Double = 76
    /// Shape of the placeholder when there is no photo.
    public static let fallbackAspect: Double = 4.0 / 3.0

    public static func width(imageWidth: Double, imageHeight: Double, available: Double) -> Double {
        let aspect = imageWidth > 0 && imageHeight > 0 ? imageWidth / imageHeight : fallbackAspect
        return min(height * aspect, max(1, available))
    }
}
