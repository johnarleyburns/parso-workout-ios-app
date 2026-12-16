import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Coach knowledge-base changelog ("Coach research updates"). Every user can
/// read the research history, and every entry renders its citations tappably.
struct CoachResearchUpdatesView: View {
    @Environment(AppSettings.self) private var settings

    private let kb = CoachKnowledgeBaseLoader.current

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text("Coach v\(kb.version)")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text("The coaching engine is updated quarterly as new strength and hypertrophy research is published. Each update lists what changed and the studies behind it.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                }

                ForEach(kb.changelog) { entry in
                    Section {
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text(entry.date)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                Text("v\(entry.version)")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Text(entry.title)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(entry.summary)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            ForEach(entry.citations) { citation in
                                CitationJumpLink(citation: citation) {
                                    withAnimation {
                                        proxy.scrollTo(bibliographyAnchor(citation.id), anchor: .top)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    ForEach(CitationRegistry.bibliography) { citation in
                        BibliographyRow(citation: citation)
                            .id(bibliographyAnchor(citation.id))
                    }
                } header: {
                    Text("Bibliography")
                } footer: {
                    Text("Every study the coaching engine cites, ordered by author. Tap any entry to read why the Coach uses it and open the paper.")
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                ExerciseCatalogReferencesSection()
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        }
        .navigationTitle("Coach Research Updates")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("coach.researchUpdates")
        .onAppear {
            // Mark the current pack as seen — clears the "new" badge.
            settings.lastSeenCoachKBVersion = kb.version
        }
    }

    private func bibliographyAnchor(_ id: String) -> String {
        "coach.bibliography.anchor.\(id)"
    }
}

/// An in-page citation reference for a research update. Unlike `CitationLink`
/// (which pushes `CitationDetailView`), this scrolls to the study's entry in the
/// in-view Bibliography so that single list stays the controlling source of
/// truth for the whole app.
private struct CitationJumpLink: View {
    let citation: Citation
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "quote.opening").cadenceFont(.caption)
                Text(citation.shortText)
                    .cadenceFont(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(CadenceTheme.accentText)
            .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.researchUpdates.citation.\(citation.id)")
        .accessibilityLabel("See in bibliography: \(citation.shortText)")
        .accessibilityHint("Scrolls to this study in the bibliography below")
    }
}

/// True when the bundled KB is newer than what the user last viewed.
enum CoachKBBadge {
    static func hasUnseenUpdate(lastSeen: String) -> Bool {
        let current = CoachKnowledgeBaseLoader.current.version
        return current != "0.0.0" && current != lastSeen
    }
}

/// One bibliography entry: author + year, title, source, and a tappable link to the
/// full `CitationDetailView` (which shows the usage reason + "Read the paper" link).
private struct BibliographyRow: View {
    let citation: Citation

    private var usageReason: String? {
        CitationRegistry.usageReason(forId: citation.id)
    }

    var body: some View {
        NavigationLink {
            CitationDetailView(citation: citation, context: usageReason)
        } label: {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(citation.shortText)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(citation.title)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let usageReason {
                    Text(usageReason)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 2)
            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(citation.shortText). \(citation.title). \(usageReason ?? "")")
        .accessibilityIdentifier("coach.bibliography.\(citation.id)")
    }
}


/// Catalog provenance remains separate from coaching-prescription studies.
struct ExerciseCatalogReferencesSection: View {
    var body: some View {
        Section {
            ForEach(ExerciseCatalogEvidence.citations) { citation in
                BibliographyRow(citation: citation)
                    .id("coach.bibliography.anchor.\(citation.id)")
            }
        } header: {
            Text("Exercise catalog references")
        } footer: {
            Text("Movement definitions and muscle-role evidence. Clinical guides and equipment demonstrations identify exercises; they do not establish a measured half-set equivalence.")
                .foregroundStyle(CadenceTheme.textSecondary)
        }
    }
}
