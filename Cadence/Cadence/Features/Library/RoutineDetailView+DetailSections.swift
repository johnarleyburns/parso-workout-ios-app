import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension RoutineDetailView {
    var missingE1RMNotice: some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            Image(systemName: "info.circle")
                .foregroundStyle(CadenceTheme.warning)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text("Set your 1RM")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text("Record a 1RM test for \(missingE1RMMovements.joined(separator: ", ")) to see computed loads.")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard(inset: 12)
        .accessibilityIdentifier("routine.missing1RM")
    }

    @ViewBuilder
    var descriptionSection: some View {
        if let routineDescription {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(routineDescription)
                    .font(CadenceType.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .lineLimit(descriptionExpanded ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("routine.description")
                if canExpandDescription {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            descriptionExpanded.toggle()
                        }
                    } label: {
                        Text(descriptionExpanded ? LocalizedStringKey("Show less")
                                                 : LocalizedStringKey("Show more…"))
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routine.description.toggle")
                }
            }
        }
    }

    func tag(_ text: String) -> some View {
        Text(text)
            .font(CadenceType.captionMedium)
            .padding(.horizontal, 12)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(CadenceTheme.raisedSurface, in: Capsule())
            .foregroundStyle(CadenceTheme.accentText)
    }}
