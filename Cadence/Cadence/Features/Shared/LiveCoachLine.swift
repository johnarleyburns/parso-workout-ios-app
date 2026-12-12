import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Live-workout Coach says. Always shown while Coach says is enabled: one
/// grounded line per logged set, with a floor line (session tally / nothing
/// logged yet) when nothing is notable. No spinner and no "unavailable" state:
/// the deterministic sentence shows instantly and the model may reword it.
struct LiveCoachLine: View {
    /// nil only for manual-log sessions.
    let input: LiveInsightInput?
    @Environment(AppSettings.self) private var settings
    @State private var ledger = LiveInsightLedger()
    @State private var current: LiveInsight?
    @State private var text: String?
    @State private var recentLines: [String] = []

    var body: some View {
        Group {
            if settings.coachSaysEnabled, let current, let text {
                card(current, text: text)
            } else if settings.coachSaysEnabled, input != nil {
                // First frame before refresh() runs: reserve the title, no spinner.
                Text("Coach says")
                    .font(CadenceType.bodySemibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // One refresh per input change. Keeping this outside the conditional
        // prevents a second pick when `current` appears and the card's subtree
        // is created.
        .task(id: inputKey) { refresh() }
    }

    private func card(_ insight: LiveInsight, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Coach says")
                .font(CadenceType.bodySemibold)
                .accessibilityAddTraits(.isHeader)
            Text(text)
                .font(CadenceType.body)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coachSays.text")
                .accessibilityLabel(text)
            if !insight.topic.citationIds.isEmpty {
                CoachSourcesLink(citationIds: insight.topic.citationIds,
                                 identifier: "coachSays.sources")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(insight.id)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coachSays")
        .task(id: insight.id) {
            let phrased = await CoachSaysGenerator.phrase(insight, avoiding: recentLines)
            guard !Task.isCancelled, phrased != text else { return }
            withAnimation(.easeInOut(duration: 0.25)) { self.text = phrased }
            recentLines.append(phrased)
            if recentLines.count > 6 { recentLines.removeFirst(recentLines.count - 6) }
        }
    }

    private var inputKey: String { input.map { String(describing: $0) } ?? "none" }

    private func refresh() {
        guard settings.coachSaysEnabled, let input else {
            current = nil
            text = nil
            return
        }
        // nil = nothing new to say (e.g. an edit with no new set): keep the line.
        guard let picked = ledger.pick(from: LiveInsightEngine.candidates(input)) else { return }
        current = picked
        text = picked.text
    }
}
