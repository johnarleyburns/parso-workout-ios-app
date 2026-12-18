import Foundation

/// Expansion state for a list of rows that reveal a photo. "Expand all" turns
/// the list into a visual walkthrough; toggling one row collapses just that
/// row and leaves the rest of the list intact. The generic key keeps the same
/// behavior for Yoga steps (`Int`) and exercise rows (`UUID`/`String`).
public struct RowExpansion<ID: Hashable & Sendable>: Equatable, Sendable {
    public private(set) var expandedIDs: Set<ID>

    public init(expandedIDs: Set<ID> = []) {
        self.expandedIDs = expandedIDs
    }

    public func isExpanded(_ id: ID) -> Bool {
        expandedIDs.contains(id)
    }

    public mutating func toggle(_ id: ID) {
        if expandedIDs.contains(id) {
            expandedIDs.remove(id)
        } else {
            expandedIDs.insert(id)
        }
    }

    public mutating func expandAll(_ ids: [ID]) {
        expandedIDs.formUnion(ids)
    }

    public mutating func collapseAll() {
        expandedIDs.removeAll()
    }

    /// An empty list is never "all expanded": the control stays on
    /// "Expand all" so the label always matches what a tap will do.
    public func isAllExpanded(_ ids: [ID]) -> Bool {
        guard !ids.isEmpty else { return false }
        return Set(ids).isSubset(of: expandedIDs)
    }
}

public extension RowExpansion where ID == Int {
    /// Back-compat alias for the Yoga overview's original state name.
    var expandedStepIDs: Set<Int> { expandedIDs }
}
