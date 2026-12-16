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
            VStack(alignment: .leading, spacing: 8) {
                Text("Skipped this month")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.secondary)
                ForEach(occurrences) { occurrence in
                    HStack(spacing: 10) {
                        Image(systemName: "minus.circle")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(occurrence.title)
                                .font(CadenceType.bodyMedium)
                                .foregroundStyle(.secondary)
                            Text(occurrence.date, format: .dateTime.month(.abbreviated).day())
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Button("Restore") {
                            onRestore(occurrence)
                        }
                        .font(CadenceType.captionSemibold)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("calendar.skipped.restore.\(occurrence.id)")
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("calendar.skipped.item.\(occurrence.id)")
                }
            }
            .padding(CGFloat(LayoutMetrics.cardPadding))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.04),
                        in: RoundedRectangle(cornerRadius: 10))
            .accessibilityIdentifier("calendar.skipped")
        }
    }
}
