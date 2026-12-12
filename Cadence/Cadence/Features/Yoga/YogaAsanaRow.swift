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
            Button(action: onToggleAll) {
                Text(allExpanded ? LocalizedStringKey("Collapse all")
                                 : LocalizedStringKey("Expand all"))
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CGFloat(LayoutMetrics.chipMinHeight))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("yoga.toggleAllPoses")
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Button(action: onToggle) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(verbatim: "\(step.id + 1)")
                            .font(CadenceType.captionSemibold.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 24, alignment: .trailing)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(text.name)
                                .font(CadenceType.bodySemibold)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 6) {
                                if !step.pose.sanskritName.isEmpty {
                                    Text(step.pose.sanskritName)
                                        .italic()
                                }
                                if step.side != "none", !step.side.isEmpty {
                                    Text(step.side.capitalized)
                                }
                                Text("\(step.holdSeconds) sec")
                            }
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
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
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("yoga.pose.info.\(step.id)")
                .accessibilityLabel(Text("Asana details"))

                // The row button already exposes the expanded/collapsed value;
                // the chevron is a second visual target for the same action.
                Button(action: onToggle) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(CadenceType.captionSemibold)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
            .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .top)

            if isExpanded {
                YogaPhotoView(media: step.pose.media,
                              height: CGFloat(LayoutMetrics.artworkExpandedRowHeight))
            }
        }
    }
}
