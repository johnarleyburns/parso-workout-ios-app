import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension QuickLiftRoutineView {
    func routineRow(title: LocalizedStringKey,
                    subtitle: String?,
                    systemImage: String,
                    identifier: String,
                    showsChevron: Bool = true) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.strength)
                .frame(minWidth: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                if let subtitle {
                    Text(LocalizedStringKey(subtitle))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
        .contentShape(Rectangle())
        .accessibilityIdentifier(identifier)
    }
}
