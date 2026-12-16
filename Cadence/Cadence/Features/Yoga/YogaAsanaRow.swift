import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Section header for the routine overview. "Expand all" turns the list into a
/// pose poster; once every asana is open the same control collapses the list.
struct YogaPosesSectionHeader: View {
    let allExpanded: Bool
    let onToggleAll: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            CadenceSectionHeader("Poses")
            Spacer(minLength: 0)
            ExpandAllControl(allExpanded: allExpanded,
                             identifier: "yoga.toggleAllPoses",
                             onToggle: onToggleAll)
        }
    }
}

/// One asana on the routine overview. The name area and chevron toggle the
/// photo; the info button opens the full pose reference sheet.
struct YogaAsanaRow: View {
    let step: YogaRoutinePlan.Step
    let text: YogaPoseText
    let isExpanded: Bool
    let onToggle: () -> Void
    let onInfo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .top, spacing: 8) {
                Button(action: onToggle) {
                    HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                        Text(verbatim: "\(step.id + 1)")
                            .cadenceFont(.captionSemiboldMonospaced)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: CadenceTheme.rowIconColumn, alignment: .trailing)
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(text.name)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            CadenceFlowLayout(spacing: 6) {
                                if !step.pose.sanskritName.isEmpty {
                                    Text(step.pose.sanskritName)
                                        .italic()
                                }
                                if step.side != "none", !step.side.isEmpty {
                                    Text(step.side.capitalized)
                                }
                                Text("\(step.holdSeconds) sec")
                            }
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("yoga.pose.row.\(step.id)")
                .accessibilityLabel(Text(text.name))
                .accessibilityValue(Text(isExpanded ? LocalizedStringKey("Expanded")
                                                    : LocalizedStringKey("Collapsed")))
                .accessibilityHint(Text("Shows the pose photo"))

                Button(action: onInfo) {
                    Image(systemName: "info.circle")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: CadenceTheme.hitTarget,
                               minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("yoga.pose.info.\(step.id)")
                .accessibilityLabel(Text("Asana details"))

                // The row button already exposes the expanded/collapsed value;
                // the chevron is a second visual target for the same action.
                Button(action: onToggle) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(minWidth: CadenceTheme.hitTarget,
                               minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
            .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .top)

            if isExpanded {
                YogaPhotoView(media: step.pose.media,
                              height: min(CGFloat(LayoutMetrics.artworkExpandedRowHeight), 280))
            }
        }
    }
}
