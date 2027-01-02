import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension ExerciseDetailView {
    func detailSheet<Content: View>(title: LocalizedStringKey,
                                    @ViewBuilder content: @escaping () -> Content) -> some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        content()
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") {
                        showStepsSheet = false
                        showDetailsSheet = false
                        showPreferencesSheet = false
                    }
                }
            }
        }
        .cadenceSheetChrome()
    }

    @ViewBuilder
    var detailsContent: some View {
        if exercise.isCustom { customEditBanner }
        if !volumeMuscles.isEmpty { volumeSection }
        if !exercise.volumeEligible { volumeEligibilityNotice }
        muscles
        evidence
        facets
        suggestionPreference
        if !exercise.localizedInstructions.isEmpty {
            Button {
                showDetailsSheet = false
                Task { @MainActor in
                    await Task.yield()
                    showStepsSheet = true
                }
            } label: {
                HStack(spacing: 8) {
                    Text("Steps")
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    var customEditBanner: some View {
        HStack {
            Image(systemName: "pencil.circle.fill")
                .foregroundStyle(CadenceTheme.accentText)
            VStack(alignment: .leading, spacing: 2) {
                Text("Custom Exercise")
                    .cadenceFont(.bodySemibold)
                Text("Tag muscles, equipment, and region so it counts in your stats.")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer()
            Button("Edit") { showEditSheet = true }
                .buttonStyle(.borderedProminent).controlSize(.small)
        }
        .cadenceCard()
    }

    var suggestionPreference: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggestion Preferences")
                .cadenceFont(.bodySemibold)
            if let record = activeExclusion {
                Label("Excluded from automatic suggestions", systemImage: "hand.raised.fill")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.attentionText)
                Text("Reason: \(record.reason.displayName)")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Button("Allow This Exercise in Suggestions") {
                    try? ExerciseSuggestionExclusionStore.allow(record, in: context)
                    appModel.pushSettingsContext()
                }
                .buttonStyle(.bordered)
            } else {
                Text("This affects automatic suggestions only. The exercise remains available for manual plans and logging.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Button("Don't Suggest This Exercise") {
                    showPreferencesSheet = false
                    Task { @MainActor in
                        await Task.yield()
                        showExclusionSheet = true
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("exercise.suggestionPreferences")
    }

    private var activeExclusion: ExerciseSuggestionExclusion? {
        let key = ExerciseSuggestionExclusionKey.forExercise(exercise)
        return exclusions.first { $0.isActive && $0.exerciseKey == key }
    }
}
