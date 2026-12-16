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
/// 44 pt; live numbers may step down to 36 or 30 only, each relative to
/// largeTitle. Prose never shrinks.
struct WatchMetricText: View {
    let text: String
    let baseSize: CGFloat
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat

    init(text: String, baseSize: CGFloat = 44) {
        self.text = text
        self.baseSize = baseSize
        _size = ScaledMetric(wrappedValue: baseSize, relativeTo: .largeTitle)
    }

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: size, weight: .bold, design: .rounded).monospacedDigit())
    }
}
