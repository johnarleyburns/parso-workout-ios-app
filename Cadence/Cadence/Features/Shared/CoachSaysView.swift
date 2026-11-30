import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

enum CoachSaysCachePolicy {
    case none
    case daily
}

/// The shared, tappable Coach says section. The title uses the app's normal
/// section-header type; the model writes the copy. Nothing is derived while the
/// setting is off, and a timeout shows an honest unavailable state instead of
/// canned coaching text.
struct CoachSaysView: View {
    /// An autoclosure so nothing is derived when the feature is off.
    private let contextProvider: () -> CoachSaysContext
    private let showsTitle: Bool
    private let tint: Color?
    private let cachePolicy: CoachSaysCachePolicy
    private let isReady: Bool

    @Environment(AppSettings.self) private var settings
    @State private var text: String?
    @State private var textKey: String?
    @State private var unavailable = false
    @State private var showingFullText = false
    @State private var attempt = 0

    init(context: @autoclosure @escaping () -> CoachSaysContext,
         showsTitle: Bool = true,
         tint: Color? = nil,
         cachePolicy: CoachSaysCachePolicy = .none,
         isReady: Bool = true) {
        self.contextProvider = context
        self.showsTitle = showsTitle
        self.tint = tint
        self.cachePolicy = cachePolicy
        self.isReady = isReady
    }

    var body: some View {
        if settings.coachSaysEnabled {
            let context = contextProvider()
            let key = context.cacheKey
            Button(action: { handleTap(for: key) }) {
                VStack(alignment: .leading, spacing: 0) {
                    if showsTitle {
                        Text("Coach says")
                            .font(.headline)
                            .foregroundStyle(tint ?? Color.primary)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                    }
                    preview(for: key)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coachSays")
            .accessibilityHint(textKey == key && unavailable
                               ? Text("Retries Coach says")
                               : Text("Shows the full Coach says message"))
            .task(id: "\(key)|\(attempt)|\(isReady)") {
                await load(context)
            }
            .sheet(isPresented: $showingFullText) {
                CoachSaysDetailSheet(text: text ?? "")
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    @ViewBuilder
    private func preview(for key: String) -> some View {
        if textKey == key, let text {
            TypewriterText(text: text)
                .font(.subheadline)
                .foregroundStyle(tint ?? Color.primary)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.text")
        } else if textKey == key, unavailable {
            Text("Coach currently unavailable. Try again later.")
                .font(.subheadline)
                .foregroundStyle(tint ?? Color.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.unavailable")
        } else {
            ProgressView()
                .controlSize(.small)
                .frame(height: 44)
                .accessibilityIdentifier("coachSays.loading")
        }
    }

    private func handleTap(for key: String) {
        if textKey == key, text != nil {
            showingFullText = true
        } else if textKey == key, unavailable {
            unavailable = false
            attempt += 1
        }
    }

    private func load(_ context: CoachSaysContext) async {
        let key = context.cacheKey
        if textKey != key {
            textKey = key
            text = nil
            unavailable = false
        }
        guard isReady else { return }

        if cachePolicy == .daily,
           let cached = CoachSaysCache.text(for: key) {
            text = cached
            unavailable = false
            return
        }

        let generated = await CoachSaysGenerator.text(for: context)
        guard !Task.isCancelled else { return }
        if let generated, !generated.isEmpty {
            text = generated
            unavailable = false
            if cachePolicy == .daily {
                CoachSaysCache.store(generated, for: key)
            }
        } else {
            text = nil
            unavailable = true
        }
    }
}

private struct CoachSaysDetailSheet: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
            }
            .navigationTitle("Coach says")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("coachSays.detail")
    }
}
