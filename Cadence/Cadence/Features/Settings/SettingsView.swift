import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Settings root (SPEC §4.14): Weekly goals, Restrict equipment, Training
/// partners, Coach says, then the ADVANCED group. Every existing setting stays
/// reachable in its grouped destination.
struct SettingsView: View {
    @Environment(ContributionCoordinator.self) private var contributions
    @Environment(AppSettings.self) private var settingsObject
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settingsObject
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    primaryGroup(coachSaysEnabled: $settings.coachSaysEnabled)
                    coachSaysPrivacyNote
                    advancedGroup
                    SupportDevelopmentCard(store: contributions.store)
                        .cadenceCard()
                        .accessibilityIdentifier("settings.section.support")
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceCircleButton(systemImage: "chevron.left",
                                    label: "Back",
                                    accessibilityIdentifier: "settings.back") {
                    dismiss()
                }
            }
        }
        .accessibilityIdentifier("settings.root")
    }

    private func primaryGroup(coachSaysEnabled: Binding<Bool>) -> some View {
        VStack(spacing: 0) {
            NavigationLink {
                WeeklyGoalsView()
            } label: {
                settingsRowLabel(title: "Weekly goals", value: nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.weeklyGoals")
            Divider().padding(.leading, CadenceTheme.cardInset)
            NavigationLink {
                EquipmentRestrictionsView()
            } label: {
                settingsRowLabel(title: "Restrict equipment", value: nil)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Restrict Equipment")
            .accessibilityIdentifier("settings.equipmentRestrictions")
            Divider().padding(.leading, CadenceTheme.cardInset)
            NavigationLink {
                TrainingPartnersSettingsDestination()
            } label: {
                settingsRowLabel(title: "Training partners", value: nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.trainingPartners")
            Divider().padding(.leading, CadenceTheme.cardInset)
            HStack(spacing: 8) {
                Text("Coach says")
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: RedesignSettingsPresenter.coachSaysValue(
                    enabled: coachSaysEnabled.wrappedValue))
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Toggle("", isOn: coachSaysEnabled)
                    .labelsHidden()
                    .tint(CadenceTheme.strength)
                    .accessibilityLabel("Enable Coach says")
                    .accessibilityIdentifier("settings.coachSaysEnabled")
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
    }

    private var coachSaysPrivacyNote: some View {
        Text("Coach says uses only Apple’s on-device Foundation Models. Your information is never sent to an external provider.")
            .cadenceFont(.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("settings.coachSaysPrivacy")
    }

    private var advancedGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ADVANCED")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settings.section.advanced")
            VStack(spacing: 0) {
                NavigationLink {
                    UnitsAndEffortSettingsView()
                } label: {
                    settingsRowLabel(
                        title: "Units and effort",
                        value: RedesignSettingsPresenter.unitsSummary(
                            unit: settingsObject.unit,
                            distanceUnit: settingsObject.distanceUnit))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.measurementUnits")
                Divider().padding(.leading, CadenceTheme.cardInset)
                NavigationLink {
                    PlatesAndBarSettingsView()
                } label: {
                    settingsRowLabel(title: "Plates and bar", value: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.platesAndBar")
                Divider().padding(.leading, CadenceTheme.cardInset)
                NavigationLink {
                    HRMSettingsView()
                } label: {
                    settingsRowLabel(title: "Heart rate sensors", value: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.heartRateSensors")
                Divider().padding(.leading, CadenceTheme.cardInset)
                NavigationLink {
                    AppleWatchAndHealthSettingsView()
                } label: {
                    settingsRowLabel(title: "Apple Watch and Health", value: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.appleWatchAndHealth")
                Divider().padding(.leading, CadenceTheme.cardInset)
                NavigationLink {
                    BackupRestoreCenterView()
                } label: {
                    settingsRowLabel(title: "Backup and export", value: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.backupAndExport")
                Divider().padding(.leading, CadenceTheme.cardInset)
                NavigationLink {
                    SettingsAdvancedView()
                } label: {
                    settingsRowLabel(
                        title: "More",
                        value: RedesignSettingsPresenter.moreSummary(
                            prRule: settingsObject.prRule,
                            formula: settingsObject.formula,
                            workoutSounds: settingsObject.workoutSounds))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.advanced")
            }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
        }
    }

    private func settingsRowLabel(title: LocalizedStringKey,
                                  value: String?) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let value, !value.isEmpty {
                Text(verbatim: value)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }
}

private struct TrainingPartnersSettingsDestination: View {
    var body: some View {
        List {
            TrainingPartnersSettingsSection()
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Training partners")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.trainingPartners.detail")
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
