import CadenceCore
import Foundation

/// Every phase of an interval workout in order, marked done, current or still
/// to come. A skipped phase counts as done.
public struct IntervalPhaseChecklist: Equatable, Sendable {
    public enum Status: Equatable, Sendable { case done, current, upcoming }

    public struct Row: Equatable, Sendable, Identifiable {
        /// Position in the plan.
        public let id: Int
        public let kind: IntervalPhaseKind
        public let title: String
        public let duration: TimeInterval
        public let status: Status
    }

    public let rows: [Row]
    public var doneCount: Int { rows.filter { $0.status == .done }.count }
    public var currentRowID: Int? { rows.first { $0.status == .current }?.id }

    /// `currentIndex` is nil once the workout is complete.
    public init(plan: IntervalPlan, currentIndex: Int?) {
        let rounds = plan.workRounds
        var round = 0
        rows = plan.phases.enumerated().map { index, phase in
            var title = phase.label
            if phase.kind == .work {
                round += 1
                // Boxing rounds are already numbered.
                if rounds > 1, !title.contains(where: \.isNumber) { title += " \(round)/\(rounds)" }
            }
            let status: Status = switch currentIndex {
            case nil: .done
            case let current? where index < current: .done
            case let current? where index == current: .current
            default: .upcoming
            }
            return Row(id: index, kind: phase.kind, title: title, duration: phase.duration, status: status)
        }
    }
}
