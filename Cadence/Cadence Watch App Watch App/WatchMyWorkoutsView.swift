import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// My Workouts page (swipe left from This Week): today's planned sessions, then recent history.
struct WatchMyWorkoutsView: View {
    let plan: WatchSync.TodayPlan?
    /// Watch-owned cardio completions are visible immediately; the phone snapshot
    /// replaces them after acknowledgement.
    var pendingCardioCompletions: [WatchCardioCompletion] = []
    /// Bumped by the manager only after a phone cardio-history snapshot is durably stored.
    var cardioHistoryRevision: Int = 0
    var distanceUnit: DistanceUnitPreference = .kilometers
    /// A page-style TabView builds sibling pages eagerly. Only the visible page
    /// may run its SwiftData load, so scrolling Today stays smooth.
    var isActive: Bool = true
    let onStartSentCardio: (WatchSync.TodayPlan.Session) -> Void
    var onStartPlanned: ((WatchSync.TodayPlan.Session) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var history: [WatchMyWorkouts.HistoryInput] = []
    @State private var cardio: [WatchMyWorkouts.CardioInput] = []
    @State private var pendingDelete: WatchMyWorkoutRow?
    @State private var destinationRow: WatchMyWorkoutRow?
    @State private var longPressHandled = false

    private var rows: [WatchMyWorkoutRow] { WatchMyWorkouts.rows(plan: plan, history: history, cardio: cardio) }

    @ViewBuilder
    var body: some View {
        if isActive {
            content
        } else {
            Color.clear
        }
    }

    private var content: some View {
        let planned = rows.filter { $0.status == .planned }
        let done = rows.filter { $0.status == .completed }
        return List {
            WatchSentWorkoutsSection(onStartCardio: onStartSentCardio)
            if rows.isEmpty && WatchSentWorkoutStore.shared.pending.isEmpty {
                Text("No workouts yet. Planned and completed workouts appear here.")
                    .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !planned.isEmpty {
                Section("Planned") {
                    ForEach(planned) { row in
                        workoutRow(row)
                    }
                }
            }
            if !done.isEmpty {
                Section("Done") {
                    ForEach(done) { row in
                        workoutRow(row)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("My Workouts")
        .accessibilityIdentifier("watch.myWorkouts")
        .navigationDestination(isPresented: Binding(
            get: { destinationRow != nil },
            set: { if !$0 { destinationRow = nil } }
        )) {
            if let destinationRow {
                WatchMyWorkoutDestination(row: destinationRow,
                                          pendingCardioCompletions: pendingCardioCompletions,
                                          onStartPlanned: onStartPlanned)
            }
        }
        .alert("Delete workout?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), presenting: pendingDelete) { row in
            Button("Delete", role: .destructive) {
                delete(row)
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: { row in
            Text("Remove \(row.title) from your Watch and iPhone history?")
        }
        .task(id: "\(isActive)|\(cardioHistoryRevision)|\(pendingCardioCompletions.map(\.id.uuidString).joined(separator: ","))") {
            guard isActive else { return }
            await load()
        }
        .onReceive(NotificationCenter.default.publisher(for: WatchLocalHistoryMutation.name)) { _ in
            // Strength is already in the Watch SwiftData store; refresh its local
            // projection immediately rather than waiting for the phone round trip.
            guard isActive else { return }
            Task { await load() }
        }
    }

    private func workoutRow(_ row: WatchMyWorkoutRow) -> some View {
        Button {
            // A long press arms deletion; it must not also open the row.
            guard !longPressHandled else {
                longPressHandled = false
                return
            }
            destinationRow = row
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(WatchType.bodySemibold)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let date = row.date {
                    subtitle(row, date: date)
                        .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let origin = row.originLabel {
                        Text(origin).font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                } else if !row.exerciseNames.isEmpty {
                    Text(row.exerciseNames.prefix(3).joined(separator: " · "))
                        .font(WatchType.caption).foregroundStyle(WatchTone.secondary).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .accessibilityAction(named: Text("Delete workout")) {
            guard row.status == .completed else { return }
            pendingDelete = row
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
            guard row.status == .completed else { return }
            WatchHaptics.tap()
            longPressHandled = true
            pendingDelete = row
            // If no tap follows the long press, don't swallow the next real tap.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { longPressHandled = false }
        })
    }

    private func subtitle(_ row: WatchMyWorkoutRow, date: Date) -> Text {
        let day = Text(date, format: .dateTime.month().day())
        if row.showsSetCount { return day + Text(verbatim: " · ") + Text("\(row.setCount) sets") }
        if let summary = row.cardioSummary(distanceUnit: distanceUnit) { return day + Text(verbatim: " · \(summary)") }
        return day
    }

    private func delete(_ row: WatchMyWorkoutRow) {
        let now = Date()
        switch row.source {
        case .strength(let id):
            let descriptor = FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.id == id })
            if let session = (try? context.fetch(descriptor))?.first {
                session.deletedAt = now
                try? context.save()
            }
            WatchSyncSender.send([
                "action": "delete_history",
                "session_id": id.uuidString,
                "timestamp": now.timeIntervalSince1970,
            ])
        case .cardio(let id):
            let descriptor = FetchDescriptor<WatchCardioHistoryRecord>(
                predicate: #Predicate { $0.id == id })
            if let record = (try? context.fetch(descriptor))?.first {
                context.delete(record)
                try? context.save()
            }
            watchManager.discardPendingCardioCompletion(id)
            WatchSyncSender.send([
                "action": "delete_history",
                "cardio_id": id.uuidString,
                "timestamp": now.timeIntervalSince1970,
            ])
        case .planned:
            return
        }
        Task { await load() }
    }

    /// Fetch and map off the main actor; only the Sendable projections return.
    private func load() async {
        let container = context.container
        let pending = pendingCardioCompletions
        let historyLimit = WatchSync.CardioHistorySnapshot.maxLiveItems
        let snapshot = await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            var descriptor = FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.deletedAt == nil },
                sortBy: [SortDescriptor(\.date, order: .reverse)])
            descriptor.fetchLimit = 60
            let sessions = (try? bg.fetch(descriptor)) ?? []
            let history = sessions.filter { $0.endedAt != nil || $0.isLogged }.map {
                WatchMyWorkouts.HistoryInput(id: $0.id, title: $0.title, date: $0.date,
                                             setCount: $0.completedOwnerWorkingSetCount)
            }
            var cardioDescriptor = FetchDescriptor<WatchCardioHistoryRecord>(
                sortBy: [SortDescriptor(\.start, order: .reverse)])
            cardioDescriptor.fetchLimit = historyLimit
            let mirrored = ((try? bg.fetch(cardioDescriptor)) ?? []).map {
                WatchMyWorkouts.CardioInput(id: $0.id, title: $0.title, type: $0.typeRaw,
                                            start: $0.start, end: $0.end,
                                            distanceMeters: $0.distanceMeters,
                                            importLabel: $0.importLabel,
                                            hasRichSummary: $0.summaryData.flatMap(WatchWorkoutHistorySummary.decode) != nil)
            }
            let mirroredIDs = Set(mirrored.map(\.id))
            let local = pending
                .filter { !mirroredIDs.contains($0.id) }
                .map {
                    WatchMyWorkouts.CardioInput(id: $0.id, title: $0.title ?? $0.type.displayName,
                                                type: $0.type.rawValue, start: $0.start, end: $0.end,
                                                distanceMeters: $0.distanceMeters,
                                                importLabel: String(localized: "Saved on Watch"),
                                                hasRichSummary: true)
                }
            return (history, mirrored + local)
        }.value
        history = snapshot.0
        cardio = snapshot.1
    }
}
