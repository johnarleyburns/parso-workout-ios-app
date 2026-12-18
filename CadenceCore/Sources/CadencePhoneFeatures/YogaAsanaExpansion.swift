import Foundation

/// Expansion state for the asana list on the routine overview. "Expand all"
/// turns the list into a pose-poster walkthrough; toggling one asana collapses
/// just that asana and leaves the rest of the overview intact.
public typealias YogaAsanaExpansion = RowExpansion<Int>
