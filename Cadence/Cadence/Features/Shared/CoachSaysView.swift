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
    /// Home supplies a plain, non-coaching orientation line so the card remains
    /// useful on devices where Apple's Foundation Model is unavailable (for
    /// example, screenshots and CI runners). Live surfaces keep the honest
    /// unavailable state instead.
    private let placeholderText: String?
    /// Today reserves this space only for real coaching. When false, the card
    /// renders nothing until the model returns an insight.
    private let showsPlaceholderWhenEmpty: Bool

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
         isReady: Bool = true,
         placeholderText: String? = nil,
         showsPlaceholderWhenEmpty: Bool = true) {
        self.contextProvider = context
        self.showsTitle = showsTitle
        self.tint = tint
        self.cachePolicy = cachePolicy
        self.isReady = isReady
        self.placeholderText = placeholderText
        self.showsPlaceholderWhenEmpty = showsPlaceholderWhenEmpty
    }

    var body: some View {
        if settings.coachSaysEnabled {
            let context = contextProvider()
            let key = context.cacheKey
            ZStack(alignment: .topLeading) {
                if shouldShow(for: key) {
                    Button(action: { handleTap(for: key) }) {
                        VStack(alignment: .leading, spacing: 0) {
                            if showsTitle {
                                Text("Coach says")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(tint ?? Color.primary)
                                    .padding(.bottom, 8)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            // Verified PR/top-set line above the generated copy. The
                            // model may omit it; this row cannot, and it still names the
                            // exercise and the exact load/reps.
                            if let highlight = context.highlight {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Image(systemName: highlight.kind == .personalRecord
                                          ? "trophy.fill" : "chart.bar.fill")
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(highlight.kind == .personalRecord
                                                         ? CadenceTheme.achievementText : (tint ?? Color.primary))
                                    Text(highlight.kind == .personalRecord
                                         ? String(localized: "Personal record")
                                         : String(localized: "Top set"))
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(highlight.kind == .personalRecord
                                                         ? CadenceTheme.achievementText : (tint ?? Color.primary))
                                    Text(verbatim: highlight.text)
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(tint ?? Color.primary)
                                        .lineLimit(2)
                                }
                                .padding(.bottom, 6)
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("coachSays.highlight")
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
                }
            }
            // The task lives outside the visibility check: Today suppresses the
            // placeholder, so hiding the button must not stop the request that
            // will eventually make it visible.
            .task(id: "\(key)|\(attempt)|\(isReady)") {
                await load(context)
            }
            .task {
                if settings.coachSaysEnabled { CoachSaysGenerator.prewarm() }
            }
            .sheet(isPresented: $showingFullText) {
                CoachSaysDetailSheet(text: text ?? placeholderText ?? "")
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private func shouldShow(for key: String) -> Bool {
        if textKey == key, text != nil { return true }
        if textKey == key, unavailable { return showsPlaceholderWhenEmpty }
        if placeholderText != nil { return showsPlaceholderWhenEmpty }
        return showsPlaceholderWhenEmpty
    }

    @ViewBuilder
    private func preview(for key: String) -> some View {
        // Reserve four lines from the first frame. The hidden copy uses the
        // same font and line limit as the generated text, so loading, failure,
        // the placeholder, and the final message all keep one exact height.
        ZStack(alignment: .topLeading) {
            Text(verbatim: "Coach\nCoach\nCoach\nCoach")
                .cadenceFont(.body)
                .lineLimit(CoachSaysPreviewMetrics.lineLimit)
                .hidden()
                .accessibilityHidden(true)
            previewContent(for: key)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func previewContent(for key: String) -> some View {
        if textKey == key, let text {
            TypewriterText(text: text)
                .cadenceFont(.body)
                .foregroundStyle(tint ?? Color.primary)
                .lineLimit(CoachSaysPreviewMetrics.lineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.text")
        } else if textKey == key, unavailable {
            if let placeholderText {
                Text(placeholderText)
                    .cadenceFont(.body)
                    .foregroundStyle(tint ?? Color.primary)
                    .lineLimit(CoachSaysPreviewMetrics.lineLimit)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coachSays.placeholder")
            } else {
                Text("Coach currently unavailable. Try again later.")
                    .cadenceFont(.body)
                    .foregroundStyle(tint ?? Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coachSays.unavailable")
            }
        } else if let placeholderText {
            Text(placeholderText)
                .cadenceFont(.body)
                .foregroundStyle(tint ?? Color.primary)
                .lineLimit(CoachSaysPreviewMetrics.lineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.placeholder")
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
        if Task.isCancelled {
            // A cancelled task must never leave an indefinite spinner. Only
            // claim the state when this task still owns the current key; a
            // replacement task will have already moved textKey forward.
            if textKey == key, text == nil {
                unavailable = true
            }
            return
        }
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

struct CoachSaysDetailSheet: View {
    let text: String
    var details: [String] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    Text(verbatim: text)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .cadenceCard()
                    if !details.isEmpty {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowGap) {
                            Text("Why this suggestion")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            ForEach(Array(details.enumerated()), id: \.offset) { _, detail in
                                Text(verbatim: detail)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text("Built from your local workout history and, when enabled, current conditions in WeatherKit. Nothing is sent to a developer server.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .cadenceCard()
                        .accessibilityIdentifier("coachSays.detail.why")
                    }
                    Text("Coach says runs only on Apple's on-device Foundation Models. Workout facts stay on this iPhone; nothing is sent to a developer server.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Coach says")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("coachSays.detail")
    }
}
