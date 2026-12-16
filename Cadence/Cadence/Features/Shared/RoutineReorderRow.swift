import SwiftUI
import CadenceCore

/// Explicit up/down chevrons for reordering routine exercises or yoga poses.
/// The editors no longer depend on a separate Edit-mode toolbar button to
/// reveal drag handles.
struct RoutineReorderRow<Content: View>: View {
    let canMoveUp: Bool
    let canMoveDown: Bool
    let moveUpIdentifier: String
    let moveDownIdentifier: String
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                        .cadenceFont(.captionSemibold)
                        .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canMoveUp)
                .opacity(canMoveUp ? 1 : 0.3)
                .accessibilityLabel(Text("Move up"))
                .accessibilityIdentifier(moveUpIdentifier)
                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                        .cadenceFont(.captionSemibold)
                        .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canMoveDown)
                .opacity(canMoveDown ? 1 : 0.3)
                .accessibilityLabel(Text("Move down"))
                .accessibilityIdentifier(moveDownIdentifier)
            }
        }
    }
}

func moveIdentifiedElement<T: Identifiable>(_ array: inout [T], id: T.ID, by offset: Int) {
    guard let index = array.firstIndex(where: { $0.id == id }) else { return }
    let destination = index + offset
    guard array.indices.contains(destination) else { return }
    array.swapAt(index, destination)
}
