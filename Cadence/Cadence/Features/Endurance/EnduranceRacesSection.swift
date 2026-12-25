import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Every triathlon with its sports, T1, T2 and total.
struct EnduranceRacesSection: View {
    let races: [EnduranceRace]
    let unit: DistanceUnitPreference

    var body: some View {
        if !races.isEmpty {
            Section("Races") {
                ForEach(races) { race in
                    NavigationLink {
                        SavedActivityPage(id: race.firstWorkoutID)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: MultisportResult.name(race.result.kind)).cadenceFont(.bodySemibold)
                                Spacer(minLength: 8)
                                Text(verbatim: Format.duration(race.result.totalSeconds))
                                    .cadenceFont(.bodySemibold).monospacedDigit()
                            }
                            Text(race.start, format: .dateTime.year().month().day())
                                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            Text(verbatim: race.breakdown)
                                .cadenceFont(.caption).monospacedDigit().foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .accessibilityIdentifier("endurance.race.\(race.id.uuidString)")
                }
            }
        }
    }
}
