import SwiftUI
import WatchKit
import CadenceCore
import CadenceWorkoutFeatures

private struct WatchTickerWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Leading toolbar title that scrolls as a tickertape when it is wider than
/// the safe leading space, keeping the clock on the right untouched. With
/// Reduce Motion it stands still and ends in an ellipsis.
struct WatchTickerTitle: View {
    let text: String
    let maxWidth: CGFloat
    var alwaysScroll = false
    @Environment(\.watchTickerPaused) private var isPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var textWidth: CGFloat = 0
    @State private var start = Date()

    private var needsScroll: Bool {
        !reduceMotion && (alwaysScroll || WatchTickerPresentation.needsScroll(textWidth: Double(textWidth),
                                                                              available: Double(maxWidth)))
    }

    var body: some View {
        Group {
            if needsScroll {
                TimelineView(.animation(minimumInterval: 0.1, paused: isPaused)) { context in
                    let offset = WatchTickerPresentation.offset(
                        elapsed: context.date.timeIntervalSince(start),
                        textWidth: Double(textWidth),
                        available: Double(maxWidth),
                        alwaysScroll: alwaysScroll)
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
            .fixedSize(horizontal: !reduceMotion, vertical: false)
    }
}

enum WatchAutoTickerSource {
    case localized(LocalizedStringKey)
    case plain(String)
}

/// Measures its actual leading toolbar space and scrolls only when the title
/// overflows, so every Watch screen title behaves like a tickertape when long.
struct WatchAutoTickerTitle: View {
    let source: WatchAutoTickerSource
    var alwaysScroll = false
    var color: Color = WatchTone.primary
    var isHeader = true
    @Environment(\.watchTickerPaused) private var isPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var textWidth: CGFloat = 0
    @State private var start = Date()

    var body: some View {
        GeometryReader { proxy in
            let available = max(1, proxy.size.width)
            Group {
                if !reduceMotion && (alwaysScroll || WatchTickerPresentation.needsScroll(textWidth: Double(textWidth),
                                                                                         available: Double(available))) {
                    TimelineView(.animation(minimumInterval: 0.1, paused: isPaused)) { context in
                        label
                            .offset(x: CGFloat(WatchTickerPresentation.offset(
                                elapsed: context.date.timeIntervalSince(start),
                                textWidth: Double(textWidth),
                                available: Double(available),
                                alwaysScroll: alwaysScroll)))
                    }
                } else {
                    label
                }
            }
            .frame(width: available, height: 18, alignment: .leading)
            .clipped()
            .background(measurement)
        }
        .frame(height: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isHeader ? .isHeader : [])
        .onPreferenceChange(WatchTickerWidthKey.self) { width in
            textWidth = width
        }
    }

    @ViewBuilder
    private var label: some View {
        switch source {
        case .localized(let title):
            Text(title)
                .watchBodySemibold()
                .foregroundStyle(color)
                .lineLimit(1)
                .fixedSize(horizontal: !reduceMotion, vertical: false)
        case .plain(let text):
            Text(verbatim: text)
                .watchBodySemibold()
                .foregroundStyle(color)
                .lineLimit(1)
                .fixedSize(horizontal: !reduceMotion, vertical: false)
        }
    }

    private var measurement: some View {
        label
            .hidden()
            .fixedSize()
            .background(GeometryReader { proxy in
                Color.clear.preference(key: WatchTickerWidthKey.self,
                                       value: proxy.size.width)
            })
    }

    private var accessibilityLabel: Text {
        switch source {
        case .localized(let title): return Text(title)
        case .plain(let text): return Text(verbatim: text)
        }
    }
}

private struct WatchTickerScreenTitleModifier<Trailing: View>: ViewModifier {
    let title: String
    let showsBack: Bool
    let maxWidth: CGFloat
    let trailing: Trailing
    let showsTrailing: Bool
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content,
                             title: .ticker(title, maxWidth: maxWidth),
                             leading: WatchBackLeading(showsBack: showsBack,
                                                       action: { dismiss() }),
                             trailing: trailing)
    }
}

extension EnvironmentValues {
    /// Stops the tickertape while something covers it.
    @Entry var watchTickerPaused = false
}

private struct WatchAlwaysTickerScreenTitleModifier: ViewModifier {
    let title: String
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content,
                             title: .alwaysTicker(title, maxWidth: maxWidth),
                             leading: EmptyView(),
                             trailing: EmptyView())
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
            maxWidth: WatchTickerToolbarWidth.width(showsBack: false, hasTrailing: false),
            trailing: EmptyView(),
            showsTrailing: false))
    }

    func watchScreenTitle<Trailing: View>(ticker title: String, showsBack: Bool = true,
                                          @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(WatchTickerScreenTitleModifier(
            title: title,
            showsBack: showsBack,
            maxWidth: WatchTickerToolbarWidth.width(showsBack: false, hasTrailing: false),
            trailing: trailing(),
            showsTrailing: !(Trailing.self == EmptyView.self)))
    }

    /// Leading status-row title that always scrolls as a tickertape, even when
    /// the text fits (used by the active Yoga pose name).
    func watchScreenTitle(alwaysTicker title: String) -> some View {
        modifier(WatchAlwaysTickerScreenTitleModifier(
            title: title,
            maxWidth: CGFloat(WatchTickerPresentation.clockRowWidth(
                screenWidth: Double(WKInterfaceDevice.current().screenBounds.width)))))
    }
}
