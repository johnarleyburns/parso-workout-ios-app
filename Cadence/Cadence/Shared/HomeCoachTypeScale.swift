import SwiftUI

extension DynamicTypeSize {
    /// Numeric scale used only for synchronous Today slot reservation. The
    /// system still lays out and scales every actual font.
    var homeCoachScale: Double {
        switch self {
        case .xSmall: return 0.82
        case .small: return 0.88
        case .medium: return 0.94
        case .large: return 1.0
        case .xLarge: return 1.12
        case .xxLarge: return 1.23
        case .xxxLarge: return 1.35
        case .accessibility1: return 1.6
        case .accessibility2: return 1.85
        case .accessibility3: return 2.1
        case .accessibility4: return 2.4
        case .accessibility5: return 2.7
        @unknown default: return 1.0
        }
    }
}
