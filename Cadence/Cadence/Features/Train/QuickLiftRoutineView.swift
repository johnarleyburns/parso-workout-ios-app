import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Strength routines selection page. Nothing starts until the owner chooses
/// a routine. Custom routines come first, then the installed evidence-annotated
/// library; only custom rows can be swiped away.
struct QuickLiftRoutineView: View {
    /// `nil` means the Empty Routine flow, which starts with no movements.
    let onStart: (WorkoutPlan?, [Int]?) -> Void
    /// Lets the saved-template editor reuse the same start boundary.
    let onStartEditable: ((EditablePlan) -> Void)?
    let embedded: Bool

    init(embedded: Bool = false,
         onStart: @escaping (WorkoutPlan?, [Int]?) -> Void,
         onStartEditable: ((EditablePlan) -> Void)? = nil) {
        self.embedded = embedded
        self.onStart = onStart
        self.onStartEditable = onStartEditable
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) private var customRoutines: [CustomRoutine]
    @State private var activeSheet: QuickLiftSheet?
    @State private var pendingStart: QuickLiftStartRequest?
    @State private var suggestionTask: Task<Void, Never>?
    @State private var suggestionLoading = false
    @State private var suggestionError: String?
    @State private var pendingDelete: CustomRoutine?
    @State private var undoDelete: CustomRoutine?
    @State private var deleteError: String?

    private var emptyPlan: WorkoutPlan {
        WorkoutPlan(
            id: "quick-lift-empty",
            name: String(localized: "Workout"),
            source: .user,
            scheme: .strength,
            items: [],
            flexibleScheme: true)
    }

    var body: some View {
        Group {
            if embedded {
                routinesList
            } else {
                NavigationStack { routinesList }
            }
        }
        .accessibilityIdentifier("quickLift.routinePicker")
        .onDisappear { suggestionTask?.cancel() }
    }

