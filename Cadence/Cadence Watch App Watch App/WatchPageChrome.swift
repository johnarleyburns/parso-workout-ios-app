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

    var body: some View {
        Text(title)
            .font(WatchType.bodySemibold)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: alignment)
            .accessibilityAddTraits(.isHeader)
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
                .font(WatchType.captionSemibold)
                .frame(minWidth: 44, minHeight: minimumHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}
