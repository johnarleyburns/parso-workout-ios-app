import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The Today surface always keeps Strength above Cardio. Each modality owns its
/// recommendation and completion state; neither can replace the other.
struct HomeTodayRecommendationsCard: View {
    let rows: [TodayRecommendationRow]
    let completedStrengthTitle: String?
    let completedCardioTitle: String?
    let onStart: (CoachSession) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            section(modality: .strength, completedTitle: completedStrengthTitle)
            section(modality: .cardio, completedTitle: completedCardioTitle)
        }
        .accessibilityIdentifier("home.todayRecommendations")
    }

    private func section(modality: DailyRecommendationModality,
                         completedTitle: String?) -> some View {
        let row = rows.first { $0.modality == modality }
        return VStack(alignment: .leading, spacing: 4) {
            if let completedTitle {
                completionView(modality: modality, title: completedTitle)
            } else if let row {
                rowView(row)
            } else {
                unavailableView(modality: modality)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("home.todayRecommendation.\(modality.rawValue)")
    }

    private func completionView(modality: DailyRecommendationModality, title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(modality == .strength ? "Strength Done for Today" : "Cardio Done for Today",
                  systemImage: "checkmark.circle.fill")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.achievementText)
            Text(title).cadenceFont(.bodySemibold)
            Text("Your completed \(modality.rawValue) is recorded for today.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityIdentifier("home.todayRecommendation.\(modality.rawValue).done")
    }

    private func unavailableView(modality: DailyRecommendationModality) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(modality == .strength ? "Personalized Strength for You" : "Personalized Cardio for You",
                  systemImage: modality == .strength ? "dumbbell.fill" : "heart.fill")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
            Text("No personalized \(modality.rawValue) workout is available right now.")
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    private func rowView(_ row: TodayRecommendationRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(row.modalityLabel, systemImage: row.systemImage)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                Spacer(minLength: 8)
                Text(row.badge.label)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title).cadenceFont(.bodySemibold)
                    if let duration = row.durationText {
                        Text(duration).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer(minLength: 8)
                Button { onStart(row.session) } label: {
                    Label("Start", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(CadenceTheme.accentText)
                .accessibilityLabel(Text("Start \(row.modalityLabel): \(row.title)"))
                .accessibilityIdentifier(row.startIdentifier)
            }
            if !row.rationale.isEmpty {
                Text(row.rationale).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary).lineLimit(3)
            }
            if !row.citationIds.isEmpty {
                CoachSourcesLink(
                    citationIds: row.citationIds,
                    identifier: "home.todayRecommendation.\(row.modality.rawValue).science")
            }
        }
        .accessibilityElement(children: .contain)
    }
}
