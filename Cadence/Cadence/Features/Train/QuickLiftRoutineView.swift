import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Quick Lift's routine-selection page. Nothing starts until the owner chooses
/// a routine. Custom routines come first, then the installed evidence-annotated
/// library; only custom rows can be swiped away.
struct QuickLiftRoutineView: View {
    /// `nil` means the Empty Routine flow, which starts with no movements.
    let onStart: (WorkoutPlan?, [Int]?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) private var customRoutines: [CustomRoutine]

    @State private var activeSheet: QuickLiftSheet?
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
        NavigationStack {
            List {
                Section {
                    Text("Select a routine below to begin.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                customSection

                ForEach(WorkoutRoutineCatalog.all) { group in
                    Section {
                        ForEach(group.plans) { plan in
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
                        Text(LocalizedStringKey(group.info.groupName))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Workout Routines")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("quickLift.cancel")
                }
            }
            .sheet(item: $activeSheet) { sheet in
                sheetContent(sheet)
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
            .animation(.easeInOut(duration: 0.2), value: undoDelete?.id)
        }
        .accessibilityIdentifier("quickLift.routinePicker")
    }

    private var customSection: some View {
        Section {
            Button {
                activeSheet = .repScheme(emptyPlan)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.dashed")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Empty Routine")
                            .cadenceFont(.bodySemibold)
                        Text("Choose a rep scheme and start")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickLift.emptyRoutine")

            Button {
                activeSheet = .createChoice
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle.fill")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Create My Own Routine")
                            .cadenceFont(.bodySemibold)
                        Text("Start from an empty routine or a copy")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickLift.createRoutine")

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
        } header: {
            Text("Custom Routines")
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
                activeSheet = nil
                Task { @MainActor in
                    await Task.yield()
                    onStart(plan, nil)
                }
            }
        }
    }

    private func start(plan: WorkoutPlan?, ladder: [Int]?) {
        activeSheet = nil
        Task { @MainActor in
            await Task.yield()
            onStart(plan, ladder)
        }
    }

    private func delete(_ routine: CustomRoutine) {
        do {
            try CustomRoutineStore.softDelete(routine, in: context)
            withAnimation { undoDelete = routine }
            let id = routine.id
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(6))
                if undoDelete?.id == id {
                    withAnimation { undoDelete = nil }
                }
            }
        } catch {
            deleteError = error.localizedDescription
        }
    }

    private func restore(_ routine: CustomRoutine) {
        do {
            try CustomRoutineStore.restore(routine, in: context)
            withAnimation { undoDelete = nil }
        } catch {
            deleteError = error.localizedDescription
        }
    }
}

private enum QuickLiftSheet: Identifiable {
    case repScheme(WorkoutPlan)
    case createChoice
    case editor(RoutineEditorPresentation)

    var id: String {
        switch self {
        case .repScheme(let plan): return "repScheme-\(plan.id)"
        case .createChoice: return "createChoice"
        case .editor(let presentation): return "editor-\(presentation.id)"
        }
    }
}

/// The builder's first decision: start empty, or copy any installed or saved
/// routine. Choosing a copy carries the plan by value into the editor.
struct RoutineBuilderStartChoiceView: View {
    let customRoutines: [CustomRoutine]
    let onChoose: (RoutineEditorPresentation) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onChoose(.new)
                    } label: {
                        Label("Start from an empty routine", systemImage: "square.dashed")
                            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
                                   alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routineBuilder.empty")
                }

                Section("Start from a copy") {
                    ForEach(customRoutines) { routine in
                        if let plan = try? CustomRoutineStore.plan(for: routine) {
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                RoutineBrowserRow(name: plan.name,
                                                  exerciseCount: plan.items.count,
                                                  isCustom: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("routineBuilder.copy.custom.\(routine.id.uuidString)")
                        }
                    }

                    ForEach(WorkoutRoutineCatalog.all) { group in
                        ForEach(group.plans) { plan in
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                RoutineBrowserRow(name: plan.name,
                                                  exerciseCount: plan.items.count,
                                                  isCustom: false)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("routineBuilder.copy.routine.\(plan.id)")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Create My Own Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("routineBuilder.choice.cancel")
                }
            }
            .accessibilityIdentifier("routineBuilder.choice")
        }
    }
}
