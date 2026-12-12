import SwiftUI
import CadencePhoneFeatures

/// The phone's complete type vocabulary. Content uses exactly three Dynamic
/// Type roles (title, body, caption); the metric display is reserved for the
/// live timer and share-card headline. New views must use these tokens, not a
/// raw `.font(.headline)`/`.font(.system(size:))` call.
enum CadenceType {
    /// Reserved for one large number (live timer / share metric).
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
}


/// A large metric value that scales with Dynamic Type instead of using a fixed
/// point size. Reserved for the live timer and the paused overlay.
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
