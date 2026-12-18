import SwiftUI

/// Scopes the contribution prompt's spring transition to the toast itself.
/// Attaching `.animation` to the whole dashboard let every menu and refresh
/// inherit a spring transaction whenever the prompt toggled.
struct HomeContributionToastHost: View {
    let isPresented: Bool
    let onSupport: () -> Void
    let onLater: () -> Void
    let onNever: () -> Void

    var body: some View {
        ZStack {
            if isPresented {
                ContributionToast(
                    onSupport: onSupport,
                    onLater: onLater,
                    onNever: onNever)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: isPresented)
        .allowsHitTesting(isPresented)
    }
}
