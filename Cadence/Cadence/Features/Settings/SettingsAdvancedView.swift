import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// "More" destination (SPEC §4.14): PR rule, 1RM formula, workout flow and
/// defaults, sounds, celebrations, coach/science screens, exercises and
/// exclusions, import/export/backup, Garmin FIT, and About. Existing
/// low-frequency settings remain reachable here.
struct SettingsAdvancedView: View {
    @Environment(AppSettings.self) private var settingsObject
    @State private var workoutPreferencesPresented = false

    var body: some View {
        @Bindable var settings = settingsObject
        List {
            Section {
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
            } header: {
                Text("Workout Preferences")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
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
                NavigationLink {
                    ExportView(mode: .exportOnly)
                } label: { Label("Export", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("settings.exportView")
                NavigationLink {
                    TransparencyCenterView()
                } label: { Label("Transparency & Control", systemImage: "eye") }
                    .accessibilityIdentifier("settings.transparency")
            }

            GarminFITImportSection()

            settingsSection(String(localized: "About"),
                            identifier: "settings.section.about") {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About", systemImage: "info.circle")
                }
                .accessibilityIdentifier("settings.about")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("More")
        .navigationBarTitleDisplayMode(.inline)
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
}

/// Units and effort (SPEC §4.14): existing weight/distance unit preferences.
/// Effort mode (RIR/RPE) remains per-workout in Strength Options because there
/// is no global effort preference to change; no new setting is invented.
struct UnitsAndEffortSettingsView: View {
    @Environment(AppSettings.self) private var settingsObject

    var body: some View {
        @Bindable var settings = settingsObject
        List {
            Section {
                Picker("Weight unit", selection: $settings.unit) {
                    ForEach(MeasurementUnitPreference.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.unit")
                Picker("Distance unit", selection: $settings.distanceUnit) {
                    ForEach(DistanceUnitPreference.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.distanceUnit")
            } header: {
                Text("Workout Preferences")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
            Section {
                Text("Effort display (RIR or RPE) is chosen during a strength workout from Options › Effort. Rest shows the same scale.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.units.effortInfo")
            } header: {
                Text("Effort")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Units and effort")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.measurementUnits.detail")
    }
}

/// Apple Watch and Health (SPEC §4.14): the existing Health & Sensors and
/// Watch Sync sections, unchanged in behavior and identifiers.
struct AppleWatchAndHealthSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settingsObject
    @State private var healthStatus: HealthAuthorizationStatus = .notDetermined
    @State private var primingPresented = false

    var body: some View {
        @Bindable var settings = settingsObject
        List {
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
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Apple Watch and Health")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $primingPresented) {
            HealthPrimingView { status in healthStatus = status }
        }
        .accessibilityIdentifier("settings.appleWatchAndHealth.detail")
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
