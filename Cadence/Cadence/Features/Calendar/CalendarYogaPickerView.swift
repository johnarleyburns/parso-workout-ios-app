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

    @Environment(\.locale) private var locale
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name)
    private var customRoutines: [CustomYogaRoutine]
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name)
    private var customPoses: [CustomYogaPose]

    @State private var catalog: YogaCatalog?
    @State private var isLoading = true
    @State private var editorPresentation: YogaRoutineEditorPresentation?

    private var activeCatalog: YogaCatalog? {
        catalog?.adding(customPoses: customPoses.map(\.yogaPose))
    }

    var body: some View {
        List {
            if isLoading {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if let catalog = activeCatalog {
                Section {
                    Button {
                        editorPresentation = .new
                    } label: {
                        Label("Create My Own Routine", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("calendar.yoga.create")
                }

                if !customRoutines.isEmpty {
                    Section("Custom Routines") {
                        ForEach(customRoutines) { routine in
                            if let plan = try? CustomYogaRoutineStore.plan(for: routine,
                                                                           catalog: catalog) {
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
                    }
                }

                Section("Routines") {
                    ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog,
                                                         locale: locale.identifier)) { plan in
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
        .accessibilityIdentifier("calendar.yoga.picker")
        .task { await load() }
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

    private func load() async {
        isLoading = true
        catalog = try? await YogaCatalogCache.shared.catalog()
        isLoading = false
    }
}
