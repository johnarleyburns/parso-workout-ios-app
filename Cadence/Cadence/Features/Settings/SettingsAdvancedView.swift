import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Low-frequency configuration moved off the crowded Settings root. Everything
/// here is still reachable with one extra tap from Settings → Advanced.
struct SettingsAdvancedView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settingsObject

    @State private var healthStatus: HealthAuthorizationStatus = .notDetermined
    @State private var primingPresented = false
    @State private var workoutPreferencesPresented = false

    var body: some View {
        @Bindable var settings = settingsObject
        List {
            Section("Workout Preferences") {
                Picker("Weight unit", selection: $settings.unit) {
                    ForEach(MeasurementUnitPreference.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.unit")
                Picker("Distance unit", selection: $settings.distanceUnit) {
                    ForEach(DistanceUnitPreference.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.distanceUnit")
                Picker("PR rule", selection: $settings.prRule) {
                    ForEach(PRRule.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.prRule")
                Picker("1RM formula", selection: $settings.formula) {
                    ForEach(OneRepMaxFormula.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.formula")
                Button { workoutPreferencesPresented = true } label: {
                    Label("Workout flow & defaults", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("settings.workoutPreferences")
                Toggle("Workout sounds", isOn: $settings.workoutSounds)
                    .accessibilityIdentifier("settings.workoutSounds")
                Picker("Celebrations", selection: $settings.celebrationStyle) {
                    ForEach(CelebrationStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                .accessibilityIdentifier("settings.celebrationStyle")
                Picker("Rest alerts", selection: $settings.restAlertMode) {
                    ForEach(RestAlertMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .accessibilityIdentifier("settings.restAlertMode")
            }

            settingsSection(String(localized: "Health & Sensors"),
                            identifier: "settings.section.health") {
                Button {
                    primingPresented = true
                } label: {
                    HStack {
                        Label("Apple Health", systemImage: "heart.text.square")
                        Spacer()
                        Text(statusText).foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityIdentifier("settings.health.status")
                    }
                }
                .accessibilityIdentifier("settings.health.connect")

                Toggle("Auto-save to Apple Health", isOn: $settings.autoSaveHealth)
                    .accessibilityIdentifier("settings.autoSaveHealth")

                if let lastSync = model.lastHealthCheckedAt {
                    HStack {
                        Label("Last sync", systemImage: "clock.arrow.2.circlepath")
                        Spacer()
                        Text(lastSync.formatted(date: .abbreviated, time: .shortened))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }

                NavigationLink {
                    HRMSettingsView()
                } label: {
                    Label("Heart-Rate Monitor", systemImage: "antenna.radiowaves.left.and.right")
                }
                .accessibilityIdentifier("settings.hrm")
                Text("HealthKit permissions are controlled by Apple. Cladiron's detailed sets stay on this device; only workout summaries are written to Apple Health when enabled.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            settingsSection(String(localized: "Watch Sync"),
                            identifier: "settings.section.watch") {
                HStack {
                    Label("Status", systemImage: "applewatch")
                    Spacer()
                    if model.watchSyncState.isInProgress {
                        ProgressView()
                    }
                    Text(model.watchSyncState.settingsText(lastSyncAt: model.lastWatchSyncAt))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("settings.watchSync.status")
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("Watch sync status"))
                .accessibilityValue(Text(model.watchSyncState.accessibilityText(lastConfirmedAt: model.lastWatchSyncAt)))

                HStack {
                    Label("Last confirmed by Watch", systemImage: "clock.arrow.2.circlepath")
                    Spacer()
                    Text(WatchSyncState.lastConfirmedText(model.lastWatchSyncAt))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("settings.watchSync.lastSynced")
                }

                if model.watchSyncState.isFailure || model.watchSyncState.canRetry && !model.watchSyncState.isInProgress {
                    Text(model.watchSyncState.detailText)
                        .cadenceFont(.caption)
                        .foregroundStyle(model.watchSyncState.isFailure ? .red : .secondary)
                        .accessibilityIdentifier("settings.watchSync.error")
                }

                Button {
                    model.pushSettingsContext(force: true)
                } label: {
                    if model.watchSyncState.isInProgress {
                        HStack { ProgressView(); Text("Waiting for Apple Watch…") }
                    } else {
                        Label(model.watchSyncState.isFailure ? "Retry" : "Sync now", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .disabled(model.watchSyncState.isInProgress)
                .accessibilityHint(Text("Sends settings again and waits for your Apple Watch to confirm"))
                .accessibilityIdentifier("settings.watchSync.force")
                Text("Sends units, interval defaults, workout sounds, and recent partners to the Watch app. Cladiron shows Up to date only after your Apple Watch confirms it applied them, and re-checks automatically while the app is open.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            settingsSection(String(localized: "Coach, Science & Rationale"),
                            identifier: "settings.section.coach") {
                NavigationLink {
                    CardioIntensitySettingsView()
                } label: {
                    Label("Cardio Intensity", systemImage: "waveform.path.ecg")
                }
                .accessibilityIdentifier("settings.cardioIntensity")

                NavigationLink {
                    CoachResearchUpdatesView()
                } label: {
                    HStack {
                        Label("Coach Research Updates", systemImage: "book.closed")
                        Spacer()
                        if CoachKBBadge.hasUnseenUpdate(lastSeen: settings.lastSeenCoachKBVersion) {
                            Text("New")
                                .cadenceFont(.captionSemibold)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(.green, in: Capsule())
                                .foregroundStyle(CadenceTheme.onAccent)
                                .accessibilityIdentifier("settings.coachUpdates.badge")
                        }
                    }
                }
                .accessibilityIdentifier("settings.coachUpdates")

                NavigationLink {
                    CoachMethodologyView()
                } label: {
                    Label("Coach Methodology", systemImage: "text.book.closed")
                }
                .accessibilityIdentifier("settings.coach.methodology")

                NavigationLink {
                    CoachSchedulePreferencesView()
                } label: {
                    Label("Coach & Plan", systemImage: "gearshape")
                }
                .accessibilityIdentifier("settings.coach.plan")

                NavigationLink {
                    SettingsCoachInsightsView()
                } label: {
                    Label("Coach preferences", systemImage: "lightbulb")
                }
                .accessibilityIdentifier("settings.coach.insights")

                NavigationLink {
                    CoachSaysStatusView()
                } label: {
                    Label("Coach says status", systemImage: "sparkles")
                }
                .accessibilityIdentifier("settings.coach.status")

                NavigationLink {
                    CoachAboutView()
                } label: {
                    Label("About the Coach", systemImage: "person.fill.questionmark")
                }
                .accessibilityIdentifier("settings.coach.about")
                Text("The coaching engine updates quarterly with new research. Everything else in Cladiron is free forever.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            settingsSection(String(localized: "Exercises & Exclusions"),
                            identifier: "settings.section.exercises") {
                NavigationLink {
                    TemplatesView(onStart: { _ in })
                } label: {
                    Label("Saved Workouts", systemImage: "square.stack.3d.up")
                }
                .accessibilityIdentifier("settings.savedWorkouts")

                NavigationLink {
                    CustomExerciseListView()
                } label: {
                    Label("Custom Exercises", systemImage: "figure.strengthtraining.traditional")
                }
                .accessibilityIdentifier("settings.customExercises")

                NavigationLink {
                    ExcludedExercisesView()
                } label: {
                    Label("Excluded Exercises", systemImage: "hand.raised")
                }
                .accessibilityIdentifier("settings.excludedExercises")
            }

            settingsSection(String(localized: "Data & Backup"),
                            identifier: "settings.section.data") {
                NavigationLink {
                    ImportView()
                } label: { Label("Import Workout Log", systemImage: "square.and.arrow.down") }
                    .accessibilityIdentifier("settings.import")
                NavigationLink {
                    BackupRestoreCenterView()
                } label: { Label("Backup & Restore", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("settings.export")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Advanced")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $primingPresented) {
            HealthPrimingView { status in healthStatus = status }
        }
        .sheet(isPresented: $workoutPreferencesPresented) {
            WorkoutSettingsSheet(warmupMinutes: $settings.warmupMinutes,
                                 cooldownMinutes: $settings.cooldownMinutes,
                                 restSeconds: $settings.restSeconds,
                                 autoStartRest: $settings.autoStartRest,
                                 preWorkoutCountdown: $settings.preWorkoutCountdown,
                                 autoEndOnIdle: $settings.autoEndOnIdle,
                                 idleTimeoutMinutes: $settings.idleTimeoutMinutes,
                                 plateRounding: $settings.plateRounding)
        }
    }

    @ViewBuilder
    private func settingsSection<Content: View>(
        _ title: String,
        identifier: String,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        Section {
            content()
        } header: {
            Text(title)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier(identifier)
        }
    }

    private var statusText: String {
        switch healthStatus {
        case .authorized: return String(localized: "Connected")
        case .denied: return String(localized: "Denied")
        case .unavailable: return String(localized: "Unavailable")
        case .notDetermined: return String(localized: "Not connected")
        }
    }
}
