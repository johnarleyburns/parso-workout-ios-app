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

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.title)
                    .font(.headline)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(presentation.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button(action: onLog) {
                Text(presentation.buttonTitle)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 6)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(tint)
            .controlSize(.large)
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
        .cadenceGlass(in: Capsule(), fallback: .thinMaterial)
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
                .foregroundStyle(CadenceTheme.positive)
            Text(undo.label)
                .font(.subheadline)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("Undo", action: onUndo)
                .fontWeight(.semibold)
                .accessibilityIdentifier("session.undoLog")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .cadenceGlass(in: Capsule(), fallback: .thinMaterial)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.undoToast")
        .task(id: undo.id) {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
