import Foundation
import CadenceFeatures

/// Progress → This week has two presentations only: the paired anatomy map or
/// the complete list. Front/Back are both visible on the map, so a separate
/// Back/Side selector is unnecessary.
public enum ProgressMuscleCoverageMode: String, CaseIterable, Sendable, Hashable, Identifiable {
    case map
    case list

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .map:
            return {
                #if os(Linux)
                "Map"
                #else
                String(localized: "Map", bundle: FeatureLocalization.bundle)
                #endif
            }()
        case .list:
            return {
                #if os(Linux)
                "List"
                #else
                String(localized: "List", bundle: FeatureLocalization.bundle)
                #endif
            }()
        }
    }
}
