import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// One asana row shared by Find's pose browser and the Yoga builder's picker.
/// The name area performs the caller's selection (or expands when there is no
/// selection action); the chevron always reveals the pose photo so the user can
/// see what the asana looks like before choosing it.
struct YogaPoseBrowserRow: View {
    let pose: YogaPose
    let text: YogaPoseText
    let isExpanded: Bool
    let identifierPrefix: String
    /// `nil` means the row has no selection action and the name area expands.
    let onSelect: (() -> Void)?
    let onToggle: () -> Void

    private var hasPhoto: Bool { pose.media != nil }
    private var hasDetail: Bool { hasPhoto || !text.instructions.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Button {
                    if let onSelect {
                        onSelect()
                    } else {
                        onToggle()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(text.name)
                            .font(CadenceType.bodySemibold)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            if !pose.sanskritName.isEmpty {
                                Text(pose.sanskritName).italic()
                            }
                            if !pose.category.isEmpty {
                                Text(pose.category.capitalized)
                            }
                            Text("Hold: \(pose.defaultHoldSeconds) sec")
                        }
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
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

                if hasDetail {
                    Button(action: onToggle) {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifierPrefix).preview.\(pose.id)")
                    .accessibilityLabel(Text("Asana demonstration"))
                    .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
                }
            }
            .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .top)

            if isExpanded {
                if hasPhoto {
                    YogaPhotoView(media: pose.media,
                                  height: CGFloat(LayoutMetrics.artworkExpandedRowHeight))
                }
                if !text.instructions.isEmpty {
                    Text(text.instructions)
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("\(identifierPrefix).instructions.\(pose.id)")
                }
            }
        }
    }
}
