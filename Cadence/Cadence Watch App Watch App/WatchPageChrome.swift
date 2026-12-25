import SwiftUI
import WatchKit
import CadenceWorkoutFeatures

/// One compact, centered title row shared by every page of the live workout
/// pager. The system navigation bar is hidden there: per-page navigation bars
/// and toolbars reserved different heights, so swiping to BPM or Find Exercise
/// made the content jump. This header keeps one stable top row and leaves the
/// system wall clock where watchOS owns it.
struct WatchPageHeader<Leading: View, Trailing: View>: View {
    let title: LocalizedStringKey
    let leading: Leading
    let trailing: Trailing

    init(title: LocalizedStringKey,
         @ViewBuilder leading: () -> Leading,
         @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        ZStack {
            WatchPageTitle(title: title, alignment: .center)
            HStack(spacing: 2) {
                leading
                Spacer(minLength: 0)
                trailing
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 2)
    }
}

/// Shared title typography for both single-row and stacked page headers.
private struct WatchPageTitle: View {
    let title: LocalizedStringKey
    let alignment: Alignment
    @Environment(\.watchPagePosition) private var pagePosition

    var body: some View {
        Text(title)
            .watchBodySemibold()
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: alignment)
            .accessibilityLabel(pageHeadingLabel)
            .accessibilityAddTraits(.isHeader)
    }

    private var pageHeadingLabel: Text {
        guard let pagePosition else { return Text(title) }
        return Text(title)
            + Text(verbatim: " · ")
            + Text("\(pagePosition.current + 1) of \(pagePosition.count)")
    }
}

/// Two-row header for the Set Card: the title sits alone at the very top
/// left, and the leading/trailing controls share a second row underneath.
/// Keeping controls out of the title row prevents them crowding or covering
/// "Workout" on the narrowest watches.
struct WatchStackedPageHeader<Leading: View, Trailing: View>: View {
    let title: LocalizedStringKey
    let leading: Leading
    let trailing: Trailing

    init(title: LocalizedStringKey,
         @ViewBuilder leading: () -> Leading,
         @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WatchPageTitle(title: title, alignment: .leading)
            HStack(spacing: 2) {
                leading
                Spacer(minLength: 0)
                trailing
            }
        }
        .padding(.horizontal, 2)
    }
}

