import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// One asana row shared by Find's pose browser and the Yoga builder's picker.
/// The name area performs the caller's selection (or expands when there is no
/// selection action); the chevron reveals only the pose photo, while the info
/// button opens the pose reference page with instructions and cues.
struct YogaPoseBrowserRow: View {
    let pose: YogaPose
    let text: YogaPoseText
    let isExpanded: Bool
    let identifierPrefix: String
    /// `nil` means the row has no selection action and the name area expands.
    let onSelect: (() -> Void)?
    let onToggle: () -> Void
    var onInfo: (() -> Void)? = nil

    private var hasPhoto: Bool { pose.media != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .top, spacing: 8) {
                Button {
                    if let onSelect {
                        onSelect()
                    } else {
                        onToggle()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(text.name)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        CadenceFlowLayout(spacing: 6) {
                            if !pose.sanskritName.isEmpty {
                                Text(pose.sanskritName).italic()
                            }
                            if !pose.category.isEmpty {
                                Text(pose.category.capitalized)
                            }
                            Text("Hold: \(pose.defaultHoldSeconds) sec")
                        }
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(identifierPrefix).\(pose.id)")
                .accessibilityLabel(Text(text.name))
                .accessibilityHint(onSelect == nil
                                   ? Text("Shows the pose photo")
                                   : Text("Adds this asana to the routine"))

                if let onInfo {
                    Button(action: onInfo) {
                        Image(systemName: "info.circle")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(minWidth: CadenceTheme.hitTarget,
                                   minHeight: CadenceTheme.hitTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifierPrefix).info.\(pose.id)")
                    .accessibilityLabel(Text("Asana details"))
                }

                if hasPhoto {
                    Button(action: onToggle) {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(minWidth: CadenceTheme.hitTarget,
                                   minHeight: CadenceTheme.hitTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifierPrefix).preview.\(pose.id)")
                    .accessibilityLabel(Text("Asana demonstration"))
                    .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
                }
            }
            .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .top)

            if isExpanded, hasPhoto {
                YogaPhotoView(media: pose.media,
                              height: min(CGFloat(LayoutMetrics.artworkExpandedRowHeight), 280))
            }
        }
    }
}
