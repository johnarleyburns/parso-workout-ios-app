import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The whole race on the page of any of its legs: sports, transitions, total.
struct RaceResultSection: View {
    let workout: CardioWorkout
    let unit: DistanceUnitPreference
    @Query private var nearby: [CardioWorkout]

    init(workout: CardioWorkout, unit: DistanceUnitPreference) {
        self.workout = workout
        self.unit = unit
        let from = workout.start.addingTimeInterval(-86_400), to = workout.start.addingTimeInterval(86_400)
        _nearby = Query(filter: #Predicate<CardioWorkout> { $0.deletedAt == nil && $0.start > from && $0.start < to })
    }

    var body: some View {
        if let race = workout.activityDetail.multisport,
           let result = MultisportResult(workouts: nearby, raceID: race.raceID), result.legs.count > 1 {
            Section {
                ForEach(Array(result.rows.enumerated()), id: \.offset) { _, row in
                    switch row {
                    case .leg(let leg):
                        line(Text(verbatim: leg.type.displayName), detail: distance(leg), seconds: leg.seconds)
                    case .transition(let number, let seconds):
                        line(Text("Transition \(number)"), detail: nil, seconds: seconds)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                HStack {
                    Text("Total")
                    Spacer(minLength: 8)
                    Text(verbatim: Format.duration(result.totalSeconds)).monospacedDigit()
                }
                .cadenceFont(.bodySemibold)
                .accessibilityElement(children: .combine)
            } header: {
                Text(verbatim: MultisportResult.name(result.kind))
            }
            .accessibilityIdentifier("cardioDetail.race")
        }
    }

    private func line(_ title: Text, detail: String?, seconds: TimeInterval) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            title
            Spacer(minLength: 8)
            if let detail { Text(verbatim: detail).foregroundStyle(CadenceTheme.textSecondary) }
            Text(verbatim: Format.duration(seconds))
        }
        .cadenceFont(.body)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }

    private func distance(_ leg: MultisportRace.Leg) -> String? {
        guard leg.meters > 0 else { return nil }
        guard leg.type == .swim else { return DistanceFormat.distance(leg.meters, unit: unit) }
        let pool = nearby.first { $0.start == leg.start }?.activityDetail.poolLengthMeters
        return DistanceFormat.swimDistance(leg.meters, yards: DistanceFormat.usesYards(poolLengthMeters: pool, unit: unit))
    }
}
