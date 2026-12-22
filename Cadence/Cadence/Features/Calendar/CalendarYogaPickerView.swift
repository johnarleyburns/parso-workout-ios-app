import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Existing built-in/custom yoga routines plus Create My Own Routine, reused
/// inside the Calendar schedule flow with schedule-only detail/builder mode.
struct CalendarYogaPickerView: View {
    let initialDate: Date
    var scheduleOnly: Bool = true
    let onFinished: () -> Void
    var onSelectChoice: ((RedesignScheduleChoice) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name)
    private var customRoutines: [CustomYogaRoutine]
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name)
    private var customPoses: [CustomYogaPose]

    @State private var prepared: YogaLibraryPresentation?
    @State private var isLoading = true
    @State private var editorPresentation: YogaRoutineEditorPresentation?

    private var activeCatalog: YogaCatalog? {
        prepared?.catalog
    }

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
        List {
            if isLoading && prepared == nil {
                Section {
                    HStack(spacing: CadenceTheme.rowGap) {
                        ProgressView()
                        Text("Loading...")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
            } else if let catalog = activeCatalog {
                Section {
                    Button {
                        editorPresentation = .new
                    } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(CadenceTheme.accentText)
                                .frame(width: CadenceTheme.rowIconColumn)
                            Text("Create My Own Routine")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.accentText)
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                               alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("calendar.yoga.create")
                }

                if !customRoutines.isEmpty {
                    Section {
                        ForEach(customRoutines) { routine in
                            if let plan = prepared?.customPlan(for: routine.id) {
                                customRoutineRow(routine, plan: plan, catalog: catalog)
                            }
                        }
                    } header: {
                        CadenceSectionHeader("Custom Routines")
                    }
                }

                Section {
                    ForEach(prepared?.builtInPlans ?? []) { plan in
                        routineRow(plan, catalog: catalog)
                    }
                } header: {
                    CadenceSectionHeader("Routines")
                }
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
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("calendar.yoga.picker")
        .task(id: libraryInputKey) { await load() }
        .sheet(item: $editorPresentation) { presentation in
            if let catalog = activeCatalog {
                YogaRoutineBuilderView(
                    mode: presentation.mode,
                    catalog: catalog,
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: {
                        editorPresentation = nil
                        onFinished()
                    },
                    onFinish: onFinished)
            }
        }
    }

    @ViewBuilder
    private func customRoutineRow(_ routine: CustomYogaRoutine,
                                  plan: YogaRoutinePlan,
                                  catalog: YogaCatalog) -> some View {
        if onSelectChoice != nil {
            Button {
                select(plan)
            } label: {
                YogaRoutineSummaryRow(plan: plan, isCustom: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar.yoga.custom.\(routine.id.uuidString)")
        } else {
            NavigationLink {
                CustomYogaRoutineDetailView(
                    routineID: routine.id,
                    catalog: catalog,
                    onFinish: onFinished,
                    onEdit: { payload in
                        editorPresentation = .edit(routineID: routine.id,
                                                   payload: payload)
                    },
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: onFinished)
            } label: {
                YogaRoutineSummaryRow(plan: plan, isCustom: true)
            }
            .accessibilityIdentifier("calendar.yoga.custom.\(routine.id.uuidString)")
        }
    }

    @ViewBuilder
    private func routineRow(_ plan: YogaRoutinePlan, catalog: YogaCatalog) -> some View {
        if onSelectChoice != nil {
            Button {
                select(plan)
            } label: {
                YogaRoutineSummaryRow(plan: plan, isCustom: false)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar.yoga.routine.\(plan.id)")
        } else {
            NavigationLink {
                YogaRoutineDetailView(
                    plan: plan,
                    catalog: catalog,
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: onFinished)
            } label: {
                YogaRoutineSummaryRow(plan: plan, isCustom: false)
            }
            .accessibilityIdentifier("calendar.yoga.routine.\(plan.id)")
        }
    }

    private func select(_ plan: YogaRoutinePlan) {
        guard let onSelectChoice,
              let choice = RedesignSchedulePresenter.yogaChoice(plan: plan) else { return }
        Haptics.selection()
        onSelectChoice(choice)
        dismiss()
    }

    private func load() async {
        let firstLoad = prepared == nil
        if firstLoad { isLoading = true }
        let poseValues = customPoses.map(\.yogaPose)
        let routineInputs = customRoutines.map { YogaCustomRoutineInput($0) }
        let localeID = locale.identifier
        let result = await Task.detached(priority: .userInitiated) { () -> YogaLibraryPresentation? in
            guard let base = try? await YogaCatalogCache.shared.catalog() else { return nil }
            return YogaLibraryPresentation(catalog: base,
                                           customPoses: poseValues,
                                           customRoutines: routineInputs,
                                           localeIdentifier: localeID)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            prepared = result
        } else if firstLoad {
            prepared = nil
        }
        isLoading = false
    }
}
