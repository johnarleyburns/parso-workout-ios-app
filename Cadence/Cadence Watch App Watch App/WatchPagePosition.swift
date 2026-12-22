import SwiftUI

/// Index/count of the active Watch pager page, shared with the status-row
/// heading and accessibility label.
struct WatchPagePosition: Equatable {
    let current: Int
    let count: Int
}

private struct WatchPagePositionKey: EnvironmentKey {
    static let defaultValue: WatchPagePosition? = nil
}

extension EnvironmentValues {
    var watchPagePosition: WatchPagePosition? {
        get { self[WatchPagePositionKey.self] }
        set { self[WatchPagePositionKey.self] = newValue }
    }
}
