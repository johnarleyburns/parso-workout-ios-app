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
                    .accessibilityIdentifier("yogaBuilder.empty")
                }

                Section("Start from a copy") {
                    ForEach(customRoutines) { routine in
                        if let plan = try? CustomYogaRoutineStore.plan(for: routine, catalog: catalog) {
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                YogaRoutineSummaryRow(plan: plan, isCustom: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("yogaBuilder.copy.custom.\(routine.id.uuidString)")
                        }
                    }

                    ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog,
                                                         locale: locale.identifier)) { plan in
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
        HStack(alignment: .top, spacing: 12) {
            YogaPhotoView(
                media: coverMedia,
                height: CGFloat(LayoutMetrics.artworkThumbnailSize))
                .frame(width: CGFloat(LayoutMetrics.artworkThumbnailSize),
                       height: CGFloat(LayoutMetrics.artworkThumbnailSize))
                .clipped()
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(plan.title)
                        .font(CadenceType.bodySemibold)
                    if isCustom {
                        Text("Custom")
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 6) {
                    Text(verbatim: "\(max(1, plan.plannedDurationSeconds / 60)) min")
                    Text(verbatim: "·")
                    Text(verbatim: "\(plan.poseCount) poses")
                    Text(verbatim: "·")
                    Text(YogaLevelLabel.localized(plan.level))
                }
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
               alignment: .leading)
        .contentShape(Rectangle())
    }
}
