import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Every week of a plan, with what is done and what is next.
struct RacePlanWeeksView: View {
    let plan: RacePlan
    let states: [UUID: RacePlanProgress.State]
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ForEach(plan.weeks) { week in
            Section {
                ForEach(week.sessions) { session in row(session) }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Week \(week.number) · \(RacePlanPresentation.phase(week.phase))")
                    Text(verbatim: RacePlanPresentation.weekSummary(week, unit: settings.distanceUnit))
                        .cadenceFont(.caption)
                }
                .textCase(nil)
            }
        }
    }

    private func row(_ session: RacePlanSession) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol(session)).foregroundStyle(tint(session)).accessibilityLabel(stateLabel(session))
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: RacePlanPresentation.title(session.kind)).cadenceFont(.bodySemibold)
                    Spacer(minLength: 8)
                    Text(verbatim: session.kind == .race ? RacePlanPresentation.name(plan.goal)
                         : RacePlanPresentation.distance(session, unit: settings.distanceUnit)).monospacedDigit()
                }
                Text(session.date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                Text(verbatim: RacePlanPresentation.how(session.kind))
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func symbol(_ session: RacePlanSession) -> String {
        switch states[session.id] {
        case .done: return "checkmark.circle.fill"
        case .missed: return "minus.circle"
        default: return session.kind == .race ? "flag.checkered" : session.type.enduranceSymbol
        }
    }

    private func tint(_ session: RacePlanSession) -> Color {
        states[session.id] == .missed ? CadenceTheme.textSecondary : CadenceTheme.accentText
    }

    private func stateLabel(_ session: RacePlanSession) -> Text {
        switch states[session.id] {
        case .done: return Text("racePlan.sessionsDone")
        case .missed: return Text("Not done")
        case .today: return Text("Today")
        default: return Text(verbatim: "")
        }
    }
}

struct RacePlanView: View {
    let entries: [DistanceEntry]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var removePresented = false
    @State private var problem = false

    var body: some View {
        List {
            if let plan = ActivityPreferences.shared.racePlan {
                let states = RacePlanProgress.states(plan, entries: entries)
                Section {
                    LabeledContent("Race") { Text(verbatim: RacePlanPresentation.name(plan.goal)) }
                    LabeledContent("Date") { Text(plan.raceDate, format: .dateTime.weekday(.wide).month(.wide).day()) }
                    LabeledContent("racePlan.sessionsDone") { Text("\(states.values.filter { $0 == .done }.count) of \(plan.sessions.count)") }
                    CoachSourcesLink(citationIds: RacePlan.citationIDs(for: plan.goal), identifier: "racePlan.science")
                } footer: {
                    Text("A session counts as done when a workout of that sport covers at least 70% of its distance, on the day or one day either side. Workouts from a Garmin or any other watch count. Move or skip sessions in Calendar.")
                }
                RacePlanWeeksView(plan: plan, states: states)
                Section {
                    Button("Remove plan", role: .destructive) { removePresented = true }
                        .accessibilityIdentifier("racePlan.remove")
                    if problem { Text("The plan could not be removed. Try again.").foregroundStyle(CadenceTheme.destructive) }
                }
            }
        }
        .cadenceFont(.body)
        .navigationTitle("Race plan")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Remove this plan?", isPresented: $removePresented, titleVisibility: .visible) {
            Button("Remove plan", role: .destructive, action: remove)
        } message: {
            Text("Sessions still ahead leave your Calendar. Workouts you did stay.")
        }
    }

    private func remove() {
        guard let plan = ActivityPreferences.shared.racePlan else { return }
        do {
            try RacePlanCalendar.removeUpcoming(plan, in: context)
            ActivityPreferences.shared.racePlan = nil
            NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: nil)
            dismiss()
        } catch {
            problem = true
        }
    }
}
