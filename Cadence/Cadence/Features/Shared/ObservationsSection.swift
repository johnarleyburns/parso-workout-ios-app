import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Surface-neutral cited Observations card rendered from `ObservationsPresenter`.
/// Home owns the compact entry band; this card is its full sheet.
struct ObservationsSection: View {
    let suggestions: [HomeSuggestion]
    @Binding var expanded: Bool
    let onClearAll: () -> Void
    var allExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutMetrics.cardHeadingSpacing) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .padding(LayoutMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("observations.card")
    }

    private var blocks: [ObservationsPresenter.Block] {
        ObservationsPresenter.blocks(suggestions: suggestions, expanded: expanded,
                                     allExpanded: allExpanded)
    }

    @ViewBuilder
    private func blockView(_ block: ObservationsPresenter.Block) -> some View {
        switch block {
        case .heading:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Observations").cadenceFont(.bodySemibold)
                    Spacer(minLength: 8)
                    if !suggestions.isEmpty {
                        Button("Clear all", action: onClearAll)
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .accessibilityIdentifier("observations.clearAll")
                    }
                }
                if ObservationsPresenter.isEmpty(suggestions: suggestions) {
                    Text("No new suggestions right now.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
        case let .suggestion(suggestion):
            suggestionRow(suggestion)
        case let .showMore(expandedNow):
            Button {
                withAnimation { expanded.toggle() }
            } label: {
                HStack {
                    Text(expandedNow ? "Show less" : "Show more...")
                    Spacer()
                    Image(systemName: expandedNow ? "chevron.up" : "chevron.down")
                        .cadenceFont(.captionSemibold)
                }
                .cadenceFont(.bodySemibold)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(CadenceTheme.accentText)
        }
    }

    private func suggestionRow(_ suggestion: HomeSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(tint(suggestion)).frame(width: 8, height: 8)
                Text(suggestion.title).cadenceFont(.bodySemibold)
            }
            Text(suggestion.message).cadenceFont(.body)
            if let citationID = suggestion.citationID,
               let citation = CitationRegistry.citation(forId: citationID) {
                CitationLink(citation: citation, compact: true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
    }

    private func tint(_ suggestion: HomeSuggestion) -> Color {
        switch ObservationsPresenter.toneRole(suggestion.tone) {
        case .positive: return CadenceTheme.success
        case .warning: return CadenceTheme.warning
        case .neutral: return CadenceTheme.textSecondary
        }
    }
}
