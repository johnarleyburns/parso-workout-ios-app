import SwiftUI
import Combine
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct SessionPendingRotorEntry: Identifiable { let id: String; let label: String }

struct SessionView: View {
    @Bindable var session: WorkoutSession
    var isManualLog: Bool = false
    var onDone: (() -> Void)? = nil
    var initiallyExpandedExerciseID: UUID? = nil
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(AppSettings.self) var settings
    @Environment(AppModel.self) var model
    @Environment(ActiveWorkoutModel.self) var active

    @State var rest = RestTimerModel()
    @State var timers = WorkoutTimersModel()
    @State var pickerPresented = false
    @State var inlineExerciseID: UUID?
    @State var inspectedExerciseID: UUID?
    @State var appliedInitialExpansion = false
    @State var focusActivePending = false
    @State var showFinishConfirm = false
    /// Planned-only rows have no render-cache context but still expand to show
    /// their plan and last-time history.
    @State var expandedPlannedNames: Set<String> = []
    @State var inlineExercise: Exercise?
    @State var inlineEditingSetID: UUID?
    @State var setEditorPresentation: SetEditorPresentation?
    /// Keeps the editor target alive while the Partner sheet temporarily takes
    /// presentation ownership.
    @State var returningSetEditorExercise: Exercise?
    @State var returningSetEditorSetID: UUID?
    @State var lastEffortMode: WatchEffortMode = .rir
    @State var showWeightInfo = false
    @State var showHRInfo = false
    @State var showHRConnect = false
    @State var workoutMenuPresented = false
    @State var pendingWorkoutMenuAction: WorkoutOptionsAction?
    @State var showDumbbellInfo = false
    @State var showKettlebellInfo = false
    @State var workoutSettingsPresented = false
    @State var equipmentRestrictionsPresented = false
    @State var equipmentRestrictionToast = false
    @State var workoutSettings = WorkoutSettings.default
    @AppStorage("dumbbellInfoShown") var dumbbellInfoShown = false
    @AppStorage("kettlebellInfoShown") var kettlebellInfoShown = false
    @State var showDeleteConfirm = false
    @State var showWorkoutCompletePrompt = false
    @State var workoutCompleteEnding = false

    @State var healthSaved = false
    @State var allPeople: [Person] = []
    @State var addPartnerPresented = false
    @State var newPartnerName = ""
    @State var datePickerPresented = false
    @State var endDatePickerPresented = false
    @State var exerciseToRemove: Exercise?
    @State var managePartnersPresented = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Namespace var sessionRotorNamespace
    @State var usePreviousPresented = false
    @State var routinePickerPresented = false
    @State var swapTarget: ExerciseSwap.SwapTarget?
    /// Exercise opened from a planned row's overflow menu.
    @State var detailExercise: Exercise?
    /// Volume summary lives in the workout menu, not the scrolling body.
    @State var volumeSummaryPresented = false
    @State var coolingDown = false

    // MARK: Redesign strength set flow (SPEC §4.6)
    @State var strengthSetFlow = StrengthSetFlowState()
    @State var strengthFocusDraft: StrengthFocusDraft?
    @State var strengthFocusExerciseID: UUID?
    @State var strengthFocusEditingSetID: UUID?
    @State var strengthExtraSetExerciseID: UUID?
    @State var strengthNextSetKind: SetKind = .working
    @State var strengthRestVisible = false
    @State var strengthKeypadPresented = false
    @State var strengthKeypadMode: StrengthKeypadMode = .weight
    @State var strengthLastTimePresented = false
    @State var strengthPlatesPresented = false
    @State var strengthHowToPresented = false
    @State var strengthHowToExerciseID: UUID?
    @State var strengthPlanPresented = false
    @State var strengthPlanEditing = false
    @State var strengthSetsExerciseID: UUID?
    @State var strengthRemoveTarget: Exercise?
    @State var strengthAddPresented = false
    @State var strengthAddFromPlan = false
    @State var strengthAddRequest: SuggestedExerciseRequest?
    @State var strengthAddRequestTask: Task<Void, Never>?
    @State var strengthOptionsPresented = false
    @State var strengthRepSchemePresented = false
    @State var strengthFinishPresented = false
    @State var strengthWorkoutDetailsPresented = false
    @State var liveRoutineDetailsPresented = false
    @State var restNextExerciseDetail: Exercise?
    @State var autoPresentedEmptyAdd = false

