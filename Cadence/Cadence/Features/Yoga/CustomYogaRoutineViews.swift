import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// The sheet payload for the Yoga builder. A copy carries the source plan by
/// value so editing the copy can never mutate the built-in routine.
enum YogaRoutineEditorPresentation: Identifiable {
    case new
    case copy(YogaRoutinePlan)
    case edit(routineID: UUID, payload: CustomYogaRoutinePayload)

    var id: String {
        switch self {
        case .new: return "new"
        case .copy(let plan): return "copy-\(plan.id)"
        case .edit(let routineID, _): return "edit-\(routineID.uuidString)"
        }
    }

    var mode: YogaRoutineBuilderView.Mode {
        switch self {
        case .new: return .new
        case .copy(let plan): return .copy(plan)
        case .edit(let routineID, let payload): return .edit(routineID: routineID, payload: payload)
        }
    }
}

/// The Yoga builder's first decision: start empty or copy any installed or
/// saved routine. The copy is a value snapshot that the builder owns.
struct YogaRoutineBuilderStartChoiceView: View {
    let catalog: YogaCatalog
    let customRoutines: [CustomYogaRoutine]
    let onChoose: (YogaRoutineEditorPresentation) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var prepared: YogaLibraryPresentation?
    @State private var isLoading = true

    private var inputKey: String {
        let poses = catalog.poses.count
        let routines = customRoutines.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.payloadData.count):\($0.payloadVersion)"
        }.joined(separator: ",")
        return "\(locale.identifier)|\(poses)|\(routines)"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onChoose(.new)
                    } label: {
                        Label("Start from an empty routine", systemImage: "square.dashed")
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
                                   alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("yogaBuilder.empty")
                }

                Section("Start from a copy") {
                    if isLoading && prepared == nil {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading...")
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                    }
                    ForEach(customRoutines) { routine in
                        if let plan = prepared?.customPlan(for: routine.id) {
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                YogaRoutineSummaryRow(plan: plan, isCustom: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("yogaBuilder.copy.custom.\(routine.id.uuidString)")
                        }
                    }

                    ForEach(prepared?.builtInPlans ?? []) { plan in
                        Button {
                            onChoose(.copy(plan))
                        } label: {
                            YogaRoutineSummaryRow(plan: plan, isCustom: false)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("yogaBuilder.copy.routine.\(plan.id)")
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
                        .accessibilityIdentifier("yogaBuilder.choice.cancel")
                }
            }
            .accessibilityIdentifier("yogaBuilder.choice")
        }
        .task(id: inputKey) { await prepare() }
    }

    private func prepare() async {
        let firstLoad = prepared == nil
        if firstLoad { isLoading = true }
        let catalog = catalog
        let routineInputs = customRoutines.map { YogaCustomRoutineInput($0) }
        let localeID = locale.identifier
        let result = await Task.detached(priority: .userInitiated) {
            YogaLibraryPresentation(catalog: catalog,
                                    customRoutines: routineInputs,
                                    localeIdentifier: localeID)
        }.value
        guard !Task.isCancelled else { return }
        prepared = result
        isLoading = false
    }
}

/// Observes one saved Yoga routine so an edit is reflected without leaving the
/// detail page.
struct CustomYogaRoutineDetailView: View {
    let routineID: UUID
    let catalog: YogaCatalog
    var onFinish: (() -> Void)? = nil
    let onEdit: (CustomYogaRoutinePayload) -> Void
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?

    @Query private var routines: [CustomYogaRoutine]

    init(routineID: UUID, catalog: YogaCatalog, onFinish: (() -> Void)? = nil,
         onEdit: @escaping (CustomYogaRoutinePayload) -> Void,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil) {
        self.routineID = routineID
        self.catalog = catalog
        self.onFinish = onFinish
        self.onEdit = onEdit
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        _routines = Query(filter: #Predicate<CustomYogaRoutine> { $0.id == routineID })
    }

    var body: some View {
        if let routine = routines.first,
           routine.deletedAt == nil,
           let payload = try? CustomYogaRoutineStore.payload(for: routine) {
            let plan = CustomYogaRoutineFactory.plan(id: routine.id, payload: payload,
                                                     catalog: catalog)
            YogaRoutineDetailView(
                plan: plan,
                catalog: catalog,
                onFinish: onFinish,
                onEdit: { onEdit(payload) },
                scheduleOnly: scheduleOnly,
                initialScheduleDate: initialScheduleDate,
                onScheduled: onScheduled)
        } else {
            ContentUnavailableView(
                "Routine unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text("This routine is no longer available. Return and try again."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        }
    }
}

struct YogaRoutineSummaryRow: View {
    let plan: YogaRoutinePlan
    let isCustom: Bool

    private var coverMedia: YogaMedia? {
        plan.media ?? plan.steps.first?.pose.media
    }

    var body: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            YogaPhotoView(media: coverMedia,
                          height: CGFloat(LayoutMetrics.artworkThumbnailSize))
                .frame(width: CGFloat(LayoutMetrics.artworkThumbnailSize),
                       height: CGFloat(LayoutMetrics.artworkThumbnailSize))
                .clipped()
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: plan.title)
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if isCustom {
                        Text("Custom")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Text(verbatim: "\(plan.durationMinutes) min · \(plan.poseCount) poses")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
               alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: plan.title))
        .accessibilityValue(Text(verbatim: "\(plan.durationMinutes) min"))
    }
}
