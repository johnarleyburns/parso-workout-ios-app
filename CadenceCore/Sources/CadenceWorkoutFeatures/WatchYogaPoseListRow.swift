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
