import SwiftUI

/// Shared Watch type-role modifiers. Keeping `.font` calls behind these
/// modifiers preserves the type scale while keeping per-view call sites small.
extension View {
    func watchTitle() -> some View { font(WatchType.title) }
    func watchTitleSemibold() -> some View { font(WatchType.titleSemibold) }
    func watchBody() -> some View { font(WatchType.body) }
    func watchBodySemibold() -> some View { font(WatchType.bodySemibold) }
    func watchBodyBold() -> some View { font(WatchType.bodyBold) }
    func watchCaption() -> some View { font(WatchType.caption) }
    func watchCaptionSemibold() -> some View { font(WatchType.captionSemibold) }
    func watchCaptionBold() -> some View { font(WatchType.captionBold) }
    func watchBodySemiboldMonospaced() -> some View { font(WatchType.bodySemibold.monospacedDigit()) }
    func watchBodyBoldMonospaced() -> some View { font(WatchType.bodyBold.monospacedDigit()) }
    func watchCaptionSemiboldMonospaced() -> some View { font(WatchType.captionSemibold.monospacedDigit()) }
    func watchCaptionBoldMonospaced() -> some View { font(WatchType.captionBold.monospaced()) }
    func watchTitleMonospaced() -> some View { font(WatchType.title.monospacedDigit()) }
}
