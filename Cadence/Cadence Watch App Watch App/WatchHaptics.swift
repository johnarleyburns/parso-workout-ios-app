import WatchKit

enum WatchHaptics {
    static func tap() {
        WKInterfaceDevice.current().play(.click)
    }

    /// A mile or kilometer is done; distinct from a button press.
    static func split() {
        WKInterfaceDevice.current().play(.directionUp)
    }

    static func success() {
        WKInterfaceDevice.current().play(.success)
    }

    static func failure() {
        WKInterfaceDevice.current().play(.failure)
    }

    static func delete() {
        WKInterfaceDevice.current().play(.failure)
    }
}
