import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Asks for the race, shows the whole plan, and adds it to the Calendar only
/// when the person says so.
struct RacePlanSetupView: View {
    let recent: RecentTraining
    @Environment(AppSettings.self) private var settings
    @State private var goal: RaceGoal = .fiveK
    @State private var raceDate = Calendar.current.date(byAdding: .weekOfYear, value: 10, to: Date()) ?? Date()
    @State private var days = 4
    @State private var longDay = 7
    @State private var startTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var proposal: RacePlanBuilder.Proposal?
    @State private var reviewPresented = false
    @State private var problem: String?

    private var unit: DistanceUnitPreference { settings.distanceUnit }

    var body: some View {
        Form {
            Section("Your race") {
                Picker("Race", selection: $goal) {
                    ForEach(RaceGoal.allCases) { Text(verbatim: RacePlanPresentation.name($0)).tag($0) }
                }
                .accessibilityIdentifier("racePlan.goal")
                DatePicker("Race date", selection: $raceDate, in: Date()..., displayedComponents: .date)
                    .accessibilityIdentifier("racePlan.date")
            }
            Section("Your week") {
                Stepper("\(days) days a week", value: $days, in: (goal.isTriathlon ? 4 : 3)...6)
                Picker("Long run day", selection: $longDay) {
                    ForEach(1...7, id: \.self) { day in
                        Text(verbatim: Calendar.current.standaloneWeekdaySymbols[day - 1]).tag(day)
                    }
                }
                DatePicker("Start time", selection: $startTime, displayedComponents: .hourAndMinute)
            }
            Section {
                fact("Longest run", recent.longestRunMeters)
                fact("Running each week", recent.weeklyRunMeters)
                if goal.isTriathlon { fact("Longest ride", recent.longestRideMeters) }
            } header: {
                Text("Your last 30 days")
            } footer: {
                Text("The plan starts from these. They count every workout with a distance, from iPhone, Apple Watch, Garmin or files. With no recent runs it starts at 3 km (1.9 mi).")
            }
            Section {
                Button("See the plan", action: make)
                    .accessibilityIdentifier("racePlan.make")
                if let problem { Text(verbatim: problem).foregroundStyle(CadenceTheme.destructive) }
            } footer: {
                Text("Nothing is added to your Calendar until you have looked at it.")
            }
        }
        .cadenceFont(.body)
        .navigationTitle("Train for a race")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: goal) { _, new in if new.isTriathlon { days = max(4, days) } }
        .navigationDestination(isPresented: $reviewPresented) {
            if let proposal { RacePlanReviewView(proposal: proposal, startMinutes: startMinutes) }
        }
    }

    private var startMinutes: Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: startTime)
        return (parts.hour ?? 7) * 60 + (parts.minute ?? 0)
    }

    private func fact(_ title: LocalizedStringKey, _ meters: Double) -> some View {
        LabeledContent(title) { Text(verbatim: DistanceFormat.total(meters, unit: unit)).monospacedDigit() }
    }

    private func make() {
        do {
            proposal = try RacePlanBuilder.build(.init(goal: goal, raceDate: raceDate, days: days, longDay: longDay), recent: recent)
            problem = nil
            reviewPresented = true
        } catch {
            problem = RacePlanPresentation.failure(error)
        }
    }
}

struct RacePlanReviewView: View {
    let proposal: RacePlanBuilder.Proposal
    let startMinutes: Int
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var problem = false
    @State private var added = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: RacePlanPresentation.name(proposal.plan.goal)).cadenceFont(.title)
                    Text(proposal.plan.raceDate, format: .dateTime.weekday(.wide).month(.wide).day().year())
                        .foregroundStyle(CadenceTheme.textSecondary)
                    if proposal.isShortOnTime {
                        Label("This is short notice. The longest training run would only reach \(DistanceFormat.total(proposal.longestRunMeters, unit: settings.distanceUnit)). A later or shorter race would be safer.",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(CadenceTheme.warning)
                            .accessibilityIdentifier("racePlan.shortNotice")
                    }
                    Text("No run grows more than 10% past your longest of the last 30 days, every fourth week is lighter, most running is easy, and distance drops before the race.")
                }
                CoachSourcesLink(citationIds: RacePlan.citationIDs(for: proposal.plan.goal), identifier: "racePlan.science")
            } footer: {
                Text("General guidance, not medical advice. If something hurts, skip the session; ask a doctor first if you have a health condition.")
            }
            RacePlanWeeksView(plan: proposal.plan, states: [:])
        }
        .cadenceFont(.body)
        .navigationTitle("Review plan")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                if problem { Text("The plan could not be added. Nothing was changed.").foregroundStyle(CadenceTheme.destructive) }
                Button(action: add) {
                    Text(added ? "Added to Calendar" : "Add \(proposal.plan.sessions.count) sessions to Calendar")
                        .cadenceFont(.primaryAction)
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight)
                }
                .buttonStyle(.borderedProminent)
                .disabled(added)
                .accessibilityIdentifier("racePlan.add")
            }
            .padding()
            .background(.bar)
        }
    }

    private func add() {
        do {
            ActivityPreferences.shared.racePlan = try RacePlanCalendar.add(
                proposal.plan, startingAt: startMinutes, unit: settings.distanceUnit, in: context)
            added = true
            problem = false
            Haptics.selection()
            NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: nil)
            dismiss()
        } catch {
            problem = true
        }
    }
}
