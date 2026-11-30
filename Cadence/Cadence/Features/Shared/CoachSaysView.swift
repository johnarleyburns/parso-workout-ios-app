import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Two-line on-device coach message. Nothing is calculated when the setting is
/// off. The deterministic fallback is shown immediately while Foundation Models
/// rewrites it, so the section never flashes empty or blocks the screen.
struct CoachSaysView: View {
    /// An autoclosure so nothing is derived when the feature is off.
    private let contextProvider: () -> CoachSaysContext
    private let showsTitle: Bool
    private let tint: Color?

    @Environment(AppSettings.self) private var settings
    @State private var text: String?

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
            VStack(alignment: .leading, spacing: 4) {
                if showsTitle {
                    Label("Coach says", systemImage: "quote.bubble.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(tint?.opacity(0.8) ?? Color.secondary)
                        .accessibilityAddTraits(.isHeader)
                }
                TypewriterText(text: text ?? context.fallback)
                    .font(.subheadline)
                    .foregroundStyle(tint ?? Color.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coachSays.text")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("coachSays")
            .task(id: context.cacheKey) {
                text = context.fallback
                let generated = await CoachSaysGenerator.text(for: context)
                guard !Task.isCancelled else { return }
                text = generated
            }
        }
    }
}
