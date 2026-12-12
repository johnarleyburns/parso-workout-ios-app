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
            Section {
                SupportDevelopmentCard(store: contributions.store)
            }
            .accessibilityIdentifier("settings.section.support")

            TrainingPartnersSettingsSection()

            settingsSection(String(localized: "Training"),
                            identifier: "settings.section.training") {
                NavigationLink {
                    EquipmentRestrictionsView()
                } label: {
                    Label("Restrict Equipment", systemImage: "checklist")
                }
                .accessibilityIdentifier("settings.equipmentRestrictions")
                NavigationLink {
                    WeeklyGoalsView()
                } label: {
                    Label("Weekly Goals", systemImage: "target")
                }
                .accessibilityIdentifier("settings.weeklyGoals")
                Text("Choose what is available when Cladiron suggests workouts, adds exercises, and searches Find.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                Toggle("Enable Coach says", isOn: $settings.coachSaysEnabled)
                    .accessibilityIdentifier("settings.coachSaysEnabled")
                Text("Coach says uses only Apple’s on-device Foundation Models. Your information is never sent to an external provider.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.coachSaysPrivacy")
            }

            Section {
                NavigationLink {
                    SettingsAdvancedView()
                } label: {
                    Label("Advanced Settings", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("settings.advanced")
            } header: {
                Text("Advanced")
                    .font(CadenceType.bodySemibold)
                    .accessibilityIdentifier("settings.section.advanced")
            } footer: {
                Text("Units, workout defaults, health and sensors, Watch sync, coach controls, exercises, and backup.")
            }

            settingsSection(String(localized: "Transparency & Control"),
                              identifier: "settings.section.transparency") {
                NavigationLink {
                    TransparencyCenterView()
                } label: {
                    Label("Transparency & Control", systemImage: "eye")
                }
                .accessibilityIdentifier("settings.transparency")
                Text("See what Cladiron is doing automatically, why it happened, and how to edit, stop, retry, undo, or restore it when supported.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }

            settingsSection(String(localized: "Storage"),
                              identifier: "settings.section.storage") {
                HStack {
                    Label("On this device", systemImage: "iphone")
                    Spacer()
                    Text("Local only")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("settings.storage.status")
                }
                Text("Your training history is stored on this iPhone. Cladiron does not send it to a server. Use Backup & Restore to export a complete copy or move it to a new device.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }

            settingsSection(String(localized: "About"),
                              identifier: "settings.section.about") {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About", systemImage: "info.circle")
                }
                .accessibilityIdentifier("settings.about")

                Text("Cladiron is open source and ad-free. A one-time tip is an optional way to support development — never required.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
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
                .font(CadenceType.bodySemibold)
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
        VStack(alignment: .leading, spacing: 10) {
            Button {
                attemptPurchase()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "heart.fill").foregroundStyle(.pink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.settingsTitle).font(CadenceType.bodySemibold)
                        Text(p.settingsDetail).font(CadenceType.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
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
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show Supporter badge")
                        Text("Display the heart and Supporter label on Today.")
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("settings.showSupporterBadge")
            }
            if let message = p.resultMessage {
                Divider()
                Text(message).font(CadenceType.caption).foregroundStyle(.secondary)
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
