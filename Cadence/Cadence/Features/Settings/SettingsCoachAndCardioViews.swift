import SwiftUI
import UIKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Settings entry point for the same current, on-device insight list shown from
/// Home. It computes lazily when opened, so Settings does not add coach work to
/// the Today launch path.
struct SettingsCoachInsightsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.cadenceModelContainer) private var container
    @Environment(\.openURL) private var openURL
    @State private var insights: [Insight] = []
    @State private var isLoading = true
    @State private var weatherDenied = false

    var body: some View {
        @Bindable var settings = settings
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                Text("Weather & coaching")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Toggle("Use local weather", isOn: $settings.useWeatherForCoach)
                        .cadenceFont(.bodySemibold)
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .accessibilityIdentifier("settings.useWeatherForCoach")
                    Text("Use approximate location while the app is open to check current conditions. You can still get suggestions from your history with weather turned off.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if weatherDenied {
                        Text("Location access is off. Weather stays unavailable until you allow it in Settings.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minHeight: CadenceTheme.hitTarget)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cadenceCard()

                Text("How suggestions work")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                VStack(spacing: 0) {
                    suggestionRow(number: 1, title: "Completed workouts",
                                  detail: "This week and last week")
                    Divider().padding(.leading, 56)
                    suggestionRow(number: 2, title: "Time of day",
                                  detail: "Based on your recent history")
                    Divider().padding(.leading, 56)
                    suggestionRow(number: 3, title: "Sources",
                                  detail: "Weather and coaching details")
                }
                .cadenceCard()

                if isLoading {
                    ProgressView("Loading coach insights…")
                        .frame(maxWidth: .infinity)
                } else if !insights.isEmpty {
                    Text("Insights")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    NavigationLink {
                        CoachInsightsView(insights: insights)
                    } label: {
                        Label("All coach insights", systemImage: "lightbulb")
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("settings.coach.insights.list")
                }
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Coach preferences")
        .navigationBarTitleDisplayMode(.large)
        .accessibilityIdentifier("settings.coach.insights.list")
        .task {
            guard let container else {
                isLoading = false
                return
            }
            let snapshot = await HomeCoachModel.snapshotAsync(
                container: container,
                goal: settings.trainingGoal,
                experience: settings.experienceLevel,
                formula: settings.formula,
                schedule: settings.coachSchedulePreferences,
                profile: settings.coachPreferenceProfile,
                userAge: settings.userAge,
                constraintPolicy: settings.isPlanOverrideActive() ? .meetDeficits : .safe)
            guard !Task.isCancelled else { return }
            insights = snapshot.insights
            isLoading = false
        }
        .onChange(of: settings.useWeatherForCoach) { _, enabled in
            if enabled {
                Task {
                    let status = await HomeWeatherProvider.shared.requestAuthorizationIfNeeded()
                    weatherDenied = status == .denied || status == .restricted
                    if !HomeWeatherProvider.shared.isWeatherAuthorized() {
                        weatherDenied = true
                        settings.useWeatherForCoach = false
                    }
                }
            } else {
                weatherDenied = false
                HomeWeatherProvider.shared.cancelOutstandingAndClearCache()
            }
        }
        .task {
            let status = HomeWeatherProvider.shared.currentAuthorizationStatus()
            weatherDenied = status == .denied || status == .restricted
        }
    }

    private func suggestionRow(number: Int, title: LocalizedStringKey,
                               detail: LocalizedStringKey) -> some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Text("\(number)")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: 32, height: 32)
                .background(CadenceTheme.accentText.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text(detail)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

/// Cardio inputs are explicit and editable. A user-entered maximum outranks an
/// age estimate, while resting HR is read on-device from HealthKit and shown with
/// its source so the app never silently invents a threshold.
struct CardioIntensitySettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var maximumHRText = ""
    @State private var restingHR: Double?

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                LabeledContent("Resting HR", value: restingHR.map { "\(Int($0.rounded())) bpm" } ?? "Unavailable")
                LabeledContent("Maximum HR", value: currentMaximumText)
                Text("Heart-rate reserve is used when both values are valid. Otherwise the workout is shown as unclassified rather than receiving made-up intensity credit.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Current profile")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }

            Section {
                TextField("Optional bpm", text: $maximumHRText)
                    .keyboardType(.numberPad)
                    .cadenceFont(.body)
                    .onChange(of: maximumHRText) { _, value in
                        let number = Double(value.filter { $0.isNumber })
                        settings.cardioMaximumHROverride = number.flatMap { (100...240).contains($0) ? $0 : nil }
                    }
                if settings.cardioMaximumHROverride != nil {
                    Button("Use age estimate instead", role: .destructive) {
                        maximumHRText = ""
                        settings.cardioMaximumHROverride = nil
                    }
                    .foregroundStyle(CadenceTheme.destructive)
                }
                Text("Leave blank to use Tanaka’s age estimate when your age is set. A lab or field-tested value is preferable to an estimate.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Maximum heart rate")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }

            Section {
                NavigationLink {
                    CardioIntensityScienceView()
                } label: {
                    Label("Cardio science & credit", systemImage: "book.closed")
                }
                .accessibilityIdentifier("settings.cardioIntensity.science")
            } header: {
                Text("What the numbers mean")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
        }
        .navigationTitle("Cardio Intensity")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            maximumHRText = settings.cardioMaximumHROverride.map { String(Int($0)) } ?? ""
            let samples = await model.health.passiveReadinessSamples(days: 30)
            let values = samples.compactMap(\.restingHR).filter { $0 > 25 && $0 < 160 }.sorted()
            restingHR = values.isEmpty ? nil : values[values.count / 2]
        }
    }

    private var currentMaximumText: String {
        if let value = settings.cardioMaximumHROverride { return String(localized: "\(Int(value.rounded())) bpm · entered") }
        if let age = settings.userAge { return String(localized: "\(Int(HeartRateMaximum.tanaka(age: age).rounded())) bpm · age-estimated") }
        return String(localized: "Unavailable")
    }
}

struct CardioIntensityScienceView: View {
    var body: some View {
        List {
            Section {
                Text("Cladiron classifies each timestamped heart-rate interval independently. Heart-rate reserve is (heart rate − resting heart rate) ÷ (maximum heart rate − resting heart rate), an estimate of relative effort rather than a whole-workout average.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("With resting heart rate, below 40% reserve is below moderate; 40–<60% is moderate; 60% or more is vigorous. Without resting heart rate, 50–<70% of maximum heart rate (the app’s Z2 band) is moderate. Below-moderate minutes receive zero credit, moderate minutes count once, and vigorous minutes count twice.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Intensity")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
            Section {
                Text("Actual exercise minutes, guideline credit, training-zone time, and standardized MET-minutes are separate axes. MET-minutes describe population-level activity dose and do not replace guideline credit.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Separate measurements")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
            Section {
                Text("Strength training also induces a cardiorespiratory response. When heart rate is recorded during a strength workout (from a chest strap or your Apple Watch), its minutes are classified with the same heart-rate-reserve rules and added to your weekly cardio minutes and zone totals. Without heart-rate data, a strength workout adds no cardio credit.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Strength workouts")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
            Section {
                CoachSourcesLink(
                    citationIds: ["swainLeutholtz1997HRR", "tanakaMaxHR2001", "piercy2018PhysicalActivityGuidelines", "compendium2024AdultPhysicalActivities"] + CardioIntensityPolicy.strengthCardioCitationIDs,
                    identifier: "cardioIntensity.science.sources")
            } header: {
                Text("Sources")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Cardio Science")
        .navigationBarTitleDisplayMode(.inline)
    }
}
