import SwiftUI

/// A lightweight horizontal swipe action for cards and rows that are not inside
/// a `List`. Swiping left reveals a trailing red delete action; the caller still
/// owns the confirmation and the actual removal.
private struct SwipeToDeleteModifier: ViewModifier {
    let enabled: Bool
    let accessibilityLabel: String
    let action: () -> Void

    @State private var offset: CGFloat = 0
    @State private var revealed = false
    private let actionWidth: CGFloat = 84

    func body(content: Content) -> some View {
        if !enabled {
            content
        } else {
            ZStack(alignment: .trailing) {
                content
                    .offset(x: offset)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 20)
                            .onChanged { value in
                                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                                let base = revealed ? -actionWidth : 0
                                offset = max(-actionWidth, min(0, base + value.translation.width))
                            }
                            .onEnded { value in
                                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                                let base = revealed ? -actionWidth : 0
                                let proposed = base + value.translation.width
                                withAnimation(.snappy(duration: 0.2)) {
                                    revealed = proposed < -actionWidth / 2
                                    offset = revealed ? -actionWidth : 0
                                }
                            }
                    )

                if offset < 0 {
                    Button {
                        action()
                        close()
                    } label: {
                        Image(systemName: "trash")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.onAccent)
                            .frame(width: actionWidth)
                            .frame(maxHeight: .infinity)
                            .background(CadenceTheme.destructive)
                    }
                    .buttonStyle(.plain)
                    .offset(x: actionWidth + offset)
                    .accessibilityLabel(Text(accessibilityLabel))
                    .accessibilityIdentifier("swipeDelete.action")
                }
            }
            .clipped()
            .onChange(of: enabled) { _, isEnabled in
                if !isEnabled { close() }
            }
        }
    }

    private func close() {
        withAnimation(.snappy(duration: 0.2)) {
            revealed = false
            offset = 0
        }
    }
}

extension View {
    /// Swipe left to reveal a delete action. Disabled surfaces keep their normal
    /// gestures; the caller decides when deletion is allowed.
    func swipeToDelete(enabled: Bool = true,
                       accessibilityLabel: String = String(localized: "Delete"),
                       action: @escaping () -> Void) -> some View {
        modifier(SwipeToDeleteModifier(enabled: enabled,
                                      accessibilityLabel: accessibilityLabel,
                                      action: action))
    }
}
