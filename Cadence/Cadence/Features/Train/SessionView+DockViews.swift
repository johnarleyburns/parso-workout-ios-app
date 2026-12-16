import SwiftUI
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Pinned above the Pause/End bar. Shows the next set the check would log
/// (the rest pill replaces it while a rest is running).
struct NextUpDock: View {
    let presentation: NextUpDockPresenter.Presentation
    let tint: Color
    let onLog: () -> Void
    /// Tapping anywhere outside the Log Set button opens the normal Add Set
    /// sheet, so a full edit is one tap away instead of a hidden gesture.
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(presentation.title)
                        .cadenceFont(.bodySemibold)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(presentation.detail)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the Add Set sheet")
            Button(action: onLog) {
                Text(presentation.buttonTitle)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.onAccent)
                    .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
                    .frame(minHeight: CadenceTheme.actionMinHeight)
                    .background(CadenceTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("session.nextUpDock.log")
        }
        .padding(.vertical, 4)
        // A smaller radius than the old capsule keeps the title, detail and
        // button on the same row without the corner eating the text width.
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.nextUpDock")
    }
}

/// Five-second undo for a one-tap log.
struct UndoToast: View {
    let undo: QuickLogUndo
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(CadenceTheme.positiveText)
            Text(undo.label)
                .cadenceFont(.body)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("Undo", action: onUndo)
                .fontWeight(.semibold)
                .accessibilityIdentifier("session.undoLog")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(CadenceTheme.raisedSurface, in: Capsule())
        .overlay(Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.undoToast")
        .task(id: undo.id) {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
