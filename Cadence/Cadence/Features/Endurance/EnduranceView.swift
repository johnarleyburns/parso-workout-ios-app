import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Distance by week, month and year, goals, the race plan, best times, and
/// shoes and bikes. Counts workouts from any watch or app.
struct EnduranceView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @State private var model = EnduranceHistoryModel()
    @State private var preferences = ActivityPreferences.shared
    /// nil is triathlon, which is several sports in one.
    @State private var sport: CardioType? = .run
    @State private var period: DistanceTotals.Period = .week
    @State private var goalsPresented = false
    @State private var gearEditing: GearItem?

    private var unit: DistanceUnitPreference { settings.distanceUnit }

    var body: some View {
        List {
            if let history = model.history {
                totals(history)
                if sport == nil { EnduranceRacesSection(races: history.races, unit: unit) }
                goalsSection(history)
                racePlanSection(history)
                if !history.records.isEmpty { recordsSection(history.records) }
                gearSection(history)
            } else if model.failed {
                Section {
                    Text("Your distances could not be read.").foregroundStyle(CadenceTheme.textSecondary)
                    Button("Try Again") { reload() }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Adding up your distances…").foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            bringInSection
        }
        .cadenceFont(.body)
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Distance and races")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(context.container) }
        .onReceive(NotificationCenter.default.publisher(for: .workoutHistoryChanged)) { _ in reload() }
        .sheet(isPresented: $goalsPresented) { DistanceGoalsEditor() }
        .sheet(item: $gearEditing) { item in GearEditor(item: item) { reload() } }
        .accessibilityIdentifier("endurance")
    }

    private func reload() { Task { await model.load(context.container) } }

    // MARK: Totals

    private func totals(_ history: EnduranceHistory) -> some View {
        let sports = history.sports.isEmpty ? [CardioType.run] : history.sports
        let shown = sport.map { sports.contains($0) ? $0 : sports[0] }
        let isEmpty = shown == nil ? history.races.isEmpty : history.sports.isEmpty
        return Section {
            Picker("Sport", selection: Binding(get: { shown }, set: { sport = $0 })) {
                ForEach(sports) { Text(verbatim: $0.displayName).tag(CardioType?.some($0)) }
                Text(verbatim: MultisportResult.name(.triathlon)).tag(CardioType?.none)
            }
            .accessibilityIdentifier("endurance.sport")
            if isEmpty { emptyNote(isTriathlon: shown == nil) } else {
            Picker("Period", selection: $period) {
                Text("Week").tag(DistanceTotals.Period.week)
                Text("Month").tag(DistanceTotals.Period.month)
                Text("Year").tag(DistanceTotals.Period.year)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("endurance.period")
            DistanceTotalsChart(
                totals: shown.map { DistanceTotals.series(history.entries, type: $0, period: period) }
                    ?? DistanceTotals.series(history.races.map(\.entry), period: period),
                type: shown ?? .other, period: period, unit: unit)
            }
        } header: {
            Text("Distance")
        }
    }

    private func emptyNote(isTriathlon: Bool) -> some View {
        Group {
            if isTriathlon {
                Text("Record a triathlon from Cardio, on iPhone or Apple Watch, and it shows up here with every sport, T1 and T2.")
            } else {
                Text("Runs, rides and swims with a distance show up here, whichever watch recorded them.")
            }
        }
        .foregroundStyle(CadenceTheme.textSecondary)
    }

    // MARK: Goals

    private func goalsSection(_ history: EnduranceHistory) -> some View {
        Section("Weekly distance goals") {
            ForEach(WeeklyDistanceProgress.all(goals: preferences.weeklyGoals, entries: history.entries)) { goal in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label { Text(verbatim: goal.type.displayName) } icon: { Image(systemName: goal.type.enduranceSymbol) }
                        Spacer(minLength: 8)
                        Text("\(DistanceFormat.total(goal.meters, unit: unit)) of \(DistanceFormat.total(goal.goal, unit: unit))")
                            .monospacedDigit()
                            .foregroundStyle(goal.isReached ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                    }
                    ProgressView(value: goal.fraction).tint(CadenceTheme.accent).accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
            Button(preferences.weeklyGoals.isEmpty ? "Set a weekly goal" : "Change goals") { goalsPresented = true }
                .accessibilityIdentifier("endurance.goals.edit")
        }
    }

    private func racePlanSection(_ history: EnduranceHistory) -> some View {
        Section("Race plan") {
            if let plan = preferences.racePlan {
                NavigationLink {
                    RacePlanView(entries: history.entries)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: RacePlanPresentation.name(plan.goal)).cadenceFont(.bodySemibold)
                        Text(plan.raceDate, format: .dateTime.weekday(.wide).month(.wide).day())
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                .accessibilityIdentifier("endurance.plan")
            } else {
                NavigationLink {
                    RacePlanSetupView(recent: history.recent)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Train for a race")
                        Text("5K to marathon, or a triathlon, built from what you do now.")
                            .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                .accessibilityIdentifier("endurance.plan.new")
            }
        }
    }

    // MARK: Best times

    private func recordsSection(_ records: [BestEffortRecord]) -> some View {
        Section {
            ForEach(records) { record in
                NavigationLink {
                    SavedActivityPage(id: record.workoutID)
                } label: {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: ActivityPresentation.bestEffortName(record.distance))
                            Text(record.date, format: .dateTime.year().month().day())
                                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Spacer(minLength: 8)
                        Text(verbatim: Format.duration(record.seconds)).cadenceFont(.bodySemibold).monospacedDigit()
                    }
                }
                .accessibilityIdentifier("endurance.record.\(record.distance.rawValue)")
            }
        } header: {
            Text("Best running times")
        } footer: {
            Text("The fastest stretch of each distance inside any run that has a route.")
        }
    }

    // MARK: Gear

    private func gearSection(_ history: EnduranceHistory) -> some View {
        Section("Shoes and bikes") {
            ForEach(preferences.gear) { item in
                Button { gearEditing = item } label: {
                    GearRow(item: item, meters: DistanceTotals.meters(on: item, in: history.entries), unit: unit)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("endurance.gear.item")
            }
            Button("Add shoes or a bike") { gearEditing = GearItem(name: "", kind: .shoes, isDefault: preferences.gear.isEmpty) }
                .accessibilityIdentifier("endurance.gear.add")
        }
    }

    private var bringInSection: some View {
        Section("From other apps and watches") {
            NavigationLink("Import from Strava, Garmin or files") { ActivityImportView() }
                .accessibilityIdentifier("endurance.import")
            NavigationLink("Use a Garmin watch") { GarminGuideView() }
                .accessibilityIdentifier("endurance.garmin")
        }
    }
}
