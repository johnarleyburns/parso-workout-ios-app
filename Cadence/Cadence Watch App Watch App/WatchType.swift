import SwiftUI

/// The Watch's complete type vocabulary. Values/headlines use `title`,
/// actions/names use `bodySemibold`, prose uses `body`, metadata uses
/// `caption`; `WatchMetricText` is the only display exception.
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

/// Large numeric value that scales with Dynamic Type. The default base is
/// 44 pt; live numbers may step down to 36 or 30, and compact countdowns can
/// lower `minBaseSize` for a smaller size relative to largeTitle. Prose never
/// shrinks.
struct WatchMetricText: View {
    let text: String
    var baseSize: CGFloat = 44
    var minBaseSize: CGFloat = 30
    @ScaledMetric(relativeTo: .largeTitle) private var scaledSize: CGFloat = 44

    var body: some View {
        let size = scaledSize * (min(44, max(minBaseSize, baseSize)) / 44)
        Text(verbatim: text)
            .font(.system(size: size, weight: .bold, design: .rounded).monospacedDigit())
    }
}
