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
            Text(title)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 2) {
                leading
                Spacer(minLength: 0)
                trailing
            }
        }
        .frame(minHeight: 24)
        .padding(.horizontal, 2)
    }
}

extension WatchPageHeader where Leading == EmptyView, Trailing == EmptyView {
    init(title: LocalizedStringKey) {
        self.init(title: title, leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension WatchPageHeader where Leading == EmptyView {
    init(title: LocalizedStringKey,
         @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, leading: { EmptyView() }, trailing: trailing)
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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}
