import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// A plain-language inventory of automatic work and the controls available for
/// it. This is intentionally a settings destination: transient banners explain
/// what is happening now, while this screen explains why it happened and what
/// the user can edit, stop, retry, undo, or restore.
struct TransparencyCenterView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(ActiveWorkoutModel.self) private var active

    var body: some View {
        Form {
            Section {
                statusRow(String(localized: "Apple Health"), systemImage: "heart.text.square",
                          value: model.healthSyncStatus.detailText)
                if case .failed = model.healthSyncStatus {
                    Button(String(localized: "Retry Apple Health check")) {
                        Task { await model.requestCardioImport(.retry) }
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                }
                statusRow(String(localized: "Health restore"), systemImage: "arrow.down.heart",
                          value: model.healthRestoreStatus.detailText)
                explanationRow(
                    title: String(localized: "Apple Health import"),
                    detail: String(localized: "When Home opens and when you pull to refresh, Cladiron checks for new Watch/Health workouts and imports only records it has not already seen."),
                    control: String(localized: "You can see the current status above and repeat the check with pull-to-refresh. Imported records remain editable through History; auto-save back to Health is separately controlled below."))
                explanationRow(
                    title: String(localized: "Apple Health restore"),
                    detail: String(localized: "Restore re-reads Cladiron workouts from Apple Health, keeps newer local edits, and preserves partner sets that only exist in Cladiron."),
                    control: String(localized: "Run it again whenever Health finishes syncing to a new iPhone. A zero result can also mean Health read access is off in Settings."))
                Toggle("Auto-save workout summaries to Apple Health", isOn: Binding(
                    get: { settings.autoSaveHealth },
                    set: { settings.autoSaveHealth = $0 }))
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("transparency.autoSaveHealth")
                Text("When enabled, a completed workout may write its summary to Apple Health. The setting is off/on at your direction; detailed sets remain on this device.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await model.restoreHealthBackups() }
                } label: {
                    if model.healthRestoreStatus.isInProgress {
                        HStack(spacing: CadenceTheme.rowGap) {
                            ProgressView()
                            Text("Restoring from Apple Health…")
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        Label("Restore from Apple Health", systemImage: "arrow.down.heart")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .disabled(model.healthRestoreStatus.isInProgress)
                .accessibilityIdentifier("settings.restoreHealth")
            } header: {
                subjectHeader("Apple Health")
            }

            Section {
                statusRow(String(localized: "Watch"), systemImage: "applewatch",
                          value: model.watchSyncState.settingsText(lastSyncAt: model.lastWatchSyncAt))
                explanationRow(
                    title: String(localized: "Watch projection"),
                    detail: String(localized: "The current plan and relevant settings are sent to the paired Watch so its execution surface can reflect the phone’s latest state."),
                    control: String(localized: "Edit the source plan on iPhone, use Sync to Watch Now to retry, and inspect the Watch status and error in Settings."))
            } header: {
                subjectHeader("Watch")
            }

            Section {
                statusRow(String(localized: "Coach"), systemImage: "wand.and.stars",
                          value: model.coachRefreshInProgress
                            ? String(localized: "Updating coaching guidance…")
                            : String(localized: "No coach refresh running"))
                explanationRow(
                    title: String(localized: "Coach refresh"),
                    detail: String(localized: "Home recomputes an ephemeral coach projection after relevant history, readiness, or preference changes. It does not save or replace a user-reviewed workout."),
                    control: String(localized: "Pull down on Home to rerun the refresh. Coach guidance never changes a workout automatically. Review and edit a Lift or Custom Workout explicitly before starting or scheduling it."))
            } header: {
                subjectHeader("Coach")
            }

            Section {
                statusRow(String(localized: "Workout"), systemImage: "figure.strengthtraining.traditional",
                          value: active.isActive ? (active.isPaused ? String(localized: "Paused — user can resume or finish") : String(localized: "Active — user controls pause/finish")) : String(localized: "No active workout"))
            } header: {
                subjectHeader("Workout")
            }

            Section {
                statusRow(String(localized: "Storage"), systemImage: "iphone",
                          value: String(localized: "On this device only"))
                explanationRow(
                    title: String(localized: "On-device history"),
                    detail: String(localized: "Your workout, heart-rate, readiness, and assessment data are stored only on this iPhone. Cladiron does not send them to a server."),
                    control: String(localized: "Use Backup & Restore to export a complete JSON backup or move your data to a new device. Nothing is uploaded automatically."))
                NavigationLink {
                    BackupRestoreCenterView()
                } label: {
                    Label("Open Backup & Restore", systemImage: "square.and.arrow.up")
                }
            } header: {
                subjectHeader("Storage")
            }

            Section {
                explanationRow(
                    title: String(localized: "Supporter prompt"),
                    detail: String(localized: "The optional contribution prompt is shown only at a natural Home break after the engagement gates are met."),
                    control: String(localized: "Choose Maybe later or Don’t ask again. The contribution unlocks nothing and does not change coaching or planning."))
            } header: {
                subjectHeader("Supporter")
            } footer: {
                Text("Cladiron does not make hidden workout changes. Where a platform operation cannot be stopped in flight, this screen identifies the platform owner and gives the available retry, diagnostic, export, or recovery path.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Transparency & Control")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.transparency")
    }

    private func subjectHeader(_ title: LocalizedStringKey) -> some View {
        CadenceSectionHeader(title)
    }

    private func statusRow(_ title: String, systemImage: String, value: String) -> some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            Image(systemName: systemImage)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(title)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text(value)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    private func explanationRow(title: String, detail: String, control: String) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text(title)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Text(detail)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Control: \(control)")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}
