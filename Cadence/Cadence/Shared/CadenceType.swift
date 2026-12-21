import SwiftUI
import CadencePhoneFeatures

/// The phone's complete type vocabulary. Content uses exactly three Dynamic
/// Type roles (title, body, caption); the metric display is reserved for one
/// live value per screen.
enum CadenceType {
    /// Reserved for one large live number (timer / live metric).
    static let display = Font.system(
        size: CGFloat(LayoutMetrics.displayPointSize),
        weight: .bold,
        design: .rounded).monospacedDigit()
    static let title = Font.title2.weight(.bold)
    /// Compact colored summary number (Cardio done four-number grid).
    static let summaryMetric = Font.system(
        size: 34, weight: .bold, design: .rounded).monospacedDigit()
    /// Root screen title (§3: 34 pt bold).
    static let screenTitle = Font.largeTitle.weight(.bold)
    static let body = Font.body
    static let bodyMedium = Font.body.weight(.medium)
    static let bodySemibold = Font.body.weight(.semibold)
    static let caption = Font.caption
    static let captionMedium = Font.caption.weight(.medium)
    static let captionSemibold = Font.caption.weight(.semibold)
    /// Primary full-width action label (§3: 19–20 pt bold).
    static let primaryAction = Font.title3.weight(.bold)
    /// Uppercase section label (§3: 13 pt semibold).
    static let sectionLabel = Font.footnote.weight(.semibold)
}

/// A large metric value that scales with Dynamic Type instead of using a fixed
/// point size. Reserved for a live value or summary hero; tabular digits keep
/// changing numbers from shifting the layout.
struct CadenceMetricText: View {
    let text: String
    var weight: Font.Weight = .bold
    var design: Font.Design = .rounded
    var tracking: CGFloat = 0
    @ScaledMetric(relativeTo: .largeTitle) private var size =
        CGFloat(LayoutMetrics.displayPointSize)

    init(text: String, weight: Font.Weight = .bold, design: Font.Design = .rounded,
         tracking: CGFloat = 0, pointSize: Double? = nil) {
        self.text = text
        self.weight = weight
        self.design = design
        self.tracking = tracking
        _size = ScaledMetric(
            wrappedValue: CGFloat(pointSize ?? LayoutMetrics.displayPointSize),
            relativeTo: .largeTitle)
    }

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: size, weight: weight, design: design).monospacedDigit())
            .tracking(tracking)
    }
}


/// View-side role mapper so screens do not scatter raw `.font(...)` calls.
/// The actual font construction remains centralized in this token file.
enum CadenceFontRole {
    case display, title, screenTitle, summaryMetric, body, bodyMedium, bodySemibold, caption, captionMedium, captionSemibold
    case primaryAction, sectionLabel
    case bodyMonospaced, bodySemiboldMonospaced, captionMonospaced
    case captionSemiboldMonospaced, titleMonospaced

    var font: Font {
        switch self {
        case .display: return CadenceType.display
        case .title: return CadenceType.title
        case .screenTitle: return CadenceType.screenTitle
        case .summaryMetric: return CadenceType.summaryMetric
        case .body: return CadenceType.body
        case .bodyMedium: return CadenceType.bodyMedium
        case .bodySemibold: return CadenceType.bodySemibold
        case .caption: return CadenceType.caption
        case .captionMedium: return CadenceType.captionMedium
        case .captionSemibold: return CadenceType.captionSemibold
        case .primaryAction: return CadenceType.primaryAction
        case .sectionLabel: return CadenceType.sectionLabel
        case .bodyMonospaced: return CadenceType.body.monospacedDigit()
        case .bodySemiboldMonospaced: return CadenceType.bodySemibold.monospacedDigit()
        case .captionMonospaced: return CadenceType.caption.monospacedDigit()
        case .captionSemiboldMonospaced: return CadenceType.captionSemibold.monospacedDigit()
        case .titleMonospaced: return CadenceType.title.monospacedDigit()
        }
    }
}

extension View {
    func cadenceFont(_ role: CadenceFontRole) -> some View {
        font(role.font)
    }
}
