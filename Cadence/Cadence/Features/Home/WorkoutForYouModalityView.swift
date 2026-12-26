import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct WorkoutForYouModalityView: View {
    let onSelect: (SuggestedWorkoutModality) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Text("What would you like to do?")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text("Start Workout uses your history and weekly needs to prepare one session for you to review before starting.")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(spacing: CadenceTheme.cardSpacing) {
                        ForEach(SuggestedWorkoutModality.allCases) { modality in
                            Button {
                                onSelect(modality)
                                dismiss()
                            } label: {
                                HStack(spacing: CadenceTheme.rowGap) {
                                    Image(systemName: modality.symbol)
                                        .cadenceFont(.title)
                                        .foregroundStyle(modality == .strength
                                                         ? CadenceTheme.success
                                                         : CadenceTheme.accentText)
                                        .frame(width: CadenceTheme.rowIconColumn)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                        Text(modality.displayName)
                                            .cadenceFont(.bodySemibold)
                                            .foregroundStyle(CadenceTheme.textPrimary)
                                        Text(modality == .strength
                                             ? "Muscle-group gaps and your exercise history"
                                             : "Recent cardio, weekly minutes, and intensity")
                                            .cadenceFont(.caption)
                                            .foregroundStyle(CadenceTheme.textSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(CadenceTheme.textTertiary)
                                        .accessibilityHidden(true)
                                }
                                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .cadenceCard()
                            .accessibilityIdentifier("workoutForYou.\(modality.rawValue)")
                        }
                    }
                }
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
        }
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
    @Environment(AppModel.self) private var model

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if let observation = suggestion.observation {
                        Label(observation, systemImage: "eye")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .cadenceCard()
                            .accessibilityIdentifier("suggestedCardio.observation")
                    }

                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Label(suggestion.protocolName.map { "\($0) · \(suggestion.type.displayName)" }
                              ?? suggestion.type.displayName,
                              systemImage: suggestion.type.symbol)
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        HStack(alignment: .top, spacing: CadenceTheme.cardSpacing) {
                            metric(String(localized: "Intensity"), suggestion.intensity.displayName)
                            metric(String(localized: "Duration"), String(localized: "\(suggestion.durationMinutes) min"))
                        }
                        HStack(spacing: CadenceTheme.rowGap) {
                            Label(suggestion.indoor ? "Indoor by default" : "Outdoor by default",
                                  systemImage: suggestion.indoor ? "house.fill" : "location.fill")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 0)
                            Text("Change before starting")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cadenceCard()
                    }

                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Text("Why this workout")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(suggestion.rationale)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        CoachSourcesLink(citationIds: suggestion.citationIDs,
                                         contexts: Dictionary(suggestion.citationIDs.map { ($0, String(localized: "How this personalized cardio workout is selected")) },
                                                              uniquingKeysWith: { first, _ in first }))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cadenceCard()

                    ScheduleWorkoutSection(
                        title: scheduleTitle,
                        payloadData: schedulePayloadData,
                        payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                        defaultDurationMinutes: ScheduledWorkoutDefaults.minutes(estimate: suggestion.durationMinutes),
                        hasDurationEstimate: suggestion.durationMinutes > 0,
                        onSaved: { dismiss() })

                    if startsHere { HeartRateStartSection(type: suggestion.type) }
                    VStack(spacing: CadenceTheme.cardSpacing) {
                        Button {
                            if startsHere { model.heartRateStart.commit() }
                            onStart(suggestion)
                            dismiss()
                        } label: {
                            Label("Start \(suggestion.type.displayName)", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadencePrimaryButtonStyle())
                        .accessibilityIdentifier("suggestedCardio.start")

                        if let onSuggestAnother {
                            Button {
                                onSuggestAnother(suggestion)
                            } label: {
                                Label("Suggest another", systemImage: "arrow.triangle.2.circlepath")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle())
                            .accessibilityIdentifier("suggestedCardio.another")
                            Text("Skips this one for now and recalculates. It may come back next time you open Cardio for You.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let onExclude, suggestion.protocolID != nil {
                            Button(role: .destructive) {
                                onExclude(suggestion)
                            } label: {
                                Text("Don't suggest \(suggestion.protocolName ?? suggestion.type.displayName) again")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
                            .accessibilityIdentifier("suggestedCardio.exclude")
                            Text("You can allow it again from Pick Cardio. Picking it yourself always still works.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button("Cancel") { dismiss() }
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                            .accessibilityIdentifier("suggestedCardio.cancel")
                    }
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .heartRateStartPage(suggestion.type, isActive: startsHere)
        .navigationTitle("Cardio for You")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("suggestedCardio.preview")
    }

    /// Intervals start from here; the rest go on to their own start page.
    private var startsHere: Bool { suggestion.protocolID != nil }

    private var scheduleTitle: String {
        suggestion.protocolName.map { "\($0) · \(suggestion.type.displayName)" }
            ?? suggestion.type.displayName
    }

    private var schedulePayloadData: Data {
        (try? ScheduledWorkoutStore.encode(cardioType: suggestion.type,
                                           title: scheduleTitle)) ?? Data()
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text(title)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(value)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }
}
