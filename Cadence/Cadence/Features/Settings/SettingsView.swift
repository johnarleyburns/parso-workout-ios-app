import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct SettingsView: View {
    @Environment(ContributionCoordinator.self) private var contributions
    @Environment(AppSettings.self) private var settingsObject

    var body: some View {
        @Bindable var settings = settingsObject
        List {
            settingsSection("Training preferences",
                            identifier: "settings.section.preferences") {
                NavigationLink {
                    WeeklyGoalsView()
                } label: {
                    Label("Weekly Goals", systemImage: "target")
                }
                .accessibilityIdentifier("settings.weeklyGoals")
            }

            settingsSection("Equipment",
                            identifier: "settings.section.equipment") {
                NavigationLink {
                    EquipmentRestrictionsView()
                } label: {
                    Label("Restrict Equipment", systemImage: "checklist")
                }
                .accessibilityIdentifier("settings.equipmentRestrictions")
                Text("Choose what is available when Cladiron suggests workouts, adds exercises, and searches Find.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            TrainingPartnersSettingsSection()

            settingsSection("Coaching",
                            identifier: "settings.section.guidance") {
                Toggle("Enable Coach says", isOn: $settings.coachSaysEnabled)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("settings.coachSaysEnabled")
                Text("Coach says uses only Apple’s on-device Foundation Models. Your information is never sent to an external provider.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("settings.coachSaysPrivacy")
            }

            settingsSection("Data and privacy",
                            identifier: "settings.section.privacy") {
                NavigationLink {
                    TransparencyCenterView()
                } label: {
                    Label("Transparency & Control", systemImage: "eye")
                }
                .accessibilityIdentifier("settings.transparency")
                Text("See what Cladiron is doing automatically, why it happened, and how to edit, stop, retry, undo, or restore it when supported.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Divider()
                HStack(spacing: CadenceTheme.rowGap) {
                    Label("On this device", systemImage: "iphone")
                    Spacer()
                    Text("Local only")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("settings.storage.status")
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                Text("Your training history is stored on this iPhone. Cladiron does not send it to a server. Use Backup & Restore to export a complete copy or move it to a new device.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            Section {
                NavigationLink {
                    SettingsAdvancedView()
                } label: {
                    Label("Advanced Settings", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("settings.advanced")
            } header: {
                CadenceSectionHeader("Advanced")
                    .accessibilityIdentifier("settings.section.advanced")
            } footer: {
                Text("Units, workout defaults, health and sensors, Watch sync, coach controls, exercises, and backup.")
            }

            settingsSection("About and support",
                            identifier: "settings.section.about") {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About", systemImage: "info.circle")
                }
                .accessibilityIdentifier("settings.about")

                Text("Cladiron is open source and ad-free. A one-time tip is an optional way to support development — never required.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            Section {
                SupportDevelopmentCard(store: contributions.store)
            }
            .accessibilityIdentifier("settings.section.support")
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(
        _ title: LocalizedStringKey,
        identifier: String,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        Section {
            content()
        } header: {
            CadenceSectionHeader(title)
                .accessibilityIdentifier(identifier)
        }
    }
}

struct SupportDevelopmentCard: View {
    let store: ContributionStore
    @Environment(AppSettings.self) private var settingsObject
    @State private var purchase = SupporterPurchaseState()
    #if DEBUG
    @State private var didAttemptScreenshotPurchase = false
    #endif

    var body: some View {
        let p = SupporterSurfacePresentation(
            isSupporter: store.isSupporter, result: purchase.result, productName: "Cladiron")
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Button {
                attemptPurchase()
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(width: CadenceTheme.rowIconColumn)
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(p.settingsTitle)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text(p.settingsDetail)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!p.isPurchaseEnabled)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(SupporterAccessibility.card)
            if store.isSupporter {
                Divider()
                Toggle(isOn: Binding(
                    get: { settingsObject.showSupporterBadge },
                    set: { settingsObject.showSupporterBadge = $0 }
                )) {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text("Show Supporter badge")
                        Text("Display the heart and Supporter label on Today.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .accessibilityIdentifier("settings.showSupporterBadge")
            }
            if let message = p.resultMessage {
                Divider()
                Text(message)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.support.result")
            }
        }
        .padding(.vertical, 4)
        .onAppear { attemptScreenshotPurchaseIfNeeded() }
    }

    private func attemptScreenshotPurchaseIfNeeded() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotPurchaseAttempt"),
              !didAttemptScreenshotPurchase else { return }
        didAttemptScreenshotPurchase = true
        attemptPurchase()
        #endif
    }

    private func attemptPurchase() {
        guard purchase.begin() else { return }
        Task {
            do {
                let ok = try await store.purchase()
                purchase.finish(ok ? .verifiedSuccess : .cancelledOrPending)
            } catch {
                purchase.finish(.failure(message: error.localizedDescription))
            }
        }
    }
}
