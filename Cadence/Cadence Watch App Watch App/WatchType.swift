import SwiftUI

/// The Watch's complete type vocabulary: exactly three sizes. Titles use the
/// large role, explanatory copy uses body, and metadata uses caption. Views
/// must not introduce a fourth size or shrink text to fit.
enum WatchType {
    static let title = Font.title3.weight(.bold)
    static let titleSemibold = Font.title3.weight(.semibold)
    static let body = Font.footnote
    static let bodySemibold = Font.footnote.weight(.semibold)
    static let bodyBold = Font.footnote.weight(.bold)
    static let caption = Font.caption2
    static let captionSemibold = Font.caption2.weight(.semibold)
    static let captionBold = Font.caption2.weight(.bold)
}


/// Large numeric value that scales with Dynamic Type. This is the one display
/// role reserved for BPM/timers; regular copy uses the three WatchType roles.
struct WatchMetricText: View {
    let text: String
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 44

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: size, weight: .bold, design: .rounded).monospacedDigit())
    }
}
