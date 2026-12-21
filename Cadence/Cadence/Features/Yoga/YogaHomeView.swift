import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Yoga landing surface. Custom routines come first, then the pinned fydb++
/// catalog; completed sessions are local SwiftData rows. Presented as a
/// full-screen flow so Done can return to Home rather than the routine list.
/// The builder persists a saved routine before starting it, so Save and Start
/// share one non-destructive write path.
struct YogaHomeView: View {
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Query(sort: \MindfulnessSession.start, order: .reverse)
    private var sessions: [MindfulnessSession]
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name)
    private var customRoutines: [CustomYogaRoutine]
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name)
    private var customPoses: [CustomYogaPose]

    @State private var catalog: YogaCatalog?
    @State private var isLoading = true
    @State private var activeSheet: YogaHomeSheet?
    @State private var pendingDelete: CustomYogaRoutine?
    @State private var undoDelete: CustomYogaRoutine?
    @State private var deleteError: String?

    private var yogaSessions: [MindfulnessSession] {
        sessions.filter { $0.kind == .yoga }
    }

    private var activeCatalog: YogaCatalog? {
        catalog?.adding(customPoses: customPoses.map(\.yogaPose))
    }

    var body: some View {
        List {
            if isLoading {
                Section {
                    HStack(spacing: CadenceTheme.rowGap) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("yoga.loading")
                }
            } else if let catalog = activeCatalog {
                customRoutinesSection(catalog)
                routinesSection(catalog)
                recentSection
            } else {
                Section {
                    ContentUnavailableView {
                        Label("Try Again", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(verbatim: "The bundled yoga catalog could not be loaded.")
                    } actions: {
                        Button("Try Again") { Task { await load() } }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Yoga routines")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { onFinish() }
                    .accessibilityIdentifier("yoga.close")
            }
        }
        .task { await load() }
        .sheet(item: $activeSheet) { sheet in
            if let catalog = activeCatalog {
                sheetContent(sheet, catalog: catalog)
            }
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
        .animation(.easeInOut(duration: 0.16), value: undoDelete?.id)
    }

    private func customRoutinesSection(_ catalog: YogaCatalog) -> some View {
        Section("Custom Routines") {
            Button {
                activeSheet = .createChoice
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: "plus.circle.fill")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.yoga)
                        .frame(width: CadenceTheme.rowIconColumn)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text("Create My Own Routine")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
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
            .accessibilityIdentifier("yoga.createRoutine")

            ForEach(customRoutines) { routine in
                if let plan = try? CustomYogaRoutineStore.plan(for: routine, catalog: catalog) {
                    NavigationLink {
                        CustomYogaRoutineDetailView(
                            routineID: routine.id,
                            catalog: catalog,
                            onFinish: onFinish,
                            onEdit: { payload in
                                activeSheet = .editor(.edit(routineID: routine.id,
                                                            payload: payload))
                            })
                    } label: {
                        YogaRoutineSummaryRow(plan: plan, isCustom: true)
                    }
                    .accessibilityIdentifier("yoga.customRoutine.\(routine.id.uuidString)")
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDelete = routine
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .accessibilityIdentifier("yoga.delete.\(routine.id.uuidString)")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: YogaHomeSheet, catalog: YogaCatalog) -> some View {
        switch sheet {
        case .createChoice:
            YogaRoutineBuilderStartChoiceView(
                catalog: catalog,
                customRoutines: customRoutines) { presentation in
                    activeSheet = .editor(presentation)
                }
        case .editor(let presentation):
            YogaRoutineBuilderView(
                mode: presentation.mode,
                catalog: catalog,
                onFinish: onFinish)
        }
    }

    private func routinesSection(_ catalog: YogaCatalog) -> some View {
        Section("Routines") {
            ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)) { plan in
                NavigationLink {
                    YogaRoutineDetailView(plan: plan, catalog: catalog, onFinish: onFinish)
                } label: {
                    YogaRoutineSummaryRow(plan: plan, isCustom: false)
                }
                .accessibilityIdentifier("yoga.routine.\(plan.id)")
            }
        }
    }

    @ViewBuilder
    private var recentSection: some View {
        Section("Recent") {
            if yogaSessions.isEmpty {
                Text("No sessions yet")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            } else {
                ForEach(yogaSessions.prefix(5)) { session in
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(session.routineTitle ?? String(localized: "Yoga"))
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        CadenceFlowLayout(spacing: 6) {
                            Text(session.start, style: .date)
                            Text(verbatim: "·")
                            Text(verbatim: "\(max(1, Int(session.practiceSeconds / 60))) min")
                            Text(verbatim: "·")
                            Text(verbatim: "\(session.completedSteps)/\(session.totalSteps)")
                        }
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight), alignment: .leading)
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        do {
            catalog = try await YogaCatalogCache.shared.catalog()
        } catch {
            catalog = nil
        }
        isLoading = false
    }

    private func delete(_ routine: CustomYogaRoutine) {
        do {
            try CustomYogaRoutineStore.softDelete(routine, in: context)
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

    private func restore(_ routine: CustomYogaRoutine) {
        do {
            try CustomYogaRoutineStore.restore(routine, in: context)
            withAnimation { undoDelete = nil }
        } catch {
            deleteError = error.localizedDescription
        }
    }
}

private enum YogaHomeSheet: Identifiable {
    case createChoice
    case editor(YogaRoutineEditorPresentation)

    var id: String {
        switch self {
        case .createChoice: return "createChoice"
        case .editor(let presentation): return "editor-\(presentation.id)"
        }
    }
}
