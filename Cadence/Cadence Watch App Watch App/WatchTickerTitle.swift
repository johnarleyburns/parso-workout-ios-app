import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

private struct WatchTickerWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Leading toolbar title that scrolls as a tickertape when it is wider than
/// the safe leading space, keeping the clock on the right untouched.
struct WatchTickerTitle: View {
    let text: String
    let maxWidth: CGFloat

    @State private var textWidth: CGFloat = 0
    @State private var start = Date()

    private var needsScroll: Bool {
        WatchTickerPresentation.needsScroll(textWidth: Double(textWidth),
                                            available: Double(maxWidth))
    }

    var body: some View {
        Group {
            if needsScroll {
                TimelineView(.periodic(from: .now, by: 0.1)) { context in
                    let offset = WatchTickerPresentation.offset(
                        elapsed: context.date.timeIntervalSince(start),
                        textWidth: Double(textWidth),
                        available: Double(maxWidth))
                    tickerText
                        .offset(x: CGFloat(offset))
                }
            } else {
                tickerText
            }
        }
        .frame(width: maxWidth, height: 18, alignment: .leading)
        .clipped()
        .background(
            Text(text)
                .watchBodySemibold()
                .lineLimit(1)
                .fixedSize()
                .hidden()
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: WatchTickerWidthKey.self,
                                           value: proxy.size.width)
                })
        )
        .onPreferenceChange(WatchTickerWidthKey.self) { width in
            textWidth = width
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
        .accessibilityAddTraits(.isHeader)
    }

    private var tickerText: some View {
        Text(text)
            .watchBodySemibold()
            .foregroundStyle(WatchTone.primary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

private struct WatchTickerScreenTitleModifier<Trailing: View>: ViewModifier {
    let title: String
    let showsBack: Bool
    let maxWidth: CGFloat
    let trailing: Trailing
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content,
                             title: .ticker(title, maxWidth: maxWidth),
                             leading: WatchBackLeading(showsBack: showsBack,
                                                       action: { dismiss() }),
                             trailing: trailing)
    }
}

private enum WatchTickerToolbarWidth {
    static func width(showsBack: Bool, hasTrailing: Bool) -> CGFloat {
        if hasTrailing {
            return CGFloat(showsBack
                ? WatchTickerPresentation.toolbarBackTrailingWidth
                : WatchTickerPresentation.toolbarTrailingWidth)
        }
        return CGFloat(showsBack
            ? WatchTickerPresentation.toolbarBackWidth
            : WatchTickerPresentation.toolbarWidth)
    }
}

extension View {
    /// Leading status-row title with ticker scrolling for long names.
    func watchScreenTitle(ticker title: String, showsBack: Bool = true) -> some View {
        modifier(WatchTickerScreenTitleModifier(
            title: title,
            showsBack: showsBack,
            maxWidth: WatchTickerToolbarWidth.width(showsBack: showsBack, hasTrailing: false),
            trailing: EmptyView()))
    }

    func watchScreenTitle<Trailing: View>(ticker title: String, showsBack: Bool = true,
                                          @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(WatchTickerScreenTitleModifier(
            title: title,
            showsBack: showsBack,
            maxWidth: WatchTickerToolbarWidth.width(showsBack: showsBack, hasTrailing: true),
            trailing: trailing()))
    }
}
