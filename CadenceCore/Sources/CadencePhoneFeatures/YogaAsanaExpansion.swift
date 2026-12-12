import Foundation

/// Expansion state for the asana list on the routine overview. "Expand all"
/// turns the list into a pose-poster walkthrough; toggling one asana collapses
/// just that asana and leaves the rest of the overview intact.
public struct YogaAsanaExpansion: Equatable, Sendable {
    public private(set) var expandedStepIDs: Set<Int>

    public init(expandedStepIDs: Set<Int> = []) {
        self.expandedStepIDs = expandedStepIDs
    }

    public func isExpanded(_ stepID: Int) -> Bool {
        expandedStepIDs.contains(stepID)
    }

    public mutating func toggle(_ stepID: Int) {
        if expandedStepIDs.contains(stepID) {
            expandedStepIDs.remove(stepID)
        } else {
            expandedStepIDs.insert(stepID)
        }
    }

    public mutating func expandAll(_ stepIDs: [Int]) {
        expandedStepIDs.formUnion(stepIDs)
    }

    public mutating func collapseAll() {
        expandedStepIDs.removeAll()
    }

    /// An empty routine is never "all expanded": the control stays on
    /// "Expand all" so the label always matches what a tap will do.
    public func isAllExpanded(_ stepIDs: [Int]) -> Bool {
        guard !stepIDs.isEmpty else { return false }
        return Set(stepIDs).isSubset(of: expandedStepIDs)
    }
}
