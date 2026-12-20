import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension Notification.Name {
    /// Assessment results are stored separately from workout history; the Home
    /// observation bar listens for this to refresh only its own cached feed.
    static let assessmentHistoryChanged = Notification.Name("cadence.assessmentHistoryChanged")
}

/// Compact Home entry to the cited Observations feed. It sits directly under
/// Yoga, uses the same 52 pt row, and shows only the top observation. The full
/// card — clear all, every suggestion fully expanded, no show more/less — lives in the sheet.
///
/// The observation feed is loaded by this child view through a cached,
/// content-addressed background service. Observation updates never touch the
/// Home Coach snapshot, dashboard, Today suggestion, or recommendation state,
/// so they cannot trigger Home reloads or recommendation flashes.
struct HomeObservationsBar: View {
    let dismissedKeysRaw: String
    let passiveSamples: [PassiveReadinessSample]
    let onClearAll: ([String]) -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.cadenceModelContainer) private var container
    @Environment(\.scenePhase) private var scenePhase
    @State private var suggestions: [HomeSuggestion] = []
    @State private var presented = false
    @State private var expanded = false
    @State private var refreshToken = UUID()

    private var visibleSuggestions: [HomeSuggestion] {
        let dismissed = ProgressObservationFeed.dismissedKeys(raw: dismissedKeysRaw)
        return suggestions.filter { !dismissed.contains($0.sourceClaimKey) }
    }

    private var presentation: HomeObservationBarPresentation {
        HomeObservationBarPresenter.make(suggestions: visibleSuggestions)
    }

    var body: some View {
        Button {
            expanded = false
            presented = true
        } label: {
            row
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(presentation.title))
        .accessibilityValue(Text(presentation.subtitle))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.observations")
        .sheet(isPresented: $presented) {
            NavigationStack {
                ScrollView {
                    ObservationsSection(
                        suggestions: visibleSuggestions,
                        expanded: $expanded,
                        onClearAll: {
                            onClearAll(visibleSuggestions.map(\.sourceClaimKey))
                            expanded = false
                        },
                        allExpanded: true)
                    .padding(.horizontal)
                    .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                }
                .navigationTitle("Observations")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        CadenceToolbarIconButton(
                            systemImage: "checkmark",
                            label: "Done",
                            accessibilityIdentifier: "home.observations.done") {
                                presented = false
                            }
                    }
                }
            }
        }
        .task(id: refreshToken) {
            await loadObservations()
        }
        .onReceive(NotificationCenter.default.publisher(for: .workoutHistoryChanged)) { _ in
            refreshToken = UUID()
        }
        .onReceive(NotificationCenter.default.publisher(for: .assessmentHistoryChanged)) { _ in
            refreshToken = UUID()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            refreshToken = UUID()
        }
        .onChange(of: passiveSamples) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.trainingGoal) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.experienceLevel) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.formula) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.coachSchedulePreferences) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.coachPreferenceProfile) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.userAge) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.cardioMaximumHROverride) { _, _ in refreshToken = UUID() }
        .onChange(of: settings.coachPlanOverrideWeekKey) { _, _ in refreshToken = UUID() }
    }

    @MainActor
    private func loadObservations() async {
        // Restore the last same-day payload without clearing what is already on
        // screen; the background resolver validates it against the full content
        // fingerprint and replaces it only when the evidence actually changed.
        if suggestions.isEmpty,
           let restored = await HomeObservationSnapshotService.shared.restoreLatest(),
           !Task.isCancelled,
           suggestions.isEmpty,
           restored.suggestions != suggestions {
            suggestions = restored.suggestions
        }
        guard let container else { return }
        let settingsSnapshot = HomeObservationSettingsSnapshot(
            goal: settings.trainingGoal,
            experience: settings.experienceLevel,
            formula: settings.formula,
            schedule: settings.coachSchedulePreferences,
            profile: settings.coachPreferenceProfile,
            userAge: settings.userAge,
            cardioMaximumHROverride: settings.cardioMaximumHROverride,
            overrideWeekKey: settings.coachPlanOverrideWeekKey)
        let payload = await HomeObservationSnapshotService.shared.resolve(
            container: container,
            settings: settingsSnapshot,
            passiveSamples: passiveSamples)
        guard let payload, !Task.isCancelled else { return }
        if payload.suggestions != suggestions {
            suggestions = payload.suggestions
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(.purple)
                .accessibilityHidden(true)
                .frame(width: CadenceTheme.rowIconColumn, height: CadenceTheme.rowIconColumn)
                .background(.purple.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.title)
                    .cadenceFont(.bodySemibold)
                Text(presentation.subtitle)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .lineLimit(1, reservesSpace: false)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .padding(.horizontal, CadenceTheme.cardInset)
        .background(CadenceTheme.cardBackground,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .contentShape(Rectangle())
    }
}
