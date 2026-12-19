import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExerciseCardView {
    var headerRow: some View {
        HStack(alignment: .center, spacing: 4) {
            if !isExpanded {
                ExerciseThumbnail(
                    imageName: exercise?.imageName,
                    exerciseID: exercise?.id ?? context.exerciseID,
                    customPhotoCount: exercise?.customPhotoData.count ?? 0,
                    slotID: "card.\(context.exerciseID.uuidString)",
                    onOpenDetails: onInfo,
                    accessibilityIdentifierSuffix: context.exerciseID.uuidString)
                    .padding(.trailing, 6)
            }
            Button(action: onToggleExpansion) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(context.name.localizedExerciseName)
                            .cadenceFont(.bodySemibold)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if isCurrent {
                            Image(systemName: "arrow.right.circle.fill")
                                .foregroundStyle(.green)
                                .cadenceFont(.caption)
                        }
                    }
                    if !isExpanded {
                        Text(SessionRenderModel.collapsedLine(context: context, unit: unit))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("exercise.collapsedSummary.\(context.name)")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercise.header.toggle.\(context.name)")

            // Details and swap are direct actions next to the chevron. The old
            // overflow dialog is gone: removal lives on the card's swipe action.
            if exercise != nil {
                headerIconButton(systemImage: "info.circle",
                                 label: "Exercise details",
                                 identifier: "exercise.info.\(context.name)") {
                    onInfo()
                }
            }
            headerIconButton(systemImage: "arrow.triangle.2.circlepath",
                             label: "Change exercise",
                             identifier: "exercise.changeExercise.\(context.name)") {
                onChangeExercise()
            }

            // Expand/collapse is deliberately the last control on the row.
            Button(action: onToggleExpansion) {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(isExpanded ? "exercise.expanded" : "exercise.collapsed")
            .accessibilityValue(context.exerciseID.uuidString)
            .accessibilityLabel("\(context.name), \(compactSummary), \(isExpanded ? "expanded" : "collapsed")")
            .accessibilityAddTraits(.isButton)
        }
    }

    /// Every header action keeps the same 44 pt target, icon weight, ink, and
    /// label plumbing so the row stays visually flat.
    private func headerIconButton(systemImage: String,
                                  label: LocalizedStringKey,
                                  identifier: String,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}
