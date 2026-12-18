import SwiftUI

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

struct WatchPagePosition: Equatable {
    let current: Int
    let count: Int
}

private struct WatchPagePositionKey: EnvironmentKey {
    static let defaultValue: WatchPagePosition? = nil
}

extension EnvironmentValues {
    var watchPagePosition: WatchPagePosition? {
        get { self[WatchPagePositionKey.self] }
        set { self[WatchPagePositionKey.self] = newValue }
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

/// Compact header button: a 28 pt visual row with a 32 pt touch target.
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
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}

/// Noninteractive pager dots in the parent bottom safeAreaInset. Fixed 14 pt
/// strip, 4 pt dots with 5 pt gaps; hidden from VoiceOver because the page
/// heading carries the localized current page name and position.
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
    
/// Swipeable, full-height pager built on a horizontal ScrollView so no hidden
/// page-indicator safe area steals vertical space from the pages.
struct WatchPager<Selection: Hashable, Content: View>: View {
    @Binding var selection: Selection
    let content: () -> Content

    init(selection: Binding<Selection>, @ViewBuilder content: @escaping () -> Content) {
        _selection = selection
        self.content = content
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                content()
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: Binding<Selection?>(
            get: { selection },
            set: { if let value = $0 { selection = value } }))
        .scrollIndicators(.hidden)
    }
}

extension View {
    func watchPagerPage() -> some View {
        containerRelativeFrame([.horizontal, .vertical])
    }
}

/// One noninteractive page index in the parent bottom safeAreaInset. Never
    /// mount a second index inside a child page.
    func watchPageIndex(current: Int, count: Int) -> some View {
        safeAreaInset(edge: .bottom) {
            WatchPageIndex(current: current, count: count)
                .background(WatchTone.canvas)
        }
    }
}

/// Cladiron Watch v4 compact screen title: small white bold title at the top
/// left on the same row as the wall clock, matching every mockup page header.
/// Rendered as a leading toolbar item so it occupies the navigation bar row
/// instead of reserving an extra header strip below it.
private struct WatchCompactScreenTitle: View {
    let title: Text

    var body: some View {
        title
            .watchBodySemibold()
            .foregroundStyle(WatchTone.primary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct WatchScreenTitleTopModifier: ViewModifier {
    let title: Text

    func body(content: Content) -> some View {
        content
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WatchCompactScreenTitle(title: title)
                }
            }
    }
}

private struct WatchScreenTitleWithBackModifier: ViewModifier {
    let title: Text
    let enabled: Bool
    let onBack: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content
                .navigationTitle("")
                .navigationBarBackButtonHidden(true)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        HStack(spacing: 4) {
                            WatchBackButton(action: onBack)
                            WatchCompactScreenTitle(title: title)
                        }
                    }
                }
        } else {
            content.navigationTitle("")
        }
    }
}

private struct WatchScreenTitleWithLeadingModifier<Leading: View>: ViewModifier {
    let title: Text
    let leading: Leading

    func body(content: Content) -> some View {
        content
            .navigationTitle("")
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 4) {
                        leading
                        WatchCompactScreenTitle(title: title)
                    }
                }
            }
    }
}

extension View {
    func watchScreenTitle(_ title: LocalizedStringKey) -> some View {
        modifier(WatchScreenTitleTopModifier(title: Text(title)))
    }

    func watchScreenTitle(_ title: String) -> some View {
        modifier(WatchScreenTitleTopModifier(title: Text(verbatim: title)))
    }

    func watchScreenTitle<Leading: View>(_ title: String,
                                         @ViewBuilder leading: () -> Leading) -> some View {
        modifier(WatchScreenTitleWithLeadingModifier(title: Text(verbatim: title),
                                                     leading: leading()))
    }

    func watchScreenTitleWithBack(_ title: String, enabled: Bool,
                                  onBack: @escaping () -> Void) -> some View {
        modifier(WatchScreenTitleWithBackModifier(title: Text(verbatim: title),
                                                  enabled: enabled, onBack: onBack))
    }
}
