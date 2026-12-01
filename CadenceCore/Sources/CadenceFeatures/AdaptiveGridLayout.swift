import Foundation

/// Shared two-column policy for catalog and equipment lists. Accessibility
/// Dynamic Type always returns to one column so enlarged labels keep the full
/// width; the regular iPad canvas otherwise shows two equal columns.
public enum AdaptiveGridLayout {
    public static func columnCount(isRegularWidth: Bool,
                                   isAccessibilitySize: Bool) -> Int {
        isRegularWidth && !isAccessibilitySize ? 2 : 1
    }

    /// Splits ordered items into row chunks without padding. Views use the
    /// short final row's remaining width for empty space, so the source order
    /// stays intact and accessibility traversal remains row-major.
    public static func rows<Element>(_ items: [Element], columns: Int) -> [[Element]] {
        let width = max(1, columns)
        guard width > 1 else { return items.map { [$0] } }
        return stride(from: 0, to: items.count, by: width).map {
            Array(items[$0..<min($0 + width, items.count)])
        }
    }
}
