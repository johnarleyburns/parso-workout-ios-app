import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// MARK: - Session banners
//
// Plain markup lifted out of `SessionView` to keep that file shrinking under the
// test-pyramid ratchet. No logic lives here; every value comes from the session
// or from `SessionViewModel`.

extension SessionView {
    func planBanner(_ plan: WorkoutPlan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plan.schemeSummary).cadenceFont(.bodySemibold)
                .accessibilityIdentifier("session.planBanner")
            if let notes = plan.notes {
                Text(notes).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            supersetSummary
        }
        .padding(CGFloat(LayoutMetrics.cardPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }

    @ViewBuilder
    private var supersetSummary: some View {
        let groups = Dictionary(grouping: session.plannedPrescriptions.compactMap { prescription -> (String, String)? in
            guard let group = prescription.supersetGroup, !group.isEmpty else { return nil }
            return (group, prescription.exerciseName)
        }, by: \.0)
        if !groups.isEmpty {
            ForEach(groups.keys.sorted(), id: \.self) { group in
                let names = groups[group, default: []].map(\.1).joined(separator: " + ")
                Label("Superset \(group): \(names)", systemImage: "link")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("session.superset.\(group)")
            }
        }
    }

    var loggedDateBanner: some View {
        Button { datePickerPresented = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "square.and.pencil")
                Text("Logging \(session.date.formatted(date: .abbreviated, time: .shortened))")
                    .cadenceFont(.bodyMedium)
                Spacer()
                Image(systemName: "calendar").cadenceFont(.caption)
            }
            .foregroundStyle(CadenceTheme.textSecondary)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("log.dateBanner")
    }

    var editableMetadataRow: some View {
        HStack(spacing: 16) {
            Button { datePickerPresented = true } label: {
                HStack(spacing: 4) {
                    Image(systemName: "calendar").cadenceFont(.caption)
                    Text(session.date.formatted(date: .abbreviated, time: .shortened)).cadenceFont(.body)
                }.foregroundStyle(CadenceTheme.accentText)
            }
            .buttonStyle(.plain).accessibilityIdentifier("session.editDate")
            if session.endedAt != nil {
                Button { endDatePickerPresented = true } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "clock").cadenceFont(.caption)
                        if let end = session.endedAt {
                            Text(Format.duration(end.timeIntervalSince(session.date))).cadenceFont(.body)
                        }
                    }.foregroundStyle(CadenceTheme.accentText)
                }
                .buttonStyle(.plain).accessibilityIdentifier("session.editEndTime")
            }
            Spacer()
        }
    }
}