    private var routinesList: some View {
        List {
            customSection
            presetsSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationTitle("Strength routines")
        .navigationBarTitleDisplayMode(.large)
        .navigationBarBackButtonHidden(embedded)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            if embedded {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.left",
                                        label: "Back",
                                        accessibilityIdentifier: "quickLift.back") {
                        dismiss()
                    }
                }
            } else {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("quickLift.cancel")
                }
            }
        }
        .sheet(item: $activeSheet, onDismiss: deliverPendingStart) { sheet in
            sheetContent(sheet)
        }
        .alert("Couldn't suggest a routine", isPresented: Binding(
            get: { suggestionError != nil },
            set: { if !$0 { suggestionError = nil } })) {
                Button("Try Again") { suggestRoutine() }
                Button("Cancel", role: .cancel) { suggestionError = nil }
            } message: {
                Text(suggestionError ?? "")
            }
        .alert("Delete this routine?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }), presenting: pendingDelete) { routine in
                Button("Delete", role: .destructive) { delete(routine) }
                Button("Cancel", role: .cancel) {}
            } message: { routine in
                Text("This removes “\(routine.name)” from your saved routines.")
            }
        .alert("Couldn't save", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteError ?? "")
            }
        .overlay(alignment: .bottom) {
            if let deleted = undoDelete {
                RoutineDeletedToast(
                    onUndo: { restore(deleted) },
                    onDismiss: { undoDelete = nil })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: undoDelete?.id)
    }

    private var customSection: some View {
        Section {
            ForEach(customRoutines) { routine in
                NavigationLink {
                    CustomRoutineDetailView(
                        routineID: routine.id,
                        onStart: { plan, ladder in
                            start(plan: plan, ladder: ladder)
                        },
                        onEdit: { plan in
                            activeSheet = .editor(.edit(routineID: routine.id, plan: plan))
                        })
                } label: {
                    RoutineBrowserRow(name: routine.name,
                                      exerciseCount: routine.exerciseCount,
                                      isCustom: true)
                }
                .accessibilityIdentifier("quickLift.customRoutine.\(routine.id.uuidString)")
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        pendingDelete = routine
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .accessibilityIdentifier("quickLift.delete.\(routine.id.uuidString)")
                }
            }

            Button {
                activeSheet = .createChoice
            } label: {
                routineRow(title: "Create routine",
                           subtitle: nil,
                           systemImage: "plus",
                           identifier: "quickLift.createRoutine")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickLift.createRoutine")

            Button {
                activeSheet = .repScheme(emptyPlan)
            } label: {
                routineRow(title: "Empty Routine",
                           subtitle: "Choose a rep scheme and start",
                           systemImage: "square.dashed",
                           identifier: "quickLift.emptyRoutine")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickLift.emptyRoutine")

            Button {
                suggestRoutine()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "wand.and.stars")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Suggest a Routine")
                            .cadenceFont(.bodySemibold)
                        Text(suggestionLoading
                             ? String(localized: "Building a routine from your history…")
                             : String(localized: "Let the coach build a routine for you"))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if suggestionLoading {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityIdentifier("quickLift.suggestRoutine.loading")
                    } else {
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(suggestionLoading)
            .accessibilityIdentifier("quickLift.suggestRoutine")

            if let onStartEditable {
                NavigationLink {
                    TemplatesView(onStart: onStartEditable)
                } label: {
                    routineRow(title: "Saved workouts",
                               subtitle: nil,
                               systemImage: "square.stack.3d.up",
                               identifier: "quickLift.savedWorkouts")
                }
                .accessibilityIdentifier("quickLift.savedWorkouts")
            }
        } header: {
            // Custom Routines
            Text("My Routines")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
        } footer: {
            Text("Select a routine below to begin.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var presetsSection: some View {
        Section {
            ForEach(WorkoutRoutineCatalog.all.flatMap(\.plans)) { plan in
                NavigationLink {
                    RoutineDetailView(plan: plan, onStart: { plan, ladder in
                        start(plan: plan, ladder: ladder)
                    })
                } label: {
                    RoutineBrowserRow(name: plan.name,
                                      exerciseCount: plan.items.count,
                                      isCustom: false)
                }
                .accessibilityIdentifier("quickLift.routine.\(plan.id)")
            }
        } header: {
            Text("Presets")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: QuickLiftSheet) -> some View {
        switch sheet {
        case .repScheme(let plan):
            NavigationStack {
                RepSchemePicker(plan: plan) { plan, ladder in
                    start(plan: plan.items.isEmpty ? nil : plan, ladder: ladder)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { activeSheet = nil }
                            .accessibilityIdentifier("quickLift.repScheme.cancel")
                    }
                }
            }
        case .createChoice:
            RoutineBuilderStartChoiceView(customRoutines: customRoutines) { presentation in
                activeSheet = .editor(presentation)
            }
        case .editor(let presentation):
            CustomRoutineEditorView(mode: presentation.mode) { plan in
                start(plan: plan, ladder: nil)
            }
        case .suggested(let plan):
            NavigationStack {
                RoutineDetailView(plan: plan, onStart: { plan, ladder in
                    start(plan: plan, ladder: ladder)
                }, onCopy: {
                    activeSheet = .editor(.copy(plan))
                })
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") {
                            activeSheet = nil
                        }
                        .accessibilityIdentifier("quickLift.suggested.cancel")
                    }
                }
            }
        }
    }

    /// Builds a routine from the same background suggestion pipeline as
    /// Today, but without the one-session starter gate, then opens the normal
    /// routine page so the owner can review, edit, save, or start it.
    private func suggestRoutine() {
        guard !suggestionLoading else { return }
        suggestionTask?.cancel()
        suggestionLoading = true
        suggestionError = nil
        let snapshotSettings = TodaySuggestionSettingsSnapshot(
            settings,
            historyIndexStorageURL: ExerciseHistoryIndexStore.defaultStorageURL())
        let container = context.container
        suggestionTask = Task { @MainActor in
            let plan = await Task.detached(priority: .userInitiated) { () -> WorkoutPlan? in
                let bg = ModelContext(container)
                guard let snapshot = try? TodaySuggestionLaunchBuilder.load(
                    in: bg, activeSessionID: nil, settings: snapshotSettings,
                    allowAnyHistory: true),
                      let request = snapshot.request else { return nil }
                let coachSnapshot = CoachSuggestionSnapshotBuilder.make(
                    request: request, generatedAt: Date())
                return CoachSuggestionService.generate(from: coachSnapshot)?.plan
            }.value
            guard !Task.isCancelled else { return }
            suggestionLoading = false
            suggestionTask = nil
            if let plan {
                activeSheet = .suggested(plan)
            } else {
                suggestionError = String(localized: "No routine could be built right now. Try again after logging a workout.")
            }
        }
    }

    /// Starts immediately when no inner sheet is up; otherwise waits for that
    /// sheet to dismiss so `onStart` (which dismisses this page and presents
    /// the workout cover) never collides with a dismissal animation.
    private func start(plan: WorkoutPlan?, ladder: [Int]?) {
        let request = QuickLiftStartRequest(plan: plan, ladder: ladder)
        if activeSheet != nil {
            pendingStart = request
            activeSheet = nil
        } else {
            onStart(request.plan, request.ladder)
        }
    }

    private func deliverPendingStart() {
        guard let request = pendingStart else { return }
        pendingStart = nil
        onStart(request.plan, request.ladder)
    }

    private func delete(_ routine: CustomRoutine) {
        do {
            try CustomRoutineStore.softDelete(routine, in: context)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { undoDelete = routine }
            let id = routine.id
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(6))
                if undoDelete?.id == id {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { undoDelete = nil }
                }
            }
        } catch {
            deleteError = error.localizedDescription
        }
    }

    private func restore(_ routine: CustomRoutine) {
        do {
            try CustomRoutineStore.restore(routine, in: context)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { undoDelete = nil }
        } catch {
            deleteError = error.localizedDescription
        }
    }
}

private enum QuickLiftSheet: Identifiable {
    case repScheme(WorkoutPlan)
    case createChoice
    case editor(RoutineEditorPresentation)
    case suggested(WorkoutPlan)

    var id: String {
        switch self {
        case .repScheme(let plan): return "repScheme-\(plan.id)"
        case .createChoice: return "createChoice"
        case .editor(let presentation): return "editor-\(presentation.id)"
        case .suggested(let plan): return "suggested-\(plan.id)"
        }
    }
}
