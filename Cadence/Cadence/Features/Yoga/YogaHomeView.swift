import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Yoga routines (SPEC §4.12 `YogaRoutines`): my routines + Create routine,
/// then the pinned fydb++ catalog. Completed sessions stay local SwiftData rows.
struct YogaHomeView: View {
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \MindfulnessSession.start, order: .reverse)
    private var sessions: [MindfulnessSession]
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name)
    private var customRoutines: [CustomYogaRoutine]
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name)
    private var customPoses: [CustomYogaPose]

    @State private var prepared: YogaLibraryPresentation?
    @State private var isLoading = true
    @State private var activeSheet: YogaHomeSheet?
    @State private var pendingDelete: CustomYogaRoutine?
    @State private var undoDelete: CustomYogaRoutine?
    @State private var deleteError: String?

    private var yogaSessions: [MindfulnessSession] {
        sessions.filter { $0.kind == .yoga }
    }

    private var activeCatalog: YogaCatalog? {
        prepared?.catalog
    }

    /// Rebuilds the cached presentation only when the locale or a custom pose /
    /// routine row actually changes. The view body reads prepared values.
    private var libraryInputKey: String {
        let poses = customPoses.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.imageData?.count ?? 0)"
        }.joined(separator: ",")
        let routines = customRoutines.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.payloadData.count):\($0.payloadVersion)"
        }.joined(separator: ",")
        return "\(locale.identifier)|\(poses)|\(routines)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CadenceTheme.rowGap) {
                CadenceCircleButton(systemImage: "chevron.left", label: "Back",
                                    accessibilityIdentifier: "yoga.close") {
                    dismiss()
                }
                Text("Yoga routines")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, 8)
            List {
                if isLoading && prepared == nil {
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
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.background)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle("Yoga routines")
        .task(id: libraryInputKey) { await load() }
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
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: undoDelete?.id)
    }

    private func customRoutinesSection(_ catalog: YogaCatalog) -> some View {
        Section {
            ForEach(customRoutines) { routine in
                if let plan = prepared?.customPlan(for: routine.id) {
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
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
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
            Button {
                activeSheet = .createChoice
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: "plus")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.yoga)
                        .frame(width: CadenceTheme.rowIconColumn)
                        .accessibilityHidden(true)
                    Text("Create routine")
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("yoga.createRoutine")
        } header: {
            CadenceSectionLabel("My routines")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: CadenceTheme.pagePaddingCompact,
                                  bottom: 0, trailing: CadenceTheme.pagePaddingCompact))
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
        Section {
            ForEach(prepared?.builtInPlans ?? []) { plan in
                NavigationLink {
                    YogaRoutineDetailView(plan: plan, catalog: catalog, onFinish: onFinish)
                } label: {
                    YogaRoutineSummaryRow(plan: plan, isCustom: false)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("yoga.routine.\(plan.id)")
            }
        } header: {
            CadenceSectionLabel("Routines")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: CadenceTheme.pagePaddingCompact,
                                  bottom: 0, trailing: CadenceTheme.pagePaddingCompact))
    }

    @ViewBuilder
    private var recentSection: some View {
        Section {
            if yogaSessions.isEmpty {
                Text("No sessions yet")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    .listRowBackground(Color.clear)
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
                    .listRowBackground(Color.clear)
                }
            }
        } header: {
            CadenceSectionLabel("Recent")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: CadenceTheme.pagePaddingCompact,
                                  bottom: 0, trailing: CadenceTheme.pagePaddingCompact))
    }

    private func load() async {
        let firstLoad = prepared == nil
        if firstLoad { isLoading = true }
        let poseValues = customPoses.map(\.yogaPose)
        let routineInputs = customRoutines.map { YogaCustomRoutineInput($0) }
        let currentLocale = locale
        let result = await Task.detached(priority: .userInitiated) { () -> YogaLibraryPresentation? in
            guard let base = try? await YogaCatalogCache.shared.catalog() else { return nil }
            return Self.prepareLibrary(catalog: base,
                                       customPoses: poseValues,
                                       customRoutines: routineInputs,
                                       locale: currentLocale)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            prepared = result
        } else if firstLoad {
            prepared = nil
        }
        isLoading = false
    }

    /// Pure value preparation run off the main actor; catalog JSON and custom
    /// routine payloads are decoded once per input revision, never per body.
    nonisolated private static func prepareLibrary(catalog baseCatalog: YogaCatalog,
                                                   customPoses: [YogaPose],
                                                   customRoutines: [YogaCustomRoutineInput],
                                                   locale: Locale) -> YogaLibraryPresentation {
        let catalog = baseCatalog.adding(customPoses: customPoses)
        let builtIn = YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)
        var custom: [YogaCustomPlanEntry] = []
        custom.reserveCapacity(customRoutines.count)
        for input in customRoutines {
            guard let payload = try? CustomYogaRoutineCodec.decode(input.payloadData,
                                                                  version: input.payloadVersion)
            else { continue }
            let plan = CustomYogaRoutineFactory.plan(id: input.id,
                                                     payload: payload,
                                                     catalog: catalog)
            custom.append(YogaCustomPlanEntry(id: input.id,
                                              name: payload.title.isEmpty ? input.name : payload.title,
                                              plan: plan))
        }
        return YogaLibraryPresentation(catalog: catalog,
                                       builtInPlans: builtIn,
                                       customPlans: custom,
                                       localeIdentifier: locale.identifier)
    }

    private func delete(_ routine: CustomYogaRoutine) {
        do {
            try CustomYogaRoutineStore.softDelete(routine, in: context)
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

    private func restore(_ routine: CustomYogaRoutine) {
        do {
            try CustomYogaRoutineStore.restore(routine, in: context)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { undoDelete = nil }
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
