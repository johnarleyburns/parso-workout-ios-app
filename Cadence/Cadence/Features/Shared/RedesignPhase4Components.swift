import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Accent-tinted "UP NEXT" hero shared by Cardio start and Yoga start
/// (SPEC §4.8, §4.12). The primary action sits inside the card, matching the
/// mockups; every coach rationale keeps its tappable sources link.
struct RedesignHeroCard: View {
    let title: String
    var detail: String? = nil
    var rationale: String? = nil
    var citationIDs: [String] = []
    let tint: Color
    var actionTitle: LocalizedStringKey = "Start"
    var showsAction = true
    var actionIdentifier: String? = nil
    /// Cardio's decluttered setup surface aligns the Up next block directly
    /// with the screen title and bottom Start button instead of insetting it in
    /// a tinted hero card.
    var isPlain = false
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CadenceSectionLabel("Up next")
                .foregroundStyle(tint)
            Text(verbatim: title)
                .cadenceFont(.screenTitle)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.isEmpty {
                Text(verbatim: detail)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let rationale, !rationale.isEmpty {
                Text(verbatim: rationale)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if !citationIDs.isEmpty {
                    CoachSourcesLink(citationIds: citationIDs,
                                     identifier: "cardio.start.science")
                }
            }
            if showsAction {
                CadencePrimaryButton(title: actionTitle, tint: tint) {
                    Haptics.selection()
                    action()
                }
                .accessibilityIdentifier(actionIdentifier ?? "redesign.hero.action")
            }
        }
        .padding(.horizontal, isPlain ? 0 : CadenceTheme.cardInset)
        .padding(.vertical, isPlain ? 0 : CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if !isPlain {
                RoundedRectangle(cornerRadius: CadenceTheme.heroRadius, style: .continuous)
                    .fill(tint.opacity(0.14))
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Grouped card container for the redesign's row groups.
struct RedesignGroupedCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
    }
}

/// One tappable row inside a grouped card: title, value, optional chevron.
struct RedesignValueRow: View {
    let title: LocalizedStringKey
    var value: String? = nil
    var showsChevron = true
    var destructive = false
    var identifier: String? = nil
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 8) {
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(destructive ? CadenceTheme.destructive
                                                  : CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let value, !value.isEmpty {
                    Text(verbatim: value)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(ifPresent: identifier)
    }
}

/// Large colored live metric used by Cardio live / interval / warm-up / cool-
/// down screens. Uses the shared rounded metric type and wraps its unit.
struct RedesignLiveMetric: View {
    let title: LocalizedStringKey
    let value: String
    var unit: String? = nil
    let tint: Color
    var identifier: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                CadenceMetricText(text: value, weight: .heavy)
                    .foregroundStyle(tint)
                    .accessibilityIdentifier(ifPresent: identifier)
                if let unit, !unit.isEmpty {
                    Text(verbatim: unit)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(tint)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The round/duration option row used by the Boxing editor and interval rows.
struct RedesignPickerRow: View {
    let title: LocalizedStringKey
    let value: String
    var identifier: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: value)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(ifPresent: identifier)
    }
}
