import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct WorkoutForYouModalityView: View {
    let onSelect: (SuggestedWorkoutModality) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("What would you like to do?")
                .font(CadenceType.bodySemibold)
            Text("Start Workout uses your history and weekly needs to prepare one session for you to review before starting.")
                .font(CadenceType.body)
                .foregroundStyle(.secondary)

            ForEach(SuggestedWorkoutModality.allCases) { modality in
                Button {
                    onSelect(modality)
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: modality.symbol)
                            .font(CadenceType.title)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(modality.displayName)
                                .font(CadenceType.bodySemibold)
                            Text(modality == .strength
                                 ? "Muscle-group gaps and your exercise history"
                                 : "Recent cardio, weekly minutes, and intensity")
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.actionButtonHeight), alignment: .leading)
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderedProminent)
                .tint(modality == .strength ? .green : .blue)
                .accessibilityIdentifier("workoutForYou.\(modality.rawValue)")
            }

            Spacer()
        }
        .padding(CGFloat(LayoutMetrics.pagePadding))
        .navigationTitle("Start Workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                    .accessibilityIdentifier("workoutForYou.cancel")
            }
        }
    }
}

struct SuggestedCardioPreviewView: View {
    let suggestion: CardioSuggestion
    let onStart: (CardioSuggestion) -> Void
    var onSuggestAnother: ((CardioSuggestion) -> Void)? = nil
    var onExclude: ((CardioSuggestion) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let observation = suggestion.observation {
                    Label(observation, systemImage: "eye")
                        .font(CadenceType.body)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("suggestedCardio.observation")
                }
                Label(suggestion.protocolName.map { "\($0) · \(suggestion.type.displayName)" }
                      ?? suggestion.type.displayName,
                      systemImage: suggestion.type.symbol)
                    .font(CadenceType.title)
                HStack(spacing: 12) {
                    metric(String(localized: "Duration"), "\(suggestion.durationMinutes) min")
                    metric(String(localized: "Intensity"), suggestion.intensity.displayName)
                }
                HStack {
                    Label(suggestion.indoor ? "Indoor by default" : "Outdoor by default",
                          systemImage: suggestion.indoor ? "house.fill" : "location.fill")
                    Spacer()
                    Text("Change before starting")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                }
                .font(CadenceType.body)
                .padding(12)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))

                Text("Why this workout")
                    .font(CadenceType.bodySemibold)
                Text(suggestion.rationale)
                    .font(CadenceType.body)
                    .foregroundStyle(.secondary)

                CoachSourcesLink(citationIds: suggestion.citationIDs,
                                 contexts: Dictionary(suggestion.citationIDs.map { ($0, String(localized: "How this personalized cardio workout is selected")) },
                                                      uniquingKeysWith: { first, _ in first }))

                ScheduleWorkoutSection(
                    title: scheduleTitle,
                    payloadData: schedulePayloadData,
                    payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                    defaultDurationMinutes: ScheduledWorkoutDefaults.minutes(
                        estimate: suggestion.durationMinutes),
                    onSaved: { dismiss() })
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary,
                                in: RoundedRectangle(cornerRadius: 16))

                Button {
                    onStart(suggestion)
                    dismiss()
                } label: {
                    Label("Start \(suggestion.type.displayName)", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .accessibilityIdentifier("suggestedCardio.start")

                if let onSuggestAnother {
                    Button {
                        onSuggestAnother(suggestion)
                    } label: {
                        Label("Suggest another", systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("suggestedCardio.another")
                    Text("Skips this one for now and recalculates. It may come back next time you open Cardio for You.")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                }

                if let onExclude, suggestion.protocolID != nil {
                    Button(role: .destructive) {
                        onExclude(suggestion)
                    } label: {
                        Text("Don't suggest \(suggestion.protocolName ?? suggestion.type.displayName) again")
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("suggestedCardio.exclude")
                    Text("You can allow it again from Pick Cardio. Picking it yourself always still works.")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                }

                Button("Cancel") { dismiss() }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("suggestedCardio.cancel")
            }
            .padding(CGFloat(LayoutMetrics.pagePadding))
        }
        .navigationTitle("Cardio for You")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("suggestedCardio.preview")
    }

    private var scheduleTitle: String {
        suggestion.protocolName.map { "\($0) · \(suggestion.type.displayName)" }
            ?? suggestion.type.displayName
    }

    private var schedulePayloadData: Data {
        (try? ScheduledWorkoutStore.encode(cardioType: suggestion.type,
                                           title: scheduleTitle)) ?? Data()
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(CadenceType.caption).foregroundStyle(.secondary)
            Text(value).font(CadenceType.bodySemibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}
