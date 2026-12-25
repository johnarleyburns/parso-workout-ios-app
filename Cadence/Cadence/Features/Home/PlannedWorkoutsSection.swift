import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct PlannedWorkoutRowInput: Sendable {
    let id: UUID
    let date: Date
    let title: String
    let payloadData: Data
    let payloadVersion: Int
    let status: ScheduledWorkoutStatus
}

/// Namespace for the planned-workout row mapping helpers used by Today.
enum HomePlannedWorkoutsSection {
    nonisolated static func rowInput(_ record: ScheduledWorkout) -> PlannedWorkoutRowInput {
        PlannedWorkoutRowInput(id: record.id,
                               date: record.scheduledDate,
                               title: record.title,
                               payloadData: record.payloadData,
                               payloadVersion: record.payloadVersion,
                               status: record.status)
    }

    nonisolated static func item(_ input: PlannedWorkoutRowInput) -> PlannedWorkoutsPresenter.Item {
        let detail: String
        if let cardio = try? ScheduledWorkoutStore.decodeCardioType(input.payloadData,
                                                                    version: input.payloadVersion) {
            detail = cardio.displayName
        } else if let plan = try? ScheduledWorkoutStore.decode(input.payloadData,
                                                               version: input.payloadVersion) {
            let sets = plan.exercises.reduce(0) { $0 + $1.sets.count }
            let body = String(localized: "Exercises: \(plan.exercises.count) · Sets: \(sets)")
            detail = body
        } else {
            detail = String(localized: "Workout draft")
        }
        return PlannedWorkoutsPresenter.Item(id: input.id, date: input.date,
                                             title: input.title, detail: detail,
                                             status: input.status)
    }

    nonisolated static func item(_ record: ScheduledWorkout) -> PlannedWorkoutsPresenter.Item {
        item(rowInput(record))
    }

}

struct PlannedWorkoutsListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                  SortDescriptor(\ScheduledWorkout.title)])
    private var records: [ScheduledWorkout]
    @State private var projectedItems: [PlannedWorkoutsPresenter.Item] = []
    @State private var failedStartRecordID: UUID?

    private var projectionSignature: [ScheduledWorkoutTaskSignature] {
        records.map {
            ScheduledWorkoutTaskSignature(id: $0.id,
                                          scheduledDate: $0.scheduledDate,
                                          updatedAt: $0.updatedAt,
                                          statusRaw: $0.statusRaw,
                                          payloadVersion: $0.payloadVersion)
        }
    }

    var body: some View {
        List {
            let items = projectedItems
            if items.isEmpty {
                Text("No saved workout drafts.")
            } else {
                itemSection(String(localized: "Drafts — start anytime"), items: items)
            }
        }
        .listStyle(.insetGrouped)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Saved drafts")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: projectionSignature) {
            let inputs = records.map(HomePlannedWorkoutsSection.rowInput)
            let projected = await Task.detached(priority: .utility) {
                inputs.map(HomePlannedWorkoutsSection.item)
            }.value
            guard !Task.isCancelled else { return }
            projectedItems = projected
        }
        .alert("Couldn't open this workout", isPresented: Binding(
            get: { failedStartRecordID != nil },
            set: { if !$0 { failedStartRecordID = nil } })) {
                Button("Try Again") {
                    if let id = failedStartRecordID,
                       let record = records.first(where: { $0.id == id }) {
                        start(record)
                    }
                }
                Button("Close", role: .cancel) { failedStartRecordID = nil }
            } message: {
                Text("The saved workout could not be read. Try again, or delete it from this list if the problem continues.")
            }
    }

    @ViewBuilder
    private func itemSection(_ title: String, items: [PlannedWorkoutsPresenter.Item]) -> some View {
        Section(title) {
            ForEach(items) { item in
                if let record = records.first(where: { $0.id == item.id }) {
                    plannedRow(for: item, record: record)
                }
            }
        }
    }

    private func plannedRow(for item: PlannedWorkoutsPresenter.Item,
                            record: ScheduledWorkout) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            plannedHeader(for: item)
            plannedActions(for: item, record: record)
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("plannedWorkout.\(record.id.uuidString)")
    }

    private func plannedHeader(for item: PlannedWorkoutsPresenter.Item) -> some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            Image(systemName: "calendar")
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            plannedDetails(for: item)
            Spacer(minLength: 0)
            plannedStatusBadge(for: item)
        }
    }

    private func plannedDetails(for item: PlannedWorkoutsPresenter.Item) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text(item.title)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(item.detail)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: item.date.formatted(date: .abbreviated, time: .shortened))
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    private func plannedStatusBadge(for item: PlannedWorkoutsPresenter.Item) -> some View {
        let label: LocalizedStringKey = item.status == .started ? "IN PROGRESS" : "DRAFT"
        return Text(label)
            .cadenceFont(.captionSemibold)
            .foregroundStyle(CadenceTheme.accentText)
    }

    private func plannedActions(for item: PlannedWorkoutsPresenter.Item,
                                record: ScheduledWorkout) -> some View {
        let startLabel: LocalizedStringKey = item.status == .started ? "Resume" : "Start"
        return HStack(spacing: CadenceTheme.chipGap) {
            Button(startLabel) {
                start(record)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            Button("Delete", role: .destructive) {
                _ = try? ScheduledWorkoutStore.cancel(recordID: record.id, in: context)
            }
            .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
        }
    }

    private func start(_ record: ScheduledWorkout) {
        failedStartRecordID = nil
        if let cardio = try? ScheduledWorkoutStore.decodeCardioType(record.payloadData,
                                                                    version: record.payloadVersion) {
            NotificationCenter.default.post(
                name: .scheduledCardioStartRequested,
                object: ScheduledCardioStartRequest(recordID: record.id, type: cardio))
            return
        }
        guard let plan = try? ScheduledWorkoutStore.decode(record.payloadData,
                                                           version: record.payloadVersion) else {
            failedStartRecordID = record.id
            return
        }
        NotificationCenter.default.post(
            name: .scheduledWorkoutStartRequested,
            object: ScheduledWorkoutStartRequest(recordID: record.id, plan: plan))
    }
}

struct ScheduledWorkoutStartRequest {
    let recordID: UUID
    let plan: EditablePlan
}

struct ScheduledCardioStartRequest {
    let recordID: UUID
    let type: CardioType
}

struct ScheduledYogaLaunch: Identifiable {
    let recordID: UUID
    let occurrenceDayKey: String
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog
    var id: UUID { recordID }
}

extension Notification.Name {
    static let scheduledWorkoutStartRequested = Notification.Name("scheduledWorkout.startRequested")
    static let scheduledCardioStartRequested = Notification.Name("scheduledCardio.startRequested")
}
