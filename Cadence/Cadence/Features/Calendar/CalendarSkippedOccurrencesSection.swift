import SwiftUI
import Foundation
import CadenceCore
import CadencePhoneFeatures

/// Restorable skipped occurrences for the displayed Calendar month. Skipped
/// occurrences stay out of normal month cells but remain discoverable here.
struct CalendarSkippedOccurrencesSection: View {
    let occurrences: [ScheduledWorkoutOccurrence]
    let onRestore: (ScheduledWorkoutOccurrence) -> Void

    var body: some View {
        if !occurrences.isEmpty {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                Text("Skipped this month")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                ForEach(occurrences) { occurrence in
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "minus.circle")
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(occurrence.title)
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Text(occurrence.date, format: .dateTime.month(.abbreviated).day())
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Spacer(minLength: 0)
                        Button("Restore") {
                            onRestore(occurrence)
                        }
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .padding(.horizontal, CadenceTheme.chipHorizontalInset)
                        .frame(minHeight: CadenceTheme.chipTapHeight)
                        .background(CadenceTheme.raisedSurface, in: Capsule())
                        .overlay { Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("calendar.skipped.restore.\(occurrence.id)")
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("calendar.skipped.item.\(occurrence.id)")
                }
            }
            .cadenceCard()
            .accessibilityIdentifier("calendar.skipped")
        }
    }
}