    @State var prMoment: PRMoment?
    @State var prEvent: PREvent?
    @State var setLoggedRevision = 0
    @State var quickLogUndo: QuickLogUndo?
    @State var recentExerciseNames: [String] = []
    @State var recentExerciseSelection: String?
    /// Planned-only rows read this cache instead of fetching in the view body.
    @State var plannedLastTimeTexts: [String: String] = [:]
    @State var cache = SessionHistoryCache()
    /// Each performer's rep pattern across every movement they have logged, keyed
    /// by `SessionRenderModel.performerKey`. Refreshed with the render cache, so a
    /// partner's usual reps cost one bounded history walk per structural change
    /// rather than a fetch per keystroke (field test 2026-08-19 #3).
    @State var generalRepLadders: [String: [[Int]]] = [:]
    /// Exercise rows resolved by name for the planned-only cards. Looking these up
    /// with `findOrCreateExercise` inside `body` fetched — and could insert — on
    /// every redraw (field test 2026-08-19 #4).
    @State var plannedExerciseIndex: [String: Exercise] = [:]
    @State var liveVolumeState = LiveWorkoutVolumeState()
    @State var liveVolumeGeneration = 0
    @State var liveVolumeTask: Task<Void, Never>?
    @State var liveVolumePerformers: [VolumeSummaryPerformer] = []
    @State var liveVolumePerformerStates: [String: LiveWorkoutVolumeState] = [:]
    /// Number of strength sessions in the current week, used by the live Coach
    /// says streak line. Refreshed with the bounded weekly-volume window.
    @State var weeklyWorkoutCount = 0
    @State var liveVolumeExpanded = false
    /// Exercise the scroll view should bring to the top on the next redraw.
    @State var scrollTarget: UUID?
    /// Set after a save; consumed once the render cache contains the exercise's
    /// card, which may only appear on the rebuild that the save triggered.
    @State var pendingScrollExerciseID: UUID?
    @State var suggestExerciseRequest: SuggestedExerciseRequest?
    /// One-shot DEBUG route used by the reproducible marketing captures.
    @State var appliedScreenshotSessionRoute = false
    @State var suggestExerciseFailed = false
    // No whole-history @Query here. It refetched every workout ever logged on
    // each set save and re-rendered this screen; the paths that need history
    // (live weekly volume, recent rep patterns, recent partners) fetch bounded
    // windows on demand instead.
    var refreshSignature: SessionRenderModel.Signature {
        SessionRenderModel.signature(session: session, prRule: settings.prRule, formula: settings.formula)
    }
    var isActiveSession: Bool {
        active.strengthSession?.id == session.id
    }
    var rosterEntries: [RosterEntry] {
        let entries = roster.map { person in
            RosterEntry(personID: person.isMe ? nil : person.id,
                        name: person.isMe ? "Me" : person.name,
                        isMe: person.isMe)
        }
        // `allPeople` can briefly lack the owner row before the Me record is
        // created or refreshed. The set editor resolves history/defaults from
        // this value roster, so keep the owner present instead of falsely
        // reporting "No previous history for Me".
        guard !entries.contains(where: \.isMe) else { return entries }
        return [RosterEntry(personID: nil, name: "Me", isMe: true)] + entries
    }

    var attributedPartnerIDs: [UUID] {
        (session.sets ?? []).compactMap { set in
            guard let p = set.performedBy, !p.isMe else { return nil }
            return p.id
        }
    }

    var roster: [Person] {
        SessionRoster.roster(activePartnerIDs: session.activePartnerIDs, allPeople: allPeople)
    }

    var attributablePartners: [Person] {
        SessionRoster.attributablePartners(activePartnerIDs: session.activePartnerIDs,
                                           allPeople: allPeople,
                                           includingAttributed: attributedPartnerIDs)
    }

    var hasPartners: Bool {
        SessionRoster.canAttribute(activePartnerIDs: session.activePartnerIDs,
                                   allPeople: allPeople,
                                   attributedIDs: attributedPartnerIDs)
    }

    /// Partners from recent workouts, newest first. The sheet shows three, so
    /// a bounded window of recent sessions is enough; this used to fetch and
    /// sort the whole training log on every read.
    var recentPartners: [Person] {
        let sessions = (try? WorkoutRepository.recentSessions(context, limit: 60)) ?? []
        var seen = Set<String>()
        var result: [Person] = []
        let scoped = Set(session.activePartnerIDs)
        for s in sessions where s.id != session.id {
            for pid in s.activePartnerIDs {
                guard !seen.contains(pid), !scoped.contains(pid),
                      let p = allPeople.first(where: { $0.id.uuidString == pid }),
                      !p.isMe else { continue }
                seen.insert(pid)
                result.append(p)
            }
        }
        return result
    }

    var pendingRotorEntries: [SessionPendingRotorEntry] { cache.state.contexts.flatMap { context in
        let pending = context.pendingSets.isEmpty ? context.pendingReps.enumerated().map { offset, reps in
            SessionRenderModel.PendingSetDisplay(performerID: nil, performerName: "Me", setIndex: context.sets.filter { !$0.isWarmup }.count + offset, targetReps: reps, targetWeightKg: nil)
        } : context.pendingSets
        return pending.map { SessionPendingRotorEntry(id: "pending-\($0.id)", label: "\(context.name), set \(context.workingSetNumber(for: $0))") }
            + (ghostPending(for: context).map {
                [SessionPendingRotorEntry(id: "pending-\($0.id)",
                                          label: "\(context.name), suggested set \(context.workingSetNumber(for: $0))")]
            } ?? [])
    } }


}

struct PreviousWorkoutPicker: View {
    let excluding: WorkoutSession
    let onPick: (WorkoutSession) -> Void
    @Environment(\.dismiss) var dismiss
    @Query(sort: \WorkoutSession.date, order: .reverse) var sessions: [WorkoutSession]

    var candidates: [WorkoutSession] {
        PreviousWorkoutPickerPolicy.candidates(sessions: sessions, excluding: excluding)
    }

    var body: some View {
        NavigationStack {
            List {
                if candidates.isEmpty {
                    ContentUnavailableView("No previous workouts", systemImage: "clock",
                                           description: Text("Log a workout first."))
                }
                ForEach(candidates) { s in
                    Button {
                        onPick(s); dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(s.date.formatted(date: .abbreviated, time: .omitted))
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Text(s.title.isEmpty ? String(localized: "Workout") : s.title)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(s.distinctExerciseCount) exercises · \(s.setsCount) sets")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight - 2 * CadenceTheme.rowVerticalPadding,
                               alignment: .leading)
                        .padding(.vertical, CadenceTheme.rowVerticalPadding)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(s.date.formatted(date: .abbreviated, time: .omitted)), \(s.title.isEmpty ? String(localized: "Workout") : s.title), \(s.distinctExerciseCount) exercises, \(s.setsCount) sets")
                    .accessibilityIdentifier("usePrevious.row")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Use Previous Workout").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }.accessibilityIdentifier("usePrevious.cancel")
                }
            }
        }
    }
}
