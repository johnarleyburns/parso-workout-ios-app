import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// The shared, tappable Coach says section. The title uses the app's normal
/// section-header type; the model writes the copy. Nothing is derived while the
/// setting is off, and a timeout shows an honest unavailable state instead of
/// canned coaching text.
struct CoachSaysView: View {
    /// An autoclosure so nothing is derived when the feature is off.
    private let contextProvider: () -> CoachSaysContext
    private let showsTitle: Bool
    private let tint: Color?

    @Environment(AppSettings.self) private var settings
    @State private var text: String?
    @State private var unavailable = false
    @State private var showingFullText = false
    @State private var attempt = 0

    init(context: @autoclosure @escaping () -> CoachSaysContext,
         showsTitle: Bool = true,
         tint: Color? = nil) {
        self.contextProvider = context
        self.showsTitle = showsTitle
        self.tint = tint
    }

    var body: some View {
        if settings.coachSaysEnabled {
            let context = contextProvider()
            Button(action: handleTap) {
                VStack(alignment: .leading, spacing: 0) {
                    if showsTitle {
                        Text("Coach says")
                            .font(.headline)
                            .foregroundStyle(tint ?? Color.primary)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                    }
                    preview
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coachSays")
            .accessibilityHint(text == nil && unavailable
                               ? Text("Retries Coach says")
                               : Text("Shows the full Coach says message"))
            .task(id: "\(context.cacheKey)|\(attempt)") {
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
    private var preview: some View {
        if let text {
            TypewriterText(text: text)
                .font(.body)
                .foregroundStyle(tint ?? Color.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.text")
        } else if unavailable {
            Text("Coach currently unavailable. Try again later.")
                .font(.body)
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

    private func handleTap() {
        if text != nil {
            showingFullText = true
        } else if unavailable {
            unavailable = false
            attempt += 1
        }
    }

    private func load(_ context: CoachSaysContext) async {
        unavailable = false
        let generated = await CoachSaysGenerator.text(for: context)
        guard !Task.isCancelled else { return }
        if let generated, !generated.isEmpty {
            text = generated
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
                    .font(.body)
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
