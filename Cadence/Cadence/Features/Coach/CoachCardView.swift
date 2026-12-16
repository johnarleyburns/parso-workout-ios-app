import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// One insight's body: title, message, and an expandable why + citation. Reused by
/// the Coach card (headline styling) and the full insights list.
struct InsightContentView: View {
    let insight: Insight
    var headline: Bool = false
    var onFixCustomExercises: (() -> Void)? = nil
    var onInsightAction: ((Insight.Action) -> Void)? = nil
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowTextGap) {
                Image(systemName: insight.kind.symbol)
                    .foregroundStyle(insight.severity.tint)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(insight.title)
                        .font(headline ? CadenceType.title : CadenceType.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(insight.message)
                        .font(headline ? CadenceType.body : CadenceType.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Explicit toggle (not a DisclosureGroup) for predictable a11y/testing.
            Button {
                if reduceMotion {
                    expanded.toggle()
                } else {
                    withAnimation(.easeOut(duration: 0.16)) { expanded.toggle() }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "book.closed")
                    Text("Why / the science")
                    Spacer(minLength: 4)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.card.why")
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(expanded ? "Hide the science" : "Show the science")

            if expanded {
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Text(insight.detail)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    CitationLink(citation: insight.citation)
                }
                .padding(.top, 2)
                .transition(.opacity)
            }

            if let action = insight.action, let onAction = onInsightAction {
                Button {
                    onAction(action)
                } label: {
                    HStack {
                        switch action {
                        case .addGapsToPlan:
                            Label("Add these gaps to my planned workouts", systemImage: "plus.circle")
                        case .revertToSafePlan:
                            Label("Back to safe planning", systemImage: "arrow.uturn.backward")
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .padding(.top, 4)
            }

            if insight.kind == .exerciseDefinition, let onFix = onFixCustomExercises {
                Button(action: onFix) {
                    Label("Fix in Settings", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }
}

/// A tappable reference to the study behind an insight.
struct CitationLink: View {
    let citation: Citation
    var context: String?
    var compact: Bool = false
    var identifier: String?

    var body: some View {
        let accessibilityID = identifier ?? (compact ? "progress.card.citation" : "coach.card.citation")
        NavigationLink {
            CitationDetailView(citation: citation, context: context)
        } label: {
            (compact ? AnyView(compactLabel) : AnyView(label))
                .accessibilityIdentifier(accessibilityID)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID)
        .accessibilityLabel(compact
                            ? "The Science >, source: \(citation.shortText)"
                            : "Source: \(citation.shortText)")
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "quote.opening").cadenceFont(.caption)
            Text(citation.shortText)
                .cadenceFont(.caption)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.right").cadenceFont(.caption)
        }
        .foregroundStyle(CadenceTheme.accentText)
        .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
    }

    private var compactLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("The Science")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.accentText)
            Image(systemName: "chevron.forward")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.accentText)
        }
        .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// One `The science ›` row for a coaching output, however many studies back it
/// (field test 2026-08-18 #10, decision **D9**). It pushes `CoachSourcesView`,
/// which lists them all vertically — a coach surface never stacks a science row
/// per citation again.
struct CoachSourcesLink: View {
    let citationIds: [String]
    /// Optional per-id "How this applies" copy; the registry supplies the rest.
    var contexts: [String: String] = [:]
    var identifier: String = "coach.sources.link"

    var body: some View {
        let presentation = CitationPresenter.scienceLinkPresentation(forIds: citationIds)
        let citations = presentation.citations
        if !citations.isEmpty {
            NavigationLink {
                CoachSourcesView(citations: citations, contexts: contexts)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("The science")
                    Image(systemName: "chevron.forward")
                }
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .accessibilityIdentifier(identifier)
            .accessibilityLabel("The science, \(citations.count) sources")
        }
    }
}

extension InsightKind {
    var symbol: String {
        switch self {
        case .volume:    return "chart.bar.fill"
        case .trend:     return "chart.line.uptrend.xyaxis"
        case .frequency: return "calendar"
        case .intensity: return "scalemass"
        case .assessment: return "checklist"
        case .coldStart: return "sparkles"
        case .exerciseDefinition: return "exclamationmark.triangle.fill"
        }
    }
}

extension InsightSeverity {
    var tint: Color {
        switch self {
        case .attention: return CadenceTheme.warning
        case .info:      return CadenceTheme.accentText
        }
    }
}