extension WatchPageHeader where Leading == EmptyView, Trailing == EmptyView {
    init(title: LocalizedStringKey) {
        self.init(title: title, leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension WatchPageHeader where Trailing == EmptyView {
    init(title: LocalizedStringKey,
         @ViewBuilder leading: () -> Leading) {
        self.init(title: title, leading: leading, trailing: { EmptyView() })
    }
}

/// Compact header button.
struct WatchHeaderButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let identifier: String
    var minimumHeight: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .watchCaptionSemibold()
                .frame(minWidth: 44, minHeight: minimumHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}

/// Noninteractive pager dots in the parent bottom safeAreaInset. Fixed 14 pt
/// strip; hidden from VoiceOver because the page heading carries the position.
struct WatchPageIndex: View {
    let current: Int
    let count: Int

    var body: some View {
        if count > 1 {
            HStack(spacing: 5) {
                ForEach(0..<count, id: \.self) { index in
                    Circle()
                        .fill(index == current ? Color.white : Color(red: 0x78 / 255, green: 0x78 / 255, blue: 0x80 / 255))
                        .frame(width: 4, height: 4)
                }
            }
            .frame(height: 14)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    /// One noninteractive page index in the parent bottom safeAreaInset. Never
    /// mount a second index inside a child page.
    func watchPageIndex(current: Int, count: Int) -> some View {
        overlay(alignment: .bottom) {
            WatchPageIndex(current: current, count: count)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// Shared geometry for the Watch top row: every screen title is drawn in the
/// status-bar row on the same horizontal line as the system wall clock. The
/// trailing reserve keeps titles clear of the clock on the right.
extension VerticalAlignment {
    private enum WatchClockBaseline: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[.lastTextBaseline]
        }
    }

    /// Shared baseline for the status-row title and the upper-right clock.
    static let basealign = VerticalAlignment(WatchClockBaseline.self)
}

enum WatchTopRowLayout {
    static let clockReserve: CGFloat = 54
    static let fallbackHeight: CGFloat = 44
    /// Space under the baseline inside the 18 pt title box.
    static let titleDescent: CGFloat = 4.5

    /// Height that seats the title's baseline on the system clock's baseline.
    @MainActor static var titleRowHeight: CGFloat {
        CGFloat(WatchTickerPresentation.clockBaseline(
            screenHeight: Double(WKInterfaceDevice.current().screenBounds.height))) + titleDescent
    }

    /// How far a container (pager, navigation stack) pushed a page down from
    /// the top of the screen; the title moves back up by this much.
    /// Works both ways: a page outside a pager can also start above the screen
    /// edge, and its title then has to move down to reach the clock's line.
    static func drop(_ globalMinY: CGFloat) -> CGFloat {
        CGFloat(WatchTickerPresentation.titleDrop(pageTop: Double(globalMinY)))
    }

    static func topInset(_ reported: CGFloat) -> CGFloat {
        reported > 0 ? reported : fallbackHeight
    }

    /// Height of the row the system clock sits in, never the taller area a
    /// navigation bar reserves below it.
    @MainActor static func clockRowInset(_ reported: CGFloat) -> CGFloat {
        CGFloat(WatchTickerPresentation.clockRowHeight(
            reportedInset: Double(topInset(reported)),
            screenHeight: Double(WKInterfaceDevice.current().screenBounds.height)))
    }
}

enum WatchScreenTitleContent {
    case localized(LocalizedStringKey)
    case plain(String)
    case ticker(String, maxWidth: CGFloat)
    case alwaysTicker(String, maxWidth: CGFloat)
}

struct WatchBackLeading: View {
    let showsBack: Bool
    let action: () -> Void

    var body: some View {
        if showsBack {
            WatchBackButton(action: action)
        }
    }
}

struct WatchStatusRowHeader<Leading: View, Trailing: View>: View {
    let title: WatchScreenTitleContent
    /// Actions are routed to the bottom action bar by `WatchStatusRowScreen`.
    /// The header renders only the title, so nothing collides with the clock.
    let leading: Leading
    let trailing: Trailing

    var body: some View {
        HStack(alignment: .basealign, spacing: 0) {
            titleView
            Spacer(minLength: 0)
        }
            .padding(.leading, 8)
            .padding(.trailing, WatchTopRowLayout.clockReserve)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .alignmentGuide(.basealign) { dimensions in
                dimensions[.lastTextBaseline]
            }
    }

    @ViewBuilder
    private var titleView: some View {
        switch title {
        case .localized(let key):
            WatchAutoTickerTitle(source: .localized(key))
        case .plain(let text):
            WatchAutoTickerTitle(source: .plain(text))
        case .ticker(let text, let maxWidth):
            WatchTickerTitle(text: text, maxWidth: maxWidth)
        case .alwaysTicker(let text, let maxWidth):
            WatchTickerTitle(text: text, maxWidth: maxWidth, alwaysScroll: true)
        }
    }
}

/// Draws a screen's leading title in the status-bar row instead of the lower
/// navigation-bar row, and removes the empty navigation-bar strip so content
/// starts directly below the clock/title line. Top toolbar buttons are never
/// rendered in the header; any back/trailing actions become large bottom
/// buttons in a bottom safe-area bar so they are reachable with the thumb.
struct WatchStatusRowScreen<Content: View, Leading: View, Trailing: View>: View {
    let content: Content
    let title: WatchScreenTitleContent
    let leading: Leading
    let trailing: Trailing

    var body: some View {
        GeometryReader { proxy in
            // The title is placed by the screen, never by the taller area a
            // pager or hidden navigation bar reports.
            let drop = WatchTopRowLayout.drop(proxy.frame(in: .global).minY)
            let topInset = WatchTopRowLayout.clockRowInset(proxy.safeAreaInsets.top)
            ZStack(alignment: .topLeading) {
                content
                    .padding(.top, max(0, topInset - drop))
                    .frame(width: proxy.size.width, height: proxy.size.height,
                           alignment: .topLeading)
                WatchStatusRowHeader(title: title, leading: leading, trailing: trailing)
                    .frame(width: proxy.size.width, height: WatchTopRowLayout.titleRowHeight)
                    .offset(y: -drop)
                    // The title is drawn over the page and must never take its taps.
                    .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea(edges: .top)
        .navigationTitle("")
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct WatchScreenTitleTopModifier: ViewModifier {
    let title: WatchScreenTitleContent
    let showsBack: Bool
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content, title: title,
                             leading: WatchBackLeading(showsBack: showsBack,
                                                       action: { dismiss() }),
                             trailing: EmptyView())
    }
}

private struct WatchScreenTitleWithTrailingModifier<Trailing: View>: ViewModifier {
    let title: WatchScreenTitleContent
    let showsBack: Bool
    let trailing: Trailing
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content, title: title,
                             leading: WatchBackLeading(showsBack: showsBack,
                                                       action: { dismiss() }),
                             trailing: trailing)
    }
}

private struct WatchScreenTitleWithBackModifier<Trailing: View>: ViewModifier {
    let title: WatchScreenTitleContent
    let enabled: Bool
    let onBack: () -> Void
    let trailing: Trailing
    let showsTrailing: Bool

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content, title: title,
                             leading: WatchBackLeading(showsBack: enabled,
                                                       action: onBack),
                             trailing: trailing)
    }
}

private struct WatchScreenTitleWithLeadingModifier<Leading: View>: ViewModifier {
    let title: WatchScreenTitleContent
    let leading: Leading

    func body(content: Content) -> some View {
        WatchStatusRowScreen(content: content, title: title,
                             leading: leading,
                             trailing: EmptyView())
    }
}

extension View {
    /// Screen title drawn on the status-bar row, aligned with the system clock.
    /// Root pager pages opt out of the automatic back with `showsBack: false`.
    func watchScreenTitle(_ title: LocalizedStringKey, showsBack: Bool = true) -> some View {
        modifier(WatchScreenTitleTopModifier(title: .localized(title), showsBack: showsBack))
    }

    /// For text already in the person's language. The label keeps a plain literal
    /// from landing here, where it would stay English.
    func watchScreenTitle(verbatim title: String, showsBack: Bool = true) -> some View {
        modifier(WatchScreenTitleTopModifier(title: .plain(title), showsBack: showsBack))
    }

    /// Requires the explicit `showsBack:` argument so trailing-closure calls
    /// without it keep resolving to the custom-leading overload above.
    func watchScreenTitle<Trailing: View>(_ title: String, showsBack: Bool,
                                         @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(WatchScreenTitleWithTrailingModifier(title: .plain(title),
                                                      showsBack: showsBack,
                                                      trailing: trailing()))
    }

    func watchScreenTitle<Leading: View>(_ title: String,
                                         @ViewBuilder leading: () -> Leading) -> some View {
        modifier(WatchScreenTitleWithLeadingModifier(title: .plain(title),
                                                     leading: leading()))
    }

    func watchScreenTitleWithBack(_ title: String, enabled: Bool,
                                  onBack: @escaping () -> Void) -> some View {
        modifier(WatchScreenTitleWithBackModifier(title: .plain(title),
                                                  enabled: enabled,
                                                  onBack: onBack,
                                                  trailing: EmptyView(),
                                                  showsTrailing: false))
    }

    func watchScreenTitleWithBack<Trailing: View>(_ title: String, enabled: Bool,
                                                  onBack: @escaping () -> Void,
                                                  @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(WatchScreenTitleWithBackModifier(title: .plain(title),
                                                  enabled: enabled,
                                                  onBack: onBack,
                                                  trailing: trailing(),
                                                  showsTrailing: !(Trailing.self == EmptyView.self)))
    }
}
