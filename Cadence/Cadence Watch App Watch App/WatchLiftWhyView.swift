import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 080–081 — the coach's auditable reasoning for a
/// suggested lift and its real source metadata.
struct WatchLiftWhyView: View {
    let presentation: WatchLiftWhyPresentation
    var citationIDs: [String] = []
    @Environment(\.dismiss) private var dismiss

    private var citations: [Citation] {
        citationIDs.compactMap { CitationRegistry.citation(forId: $0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                WatchTitleSubtitleCard(
                    title: String(localized: "Weekly coverage"),
                    subtitle: presentation.whyWorkout)
                    .accessibilityIdentifier("watchLift.why.workout")
                ForEach(presentation.exercises) { exercise in
                    WatchTitleSubtitleCard(
                        title: exercise.exerciseName.localizedExerciseName,
                        subtitle: exercise.whyExercise)
                        .accessibilityElement(children: .combine)
                }
                if !citations.isEmpty {
                    NavigationLink {
                        WatchCitationCard(claim: presentation.whyWorkout, citations: citations)
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "Sources"), showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchLift.why.sources")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchLift.why.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Why this lift")
        .navigationBarTitleDisplayMode(.inline)
    }
}
