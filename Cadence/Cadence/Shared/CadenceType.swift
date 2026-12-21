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

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: size, weight: weight, design: design).monospacedDigit())
            .tracking(tracking)
    }
}


/// View-side role mapper so screens do not scatter raw `.font(...)` calls.
/// The actual font construction remains centralized in this token file.
enum CadenceFontRole {
    case display, title, body, bodyMedium, bodySemibold, caption, captionMedium, captionSemibold
    case primaryAction, sectionLabel
    case bodyMonospaced, bodySemiboldMonospaced, captionMonospaced
    case captionSemiboldMonospaced, titleMonospaced
}

extension View {
    @ViewBuilder
    func cadenceFont(_ role: CadenceFontRole) -> some View {
        switch role {
        case .display: font(CadenceType.display)
        case .title: font(CadenceType.title)
        case .body: font(CadenceType.body)
        case .bodyMedium: font(CadenceType.bodyMedium)
        case .bodySemibold: font(CadenceType.bodySemibold)
        case .caption: font(CadenceType.caption)
        case .captionMedium: font(CadenceType.captionMedium)
        case .captionSemibold: font(CadenceType.captionSemibold)
        case .primaryAction: font(CadenceType.primaryAction)
        case .sectionLabel: font(CadenceType.sectionLabel)
        case .bodyMonospaced: font(CadenceType.body.monospacedDigit())
        case .bodySemiboldMonospaced: font(CadenceType.bodySemibold.monospacedDigit())
        case .captionMonospaced: font(CadenceType.caption.monospacedDigit())
        case .captionSemiboldMonospaced: font(CadenceType.captionSemibold.monospacedDigit())
        case .titleMonospaced: font(CadenceType.title.monospacedDigit())
        }
    }
}
