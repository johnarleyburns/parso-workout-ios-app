import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The weight/reps field being edited by the full-face numeric keypad.
enum WatchSetDirectEntry: String, Identifiable {
    case weight, reps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weight: String(localized: "Weight")
        case .reps: String(localized: "Reps")
        }
    }

    var allowsDecimal: Bool { self == .weight }
}

/// Full-face numeric keypad opened by double-tapping weight or reps. Kept out
/// of any scrolling container so every key and confirm stay on screen.
struct WatchSetNumericEntrySheet: View {
    let target: WatchSetDirectEntry
    let initialText: String
    let unitText: String
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var isFresh = true

    init(target: WatchSetDirectEntry, initialText: String, unitText: String,
         onCommit: @escaping (String) -> Void) {
        self.target = target
        self.initialText = initialText
        self.unitText = unitText
        self.onCommit = onCommit
        _text = State(initialValue: initialText)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(text.isEmpty ? "—" : text)
                        .watchTitle()
                        .monospacedDigit()
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityIdentifier("watchDirectEntry.value")
                    Text(unitText)
                        .watchCaptionSemibold()
                        .foregroundStyle(WatchTone.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 2)
                keypad
                Button {
                    commit()
                } label: {
                    Label("Done", systemImage: "checkmark")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityLabel(Text("Done"))
                .accessibilityIdentifier("watchDirectEntry.done")
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: target.title, showsBack: false)
    }

    private var rows: [[String]] {
        target.allowsDecimal
            ? [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "delete"]]
            : [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "delete"]]
    }

    private var keypad: some View {
        VStack(spacing: 3) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 3) {
                    ForEach(rows[rowIndex], id: \.self) { key in
                        keyButton(key)
                    }
                }
            }
        }
        .accessibilityIdentifier("watchDirectEntry.keypad")
    }

    @ViewBuilder
    private func keyButton(_ key: String) -> some View {
        if key.isEmpty {
            Color.clear.frame(maxWidth: .infinity, minHeight: 31)
        } else if key == "delete" {
            Button {
                WatchHaptics.tap()
                deleteLast()
            } label: {
                Image(systemName: "delete.left")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 31)
            }
            .buttonStyle(WatchKeypadKeyStyle())
            .accessibilityLabel(Text("Delete"))
            .accessibilityIdentifier("watchDirectEntry.delete")
        } else {
            Button {
                append(key)
            } label: {
                Text(verbatim: key)
                    .watchBodyBold()
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, minHeight: 31)
            }
            .buttonStyle(WatchKeypadKeyStyle())
            .accessibilityIdentifier("watchDirectEntry.key.\(key)")
        }
    }

    private func append(_ key: String) {
        WatchHaptics.tap()
        if key == "." {
            guard target.allowsDecimal else { return }
            if isFresh {
                text = "0."
                isFresh = false
                return
            }
            guard !text.contains(".") else { return }
            text = text.isEmpty ? "0." : text + "."
            return
        }
        let base = isFresh ? "" : text
        let next = base + key
        guard next.count <= 6 else { return }
        text = base == "0" && key != "0" ? key : next
        isFresh = false
    }

    private func deleteLast() {
        if isFresh {
            text = ""
            isFresh = false
        } else if !text.isEmpty {
            text.removeLast()
        }
    }

    private func commit() {
        guard !text.isEmpty,
              Double(text.replacingOccurrences(of: ",", with: ".")) != nil else {
            dismiss()
            return
        }
        WatchHaptics.tap()
        onCommit(text)
        dismiss()
    }
}

/// Compact rounded key face that keeps all twelve keys in the watch face.
private struct WatchKeypadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(WatchTone.primary)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(WatchTone.surface))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
