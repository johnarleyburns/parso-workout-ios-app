import SwiftUI
import CadenceCore

/// Always-expanded rationale body. The Why page owns this content now, so it
/// never hides the workout explanation or the per-exercise reasons behind
/// another disclosure chevron.
struct RecommendationRationaleContent: View {
    let rationale: SuggestedWorkoutRationale

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            Text(rationale.whyWorkout)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(rationale.exercises, id: \.exerciseName) { exercise in
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("Why this exercise: \(exercise.exerciseName.localizedExerciseName)")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(exercise.whyExercise)
                    Text(exercise.whySetRep)
                }
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Detailed recommendation reasoning is available on demand so the plan
/// remains scannable while every selection remains auditable.
struct RecommendationRationaleDisclosure: View {
    let rationale: SuggestedWorkoutRationale
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            RecommendationRationaleContent(rationale: rationale)
                .padding(.top, 8)
        } label: {
            Label("WHY: this workout", systemImage: "questionmark.circle")
                .cadenceFont(.bodySemibold)
        }
        .tint(CadenceTheme.link)
        .accessibilityIdentifier("recommendationRationale")
    }
}

struct RecommendationRationaleSheet: View {
    let rationale: SuggestedWorkoutRationale
    var citationIDs: [String] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                    Text("Why this workout")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    RecommendationRationaleContent(rationale: rationale)
                    CoachSourcesLink(citationIds: citationIDs, identifier: "home.hero.why.science")
                }
                .padding(CadenceTheme.pagePaddingCompact)
                .cadenceCard()
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Recommendation WHY")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
    }
}
