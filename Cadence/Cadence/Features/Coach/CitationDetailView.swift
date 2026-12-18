import SwiftUI
import CadenceCore

struct CitationDetailView: View {
    let citation: Citation
    var context: String?

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                CitationDetailBody(citation: citation, context: context)
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .navigationTitle("Source")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("citation.detail")
    }
}

/// The sections that describe one study — title/authors/year/journal, how it
/// applies, and the link out. Shared so a single-source screen and the
/// multi-source `CoachSourcesView` can never drift apart (field test
/// 2026-08-18 #10).
struct CitationDetailBody: View {
    let citation: Citation
    var context: String?
    /// Prefix for this study's accessibility identifiers. The single-source
    /// screen keeps its historical `citation.detail.link` id.
    var idPrefix: String = "citation.detail"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                Text(citation.title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(citation.authors)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CadenceFlowLayout(spacing: 12) {
                    if citation.year > 0 {
                        Label(String(citation.year), systemImage: "calendar")
                    }
                    Label(citation.source, systemImage: "book.closed")
                }
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            }

            if let context {
                Divider()
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    CadenceSectionHeader("How this applies")
                    Text(context)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let url = URL(string: citation.url) {
                Divider()
                Link(destination: url) {
                    Label("Read the source", systemImage: "arrow.up.right.square")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(maxWidth: .infinity,
                               minHeight: CadenceTheme.actionMinHeight,
                               alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("\(idPrefix).link")
            }
        }
        .cadenceFont(.body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }
}
