import CadenceFeatures
import Foundation

/// Rest completion is now an in-app timer plus haptic only. The old
/// `.alarm` case was removed because the system alarm sounded like an alarm
/// clock; legacy persisted/exported "alarm" values decode safely to
/// `.inAppOnly` so no user preference blocks launch.
public enum RestAlertMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case inAppOnly

    public var id: String { rawValue }
    public var displayName: String {
        #if os(Linux)
        "In app only"
        #else
        String(localized: "In app only", bundle: FeatureLocalization.bundle)
        #endif
    }

    public init?(rawValue: String) {
        // Preserve legacy data safely: anything unknown (including the removed
        // "alarm" value) falls back to the in-app-only behavior.
        self = .inAppOnly
    }
}
