import SwiftUI
import CadencePhoneFeatures

/// Adaptive page container for phone/tablet dashboards and reading surfaces.
/// Width decisions come from `DashboardLayoutPolicy`; accessibility sizes
/// always collapse to one column.
struct CadenceAdaptivePage<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let content: (DashboardLayoutPolicy.Layout) -> Content

    init(@ViewBuilder content: @escaping (DashboardLayoutPolicy.Layout) -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = DashboardLayoutPolicy.resolve(
                availableWidth: proxy.size.width,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            content(layout)
                .frame(maxWidth: layout.insideWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.pagePadding)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
    }
}

/// Two-column dashboard/master-detail helper: 840+ uses the policy split,
/// below or at accessibility sizes stacks in one column.
struct CadenceAdaptiveSplit<Leading: View, Detail: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let leading: () -> Leading
    private let detail: () -> Detail

    init(@ViewBuilder leading: @escaping () -> Leading,
         @ViewBuilder detail: @escaping () -> Detail) {
        self.leading = leading
        self.detail = detail
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = DashboardLayoutPolicy.resolve(
                availableWidth: proxy.size.width,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            if layout.columns == 2, let leadingWidth = layout.leadingWidth {
                HStack(alignment: .top, spacing: layout.columnGap) {
                    leading().frame(width: leadingWidth)
                    detail().frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(width: layout.insideWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.pagePadding)
            } else {
                VStack(alignment: .leading, spacing: 20) {
                    leading()
                    detail()
                }
                .frame(maxWidth: layout.insideWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.pagePadding)
            }
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
    }
}
