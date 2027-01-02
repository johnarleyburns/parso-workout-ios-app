import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// View-layer mapping of `AssessmentTrend` to SwiftUI `Color`/SF Symbols. The
// pure `AssessmentDisplay` formatting lives in `CadenceFeatures` (test-pyramid
// Phase 1); only the presentation tint/symbol stays here.
extension AssessmentTrend {
    var symbol: String {
        switch self {
        case .improved: return "arrow.up.right"
        case .declined: return "arrow.down.right"
        case .unchanged: return "equal"
        case .single: return "circle"
        }
    }
    var tint: Color {
        switch self {
        case .improved: return CadenceTheme.positiveText
        case .declined: return CadenceTheme.attentionText
        case .unchanged, .single: return CadenceTheme.textSecondary
        }
    }
    var label: String {
        switch self {
        case .improved: return String(localized: "Improving")
        case .declined: return String(localized: "Down")
        case .unchanged: return String(localized: "Holding")
        case .single: return String(localized: "Baseline")
        }
    }
}
