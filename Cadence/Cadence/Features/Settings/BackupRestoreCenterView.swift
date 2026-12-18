import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The dedicated H6 Backup & Restore center. It explains each backup path,
/// shows durable HealthKit queue progress, and keeps destructive/ambiguous
/// operations behind the existing explicit controls.
struct BackupRestoreCenterView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(\.cadenceModelContainer) private var container

    @State private var localCounts = LocalBackupCounts()
    @State private var isRefreshing = false
    @State private var recoveringPreviousData = false
    @State private var recoveryMessage: String?

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    statusCard
                    if !settings.autoSaveHealth { healthWarningCard }
                    exportCard
                    healthCard
                    previousDataCard
                    restoreCard
                    localOnlyCard
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .navigationTitle("Backup & Restore")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.backupCenter")
        .task { await reload() }
    }

    private var statusCard: some View {
        let status = BackupCenterPresenter.status(
            autoSaveHealth: settings.autoSaveHealth,
            pendingHealthItems: model.healthBackup.lastReport.remaining,
            lastHealthError: model.healthBackup.lastReport.lastError)
        return VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("At a glance")
            statusRow(String(localized: "Apple Health"), systemImage: "heart.text.square",
                      title: status.healthTitle, detail: status.healthDetail)
            Divider()
            statusRow(String(localized: "Cladiron archive"), systemImage: "externaldrive",
                      title: String(localized: "Ready to export"),
                      detail: String(localized: "\(localCounts.sessions) strength · \(localCounts.cardio) cardio · \(localCounts.assessments) fitness tests"))
            Divider()
            statusRow(String(localized: "Restore"), systemImage: "arrow.down.heart",
                      title: restoreTitle, detail: restoreDetail)
        }
        .cadenceCard()
    }

    private var healthWarningCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Label("Apple Health backup is off", systemImage: "exclamationmark.triangle")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.attentionText)
            Text("Your Cladiron history is still available in the app and in the full JSON archive. Turn this on if you want Cladiron-authored workouts copied into Apple Health.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cadenceCard()
    }

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Export")
            Text("JSON is the lossless backup for a new device; export it from Progress › My Workouts. FIT is for cardio/activity exchange; it intentionally does not contain strength sets or preferences.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink {
                ExportView(mode: .exportOnly)
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .accessibilityIdentifier("backupCenter.export")
        }
        .cadenceCard()
    }

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Apple Health")
            Text("Apple Health stores a private summary of your workouts and supported fitness tests. Detailed partner sets, readiness entries, plan snapshots, and imported-workout notes stay in Cladiron’s full archive.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { _ = await model.healthBackup.drain(); await reload() }
            } label: {
                Label("Retry pending Health backups", systemImage: "arrow.clockwise.heart")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .disabled(model.healthBackup.lastReport.remaining == 0)
            .accessibilityIdentifier("backupCenter.retryHealth")

            Button {
                Task { await model.restoreHealthBackups(); await reload() }
            } label: {
                Group {
                    if model.healthRestoreStatus.isInProgress {
                        HStack(spacing: CadenceTheme.rowGap) {
                            ProgressView()
                            Text("Restoring from Apple Health…")
                        }
                    } else {
                        Label("Restore from Apple Health", systemImage: "arrow.down.heart")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .disabled(model.healthRestoreStatus.isInProgress)
            .accessibilityIdentifier("backupCenter.restoreHealth")
        }
        .cadenceCard()
    }

    private var previousDataCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Previous local data")
            Text("If workouts disappeared after an update, Cladiron can merge them from a previous on-device store. The current store is kept. This can also restore workouts that were permanently deleted before the update.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await recoverPreviousData() }
            } label: {
                Group {
                    if recoveringPreviousData {
                        HStack(spacing: CadenceTheme.rowGap) {
                            ProgressView()
                            Text("Scanning previous stores…")
                        }
                    } else {
                        Label("Recover Previous Data", systemImage: "clock.arrow.circlepath")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .disabled(recoveringPreviousData || container == nil)
            .accessibilityIdentifier("backupCenter.recoverPrevious")
            if let recoveryMessage {
                Text(recoveryMessage)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("backupCenter.recoveryResult")
            }
        }
        .cadenceCard()
    }

    private var restoreCard: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Full Cladiron archive")
            Text("JSON is the lossless backup for a new device; export it from Progress › My Workouts. FIT is for cardio/activity exchange; it intentionally does not contain strength sets or preferences.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink {
                ExportView(mode: .restoreOnly)
            } label: {
                Label("Restore or Import", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("backupCenter.openRestore")
        }
        .cadenceCard()
    }

    private var localOnlyCard: some View {
        Text("Your history is stored only on this device. Cladiron does not upload it to a server. Keep the JSON archive somewhere safe so you can restore it on a new device.")
            .cadenceFont(.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("backupCenter.localOnly")
    }

    private var restoreTitle: String {
        switch model.healthRestoreStatus {
        case .idle: return String(localized: "Not run this launch")
        case .restoring: return String(localized: "In progress")
        case .completed: return String(localized: "Complete")
        case .failed: return String(localized: "Needs attention")
        }
    }

    private var restoreDetail: String {
        switch model.healthRestoreStatus {
        case .idle: return String(localized: "Restore is safe to repeat after Health finishes syncing.")
        case .restoring: return String(localized: "Reading Cladiron-authored objects from Apple Health.")
        case .completed(_, let report):
            return BackupCenterPresenter.restoreSummary(inserted: report.inserted,
                                                        replaced: report.replaced,
                                                        skipped: report.skipped)
        case .failed(let message): return message
        }
    }

    private func statusRow(_ title: String, systemImage: String,
                           title value: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            Image(systemName: systemImage)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(value)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .multilineTextAlignment(.trailing)
                }
                Text(detail)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .top)
    }

    @MainActor
    private func recoverPreviousData() async {
        guard let container, !recoveringPreviousData else { return }
        guard container.configurations.contains(where: { !$0.isStoredInMemoryOnly }) else {
            recoveryMessage = String(localized: "Cladiron is using a temporary store. Restart the app before recovering previous data.")
            return
        }
        recoveringPreviousData = true
        recoveryMessage = nil
        let report = await Task.detached(priority: .userInitiated) {
            StoreRecovery.recover(into: container)
        }.value
        recoveringPreviousData = false
        if report.errors.isEmpty {
            recoveryMessage = String(localized: "Merged \(report.changedRecords) records. \(report.currentSessionsAfter) workouts are now in the live store.")
        } else {
            recoveryMessage = String(localized: "Merged \(report.changedRecords) records; \(report.errors.count) previous store(s) could not be read. \(report.currentSessionsAfter) workouts are now in the live store.")
        }
        await reload()
    }

    private func reload() async {
        guard let container, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let context = ModelContext(container)
        do {
            localCounts = LocalBackupCounts(
                sessions: try context.fetchCount(FetchDescriptor<WorkoutSession>()),
                cardio: try context.fetchCount(FetchDescriptor<CardioWorkout>()),
                assessments: try context.fetchCount(FetchDescriptor<Assessment>()))
        } catch {
            localCounts = .init()
        }
    }
}

private struct LocalBackupCounts: Equatable {
    var sessions = 0
    var cardio = 0
    var assessments = 0
}
