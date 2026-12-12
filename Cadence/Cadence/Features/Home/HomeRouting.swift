import Foundation
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// What to launch once the countdown finishes.
struct PendingWorkout: Identifiable {
    let id = UUID()
    enum Kind { case strength, plan(WorkoutPlan, [Int]?), reuse(WorkoutSession), outdoor(CardioType), interval(IntervalLaunch), timer(CardioType), swim, cardioSetup(WorkoutType)
        var isStrength: Bool {
            switch self {
            case .strength, .plan, .reuse: true
            case .outdoor, .interval, .timer, .swim, .cardioSetup: false
            }
        }
        var cardioType: CardioType? {
            switch self {
            case .outdoor(let c), .timer(let c): return c
            case .interval(let l): return l.saveType
            case .swim: return .swim
            case .cardioSetup(let type): return type.cardioType
            case .strength, .plan, .reuse: return nil
            }
        }
    }
    let kind: Kind
}

struct CombinedSessionLaunch: Identifiable {
    let id: UUID
    let session: Session
    let lease: LiveWorkoutLease

    init(session: Session, lease: LiveWorkoutLease) {
        self.id = session.id
        self.session = session
        self.lease = lease
    }
}

enum WorkoutStartCue {
    case countdown, single, none

    /// The audible countdown is three ticks plus the start alert; the workout
    /// clock must not run until it finishes.
    static let countdownLeadIn: TimeInterval = 3
}

/// Pushed destinations reachable from Home.
enum HomeRoute: Hashable {
    case settings, coach, coachPreferences, savedWorkouts
    case history, plannedWorkouts
    case plannedWorkoutDetail(UUID)
    case workoutEditor(EditablePlan)
    case customExercises
    case equipmentRestrictions
    case runAssessment(AssessmentKind)
    case exerciseDetail(UUID)
}

/// History destinations carry stable identifiers only. SwiftData models are
/// resolved at the destination boundary, never stored in NavigationPath.
enum HistorySummaryRoute: Hashable {
    case strength(UUID)
    case strengthFocused(UUID, UUID?)
    case cardio(UUID)
}

struct MissingWorkoutRouteView: View {
    var body: some View {
        ContentUnavailableView(
            "Workout unavailable",
            systemImage: "exclamationmark.triangle",
            description: Text("This workout is no longer available in local history. Return and try another workout."))
    }
}

/// Resolves history routes in the destination's own SwiftData query. Home's
/// compact My Workouts rows are prepared asynchronously, and resolving a tap
/// against that parent snapshot could briefly produce the generic unavailable
/// surface even though the tapped record was present in the store.
struct HomeHistoryDestinationView: View {
    let route: HistorySummaryRoute
    @Binding var path: NavigationPath

    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse)
    private var sessions: [WorkoutSession]
    @Query(sort: \CardioWorkout.start, order: .reverse)
    private var cardio: [CardioWorkout]

    var body: some View {
        switch route {
        case .strength(let id):
            if let session = sessions.first(where: { $0.id == id }) {
                WorkoutSummaryView(
                    data: .from(session: session),
                    onEdit: { path.append(HistorySummaryRoute.strengthFocused(id, nil)) },
                    onEditCardioMinutes: { mod, vig in
                        try ManualCardioMinutesSaver.save(
                            session: session, moderate: mod, vigorous: vig,
                            persist: { try context.save() }).get()
                    })
            } else {
                MissingWorkoutRouteView()
            }
        case .strengthFocused(let id, let exerciseID):
            if let session = sessions.first(where: { $0.id == id }) {
                SessionView(session: session, initiallyExpandedExerciseID: exerciseID)
            } else {
                MissingWorkoutRouteView()
            }
        case .cardio(let id):
            if let workout = cardio.first(where: { $0.id == id }) {
                CardioDetailView(workout: workout)
            } else {
                MissingWorkoutRouteView()
            }
        }
    }
}

/// Debug/UI-test-only route diagnostics. It intentionally contains no workout
/// contents or health data; it records only the route boundary and failure.
struct HomeRouteDiagnostics: Equatable, Sendable {
    let route: String
    let source: String
    let requestID: UUID
    let failureReason: String?
}

/// A route must fail visibly and recoverably. In particular, an older or
/// partially migrated scheduled payload must never leave SwiftUI on a blank
/// destination (the field-tested yellow warning page).
enum HomeRouteFailure: Identifiable {
    case scheduledWorkout(UUID)

    var id: String {
        switch self {
        case .scheduledWorkout(let id): "scheduled-workout-\(id.uuidString)"
        }
    }

    var title: String { String(localized: "Couldn't open this workout") }

    var message: String {
        switch self {
        case .scheduledWorkout:
            String(localized: "This saved workout draft could not be read. It is still saved; try opening it again from Saved drafts.")
        }
    }
}

/// Read-only preview of a scheduled workout. The route carries only the stable
/// id; the record is resolved here so a deleted or undecodable payload shows
/// the recoverable unavailable state instead of a blank destination.
struct PlannedWorkoutDetailView: View {
    let id: UUID
    let onStart: (ScheduledWorkout) -> Void

    @Query private var scheduled: [ScheduledWorkout]

    var body: some View {
        if let record = scheduled.first(where: { $0.id == id }),
           let plan = try? ScheduledWorkoutStore.decode(record.payloadData, version: record.payloadVersion) {
            List {
                Section {
                    LabeledContent("Warm-up", value: "\(plan.warmupMinutes) min")
                    LabeledContent("Cool-down", value: "\(plan.cooldownMinutes) min")
                }
                Section("Exercises") {
                    ForEach(plan.exercises) { exercise in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name.localizedExerciseName)
                            Text("\(exercise.sets.count) sets").font(CadenceType.caption).foregroundStyle(.secondary)
                            if !exercise.notes.isEmpty {
                                Text(exercise.notes).font(CadenceType.caption).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section {
                    Button("Start workout") { onStart(record) }
                        .accessibilityIdentifier("home.plannedDetail.start")
                }
            }
            .navigationTitle(plan.title)
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("home.plannedDetail")
        } else {
            MissingWorkoutRouteView()
        }
    }
}
