import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Phase 3 of routine/schedule separation: Watch TodayPlan user-scheduled
/// occurrences, coach/scheduled distinction, and Watch start/completion
/// provenance back to the original occurrence key.
struct RoutineSchedulePhase3Tests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      _ hour: Int = 9, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    private let strengthPlan = EditablePlan(
        title: "Push Day",
        warmupMinutes: 5,
        cooldownMinutes: 5,
        exercises: [
            EditableExercise(name: "Bench Press", sets: [
                EditableSet(targetReps: 8, targetWeight: 60),
            ], notes: "")
        ])

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath),
                   encoding: .utf8)
    }

    // MARK: - TodayPlan schema / projection

    @Test func todayPlanSessionProvenanceRoundTripsAndDefaultsWhenAbsent() throws {
        let recordID = UUID()
        let dayKey = "2026-12-16"
        let plan = WatchSync.TodayPlan(sessions: [
            .init(id: "scheduled", kind: .strength, label: "Push Day",
                  exerciseNames: ["Bench Press"], repLadder: [8],
                  isUserScheduled: true, scheduledWorkoutID: recordID,
                  occurrenceDayKey: dayKey)
        ])
        let context = WatchSync.TodayPlan.contextDict(plan)
        let decoded = try #require(WatchSync.TodayPlan.from(context: context))
        let session = try #require(decoded.sessions.first)
        #expect(session.isUserScheduled)
        #expect(session.scheduledWorkoutID == recordID)
        #expect(session.occurrenceDayKey == dayKey)

        var rows = try #require(context[WatchSync.Key.todayPlanSessions] as? [[String: Any]])
        rows[0].removeValue(forKey: "isUserScheduled")
        rows[0].removeValue(forKey: "scheduledWorkoutID")
        rows[0].removeValue(forKey: "occurrenceDayKey")
        let legacy = try #require(WatchSync.TodayPlan.sessions(fromRows: rows).first)
        #expect(!legacy.isUserScheduled)
        #expect(legacy.scheduledWorkoutID == nil)
        #expect(legacy.occurrenceDayKey == nil)
    }

    @Test func bridgeProjectsTodayStrengthAndCardioAndExcludesStartedOccurrences() throws {
        let today = date(2026, 12, 16, 9)
        let strengthID = UUID()
        let cardioID = UUID()
        let startedID = UUID()
        let strengthPayload = try ScheduledWorkoutStore.encode(strengthPlan)
        let cardioPayload = try ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run")
        let snapshots = [
            ScheduledWorkoutSnapshot(id: strengthID, scheduledDate: today,
                                     title: "Push Day", durationMinutes: 45,
                                     timeZoneIdentifier: "UTC",
                                     scheduledDayKey: "2026-12-16"),
            ScheduledWorkoutSnapshot(id: cardioID, scheduledDate: date(2026, 12, 16, 18),
                                     title: "Easy Run", durationMinutes: 30,
                                     timeZoneIdentifier: "UTC",
                                     scheduledDayKey: "2026-12-16"),
            ScheduledWorkoutSnapshot(id: startedID, scheduledDate: today,
                                     title: "Started Lift", durationMinutes: 30,
                                     timeZoneIdentifier: "UTC",
                                     scheduledDayKey: "2026-12-16",
                                     occurrenceOverrides: [
                                         ScheduleOccurrenceOverride(
                                             occurrenceDayKey: "2026-12-16",
                                             status: .started,
                                             sessionID: UUID(),
                                             updatedAt: today)
                                     ])
        ]
        let payloads: [UUID: ScheduledWorkoutPayload] = [
            strengthID: try ScheduledWorkoutStore.decodePayload(
                strengthPayload, version: ScheduledWorkoutStore.currentPayloadVersion),
            cardioID: try ScheduledWorkoutStore.decodePayload(
                cardioPayload, version: ScheduledWorkoutStore.currentPayloadVersion),
            startedID: try ScheduledWorkoutStore.decodePayload(
                strengthPayload, version: ScheduledWorkoutStore.currentPayloadVersion),
        ]
        let sessions = ScheduledWatchTodayBridge.sessions(
            records: snapshots, payloads: payloads,
            now: date(2026, 12, 16, 12), calendar: calendar)
        #expect(sessions.count == 2)
        #expect(sessions.map(\.kind) == [.strength, .cardio])
        let strength = try #require(sessions.first { $0.kind == .strength })
        #expect(strength.isUserScheduled)
        #expect(strength.scheduledWorkoutID == strengthID)
        #expect(strength.occurrenceDayKey == "2026-12-16")
        #expect(strength.id == ScheduledWatchTodayBridge.occurrenceSessionID(
            recordID: strengthID, occurrenceDayKey: "2026-12-16"))
        #expect(strength.exerciseNames == ["Bench Press"])
        #expect(strength.repLadder == [8])
        #expect(strength.planPayload?.strength?.prescriptions.first?.sets.first?.targetReps == 8)
        let cardio = try #require(sessions.first { $0.kind == .cardio })
        #expect(cardio.isUserScheduled)
        #expect(cardio.scheduledWorkoutID == cardioID)
        #expect(cardio.cardioType == "run")
        #expect(cardio.durationMinutes == 30)
        #expect(!sessions.contains { $0.scheduledWorkoutID == startedID })
    }

    @Test func rescheduledOccurrenceKeepsOriginalDayKeyInWatchSession() throws {
        let originalKey = "2026-12-15"
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 15, 9),
            title: "Push Day",
            durationMinutes: 30,
            timeZoneIdentifier: "UTC",
            scheduledDayKey: originalKey,
            occurrenceOverrides: [
                ScheduleOccurrenceOverride(
                    occurrenceDayKey: originalKey,
                    status: .rescheduled,
                    rescheduledDate: date(2026, 12, 16, 18),
                    rescheduledDayKey: "2026-12-16",
                    updatedAt: date(2026, 12, 15, 10))
            ])
        let payloadData = try ScheduledWorkoutStore.encode(strengthPlan)
        let payload = try ScheduledWorkoutStore.decodePayload(
            payloadData, version: ScheduledWorkoutStore.currentPayloadVersion)
        let sessions = ScheduledWatchTodayBridge.sessions(
            records: [snapshot], payloads: [snapshot.id: payload],
            now: date(2026, 12, 16, 12), calendar: calendar)
        let session = try #require(sessions.first)
        #expect(session.occurrenceDayKey == originalKey)
        #expect(session.scheduledWorkoutID == snapshot.id)
        #expect(session.isUserScheduled)
    }

    @Test func mergePrefersScheduledSameModalityAndRetainsDifferentCoachModality() {
        let coachStrength = WatchSync.TodayPlan.Session(
            id: "coach-strength", kind: .strength, label: "Coach Lift",
            exerciseNames: ["Squat"])
        let coachCardio = WatchSync.TodayPlan.Session(
            id: "coach-cardio", kind: .cardio, label: "Coach Run",
            cardioType: "run", durationMinutes: 25)
        let coach = WatchSync.TodayPlan(sessions: [coachStrength, coachCardio])
        let scheduledStrength = WatchSync.TodayPlan.Session(
            id: "scheduled-strength", kind: .strength, label: "Push Day",
            exerciseNames: ["Bench Press"], isUserScheduled: true,
            scheduledWorkoutID: UUID(), occurrenceDayKey: "2026-12-16")
        let merged = ScheduledWatchTodayBridge.mergedPlan(
            coach: coach, scheduled: [scheduledStrength], updatedAt: Date())
        #expect(merged.sessions.map(\.id) == ["scheduled-strength", "coach-cardio"])
        #expect(merged.sessions[0].isUserScheduled)
        #expect(!merged.sessions[1].isUserScheduled)

        let scheduledCardio = WatchSync.TodayPlan.Session(
            id: "scheduled-cardio", kind: .cardio, label: "Easy Run",
            cardioType: "run", durationMinutes: 30, isUserScheduled: true,
            scheduledWorkoutID: UUID(), occurrenceDayKey: "2026-12-16")
        let cardioMerged = ScheduledWatchTodayBridge.mergedPlan(
            coach: coach, scheduled: [scheduledCardio], updatedAt: Date())
        #expect(cardioMerged.sessions.map(\.id) == ["scheduled-cardio", "coach-strength"])

        let rest = WatchSync.TodayPlan(sessions: [
            .init(id: "rest", kind: .rest, label: "Rest day")
        ])
        let restMerged = ScheduledWatchTodayBridge.mergedPlan(
            coach: rest, scheduled: [scheduledStrength], updatedAt: Date())
        #expect(restMerged.sessions.map(\.id) == ["scheduled-strength"])
        #expect(!restMerged.isRestDay)

        let unchanged = ScheduledWatchTodayBridge.mergedPlan(
            coach: coach, scheduled: [], updatedAt: Date())
        #expect(unchanged.sessions == coach.sessions)
    }

    @Test func watchTodayRecommendationsMarkUserScheduledRows() {
        let scheduled = WatchSync.TodayPlan.Session(
            id: "scheduled", kind: .strength, label: "Push Day",
            exerciseNames: ["Bench Press"], isUserScheduled: true,
            scheduledWorkoutID: UUID(), occurrenceDayKey: "2026-12-16")
        let plan = WatchSync.TodayPlan(sessions: [scheduled])
        let rows = WatchTodayRecommendations.rows(for: plan)
        #expect(rows.count == 1)
        #expect(rows.first?.isUserScheduled == true)
        #expect(rows.first?.session.scheduledWorkoutID == scheduled.scheduledWorkoutID)
    }

    // MARK: - Transport schema

    @Test func cardioCompletionProvenanceRoundTripsAndLegacyPayloadDecodes() throws {
        let recordID = UUID()
        let value = WatchCardioCompletion(
            type: .run,
            start: date(2026, 12, 16, 9),
            end: date(2026, 12, 16, 9, 30),
            scheduledWorkoutID: recordID,
            scheduledOccurrenceDayKey: "2026-12-16")
        let decoded = try WatchCardioCompletion.decode(value.encoded())
        #expect(decoded.scheduledWorkoutID == recordID)
        #expect(decoded.scheduledOccurrenceDayKey == "2026-12-16")

        var json = try #require(JSONSerialization.jsonObject(with: value.encoded()) as? [String: Any])
        json.removeValue(forKey: "scheduledWorkoutID")
        json.removeValue(forKey: "scheduledOccurrenceDayKey")
        let legacy = try WatchCardioCompletion.decode(JSONSerialization.data(withJSONObject: json))
        #expect(legacy.scheduledWorkoutID == nil)
        #expect(legacy.scheduledOccurrenceDayKey == nil)
    }

    // MARK: - Watch start / completion provenance

    #if canImport(SwiftData)
    @MainActor
    @Test func watchStrengthFlowCarriesScheduledProvenanceThroughSetEndResumeAndDiscard() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let recordID = UUID()
        let dayKey = "2026-12-16"
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                           cooldownDefault: 0, restDefault: 60)
        model.start(title: "Push Day", plannedExerciseNames: ["Bench Press"],
                    createSession: true, scheduledWorkoutID: recordID,
                    occurrenceDayKey: dayKey)
        #expect(model.session?.scheduledWorkoutID == recordID)
        #expect(model.session?.scheduledOccurrenceDayKey == dayKey)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        _ = model.logSet()
        let log = try #require(model.lastSyncPayload)
        #expect(log[WatchScheduledOccurrenceTransportKey.scheduledWorkoutID] as? String
                == recordID.uuidString)
        #expect(log[WatchScheduledOccurrenceTransportKey.occurrenceDayKey] as? String == dayKey)

        let session = try #require(model.session)
        let resumed = WatchStrengthFlowModel(context: context)
        resumed.start(resuming: session)
        #expect(resumed.session?.scheduledWorkoutID == recordID)
        #expect(resumed.session?.scheduledOccurrenceDayKey == dayKey)

        model.finish()
        model.skipCooldown()
        let end = try #require(model.endSessionPayload())
        #expect(end[WatchScheduledOccurrenceTransportKey.scheduledWorkoutID] as? String
                == recordID.uuidString)
        #expect(end[WatchScheduledOccurrenceTransportKey.occurrenceDayKey] as? String == dayKey)

        let discardModel = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                                  cooldownDefault: 0, restDefault: 60)
        discardModel.start(title: "Push Day", plannedExerciseNames: ["Bench Press"],
                           createSession: true, scheduledWorkoutID: recordID,
                           occurrenceDayKey: dayKey)
        let discardExercise = try #require(discardModel.exerciseList.first?.exercise)
        discardModel.startLogSet(for: discardExercise)
        _ = discardModel.logSet()
        discardModel.cancel()
        let discard = try #require(discardModel.discardPayload)
        #expect(discard["action"] as? String == "discard_session")
        #expect(discard[WatchScheduledOccurrenceTransportKey.scheduledWorkoutID] as? String
                == recordID.uuidString)
        #expect(discard[WatchScheduledOccurrenceTransportKey.occurrenceDayKey] as? String == dayKey)
    }

    @MainActor
    @Test func watchStrengthSyncStartsAndCompletesTheLinkedOccurrenceOnly() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let anchor = date(2026, 12, 14, 9)
        let payload = try ScheduledWorkoutStore.encode(strengthPlan)
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Repeating Lift",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: anchor,
                durationMinutes: 45,
                repeatWeekdays: [1, 3],
                timeZoneIdentifier: "UTC"),
            in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        let sessionID = UUID()
        let key = "2026-12-16"
        let provenance: [String: Any] = [
            WatchScheduledOccurrenceTransportKey.scheduledWorkoutID: row.id.uuidString,
            WatchScheduledOccurrenceTransportKey.occurrenceDayKey: key,
        ]
        var log: [String: Any] = [
            "action": "log_set",
            "session_id": sessionID.uuidString,
            "set_id": UUID().uuidString,
            "exercise": "Bench Press",
            "weight": 60.0,
            "reps": 8,
            "is_warmup": false,
            "timestamp": date(2026, 12, 16, 9).timeIntervalSince1970,
            "session_title": "Repeating Lift",
        ]
        log.merge(provenance) { _, new in new }
        #expect(try WatchStrengthSyncApplier.apply(userInfo: log, in: context) == .logSet)
        let started = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == key
        })
        #expect(started.status == .started)
        #expect(started.sessionID == sessionID)
        let mirrored = try #require(try context.fetch(FetchDescriptor<WorkoutSession>()).first)
        #expect(mirrored.scheduledWorkoutID == row.id)
        #expect(mirrored.scheduledOccurrenceDayKey == key)

        var end: [String: Any] = [
            "action": "end_session",
            "session_id": sessionID.uuidString,
            "ended_at": date(2026, 12, 16, 9, 50).timeIntervalSince1970,
            "session_title": "Repeating Lift",
        ]
        end.merge(provenance) { _, new in new }
        #expect(try WatchStrengthSyncApplier.apply(userInfo: end, in: context) == .endSession)
        let completed = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == key
        })
        #expect(completed.status == .completed)
        #expect(completed.sessionID == sessionID)

        let snapshot = ScheduledWorkoutSnapshot(record: row)
        let later = ScheduledWorkoutOccurrencePresenter.occurrences(
            of: snapshot, from: date(2026, 12, 21, 0),
            to: date(2026, 12, 22, 0), calendar: calendar)
        #expect(later.count == 1)

        // A late new set must not regress the completed occurrence to started.
        log["set_id"] = UUID().uuidString
        log["timestamp"] = date(2026, 12, 16, 10).timeIntervalSince1970
        _ = try WatchStrengthSyncApplier.apply(userInfo: log, in: context)
        let afterLate = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == key
        })
        #expect(afterLate.status == .completed)
        #expect(afterLate.sessionID == sessionID)
    }

    @MainActor
    @Test func watchDiscardReturnsStartedOccurrenceToTheQueue() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let day = date(2026, 12, 16, 9)
        let payload = try ScheduledWorkoutStore.encode(strengthPlan)
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: day,
                durationMinutes: 45,
                repeatWeekdays: [3],
                timeZoneIdentifier: "UTC"),
            in: context, now: day.addingTimeInterval(-60), calendar: calendar)
        let sessionID = UUID()
        let provenance: [String: Any] = [
            WatchScheduledOccurrenceTransportKey.scheduledWorkoutID: row.id.uuidString,
            WatchScheduledOccurrenceTransportKey.occurrenceDayKey: "2026-12-16",
        ]
        var log: [String: Any] = [
            "action": "log_set",
            "session_id": sessionID.uuidString,
            "set_id": UUID().uuidString,
            "exercise": "Bench Press",
            "weight": 60.0,
            "reps": 8,
            "is_warmup": false,
            "timestamp": day.timeIntervalSince1970,
        ]
        log.merge(provenance) { _, new in new }
        _ = try WatchStrengthSyncApplier.apply(userInfo: log, in: context)
        var discard: [String: Any] = [
            "action": "discard_session",
            "session_id": sessionID.uuidString,
        ]
        discard.merge(provenance) { _, new in new }
        #expect(try WatchStrengthSyncApplier.apply(userInfo: discard, in: context) == .discardSession)
        let restored = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        })
        #expect(restored.status == .scheduled)
        #expect(restored.sessionID == nil)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).isEmpty)
    }

    @MainActor
    @Test func watchCardioCompletionCompletesOnlyItsScheduledOccurrence() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let payload = try ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run")
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Easy Run",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: anchor,
                durationMinutes: 30,
                repeatWeekdays: [1, 3],
                timeZoneIdentifier: "UTC"),
            in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        let start = date(2026, 12, 16, 18)
        let completion = WatchCardioCompletion(
            type: .run, start: start, end: start.addingTimeInterval(1_800),
            scheduledWorkoutID: row.id,
            scheduledOccurrenceDayKey: "2026-12-16")
        #expect(try WatchScheduledOccurrenceLinker.completeCardio(completion, in: context))
        let override = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        })
        #expect(override.status == .completed)
        #expect(row.status == .scheduled)
        let snapshot = ScheduledWorkoutSnapshot(record: row)
        #expect(ScheduledWorkoutOccurrencePresenter.occurrences(
            of: snapshot, from: date(2026, 12, 21, 0),
            to: date(2026, 12, 22, 0), calendar: calendar).count == 1)
        // Duplicate receipt is a no-op and does not report another change.
        #expect(try WatchScheduledOccurrenceLinker.completeCardio(completion, in: context) == false)
    }
    #endif

    // MARK: - Source / localization guards

    @Test func phoneAndWatchWireScheduledOccurrencesAndProvenance() throws {
        let lifecycle = try source(
            "Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains("ScheduledWatchTodayBridge.todayPlan"))
        #expect(lifecycle.contains("refreshWatchTodayPlanIfNeeded"))

        let rootView = try source(
            "Cadence/Cadence Watch App Watch App/WatchRootView.swift")
        #expect(rootView.contains("scheduledWorkoutID: session.scheduledWorkoutID"))
        #expect(rootView.contains("scheduledOccurrence: activeIntervalSession.scheduledOccurrence"))

        let cardioStart = try source(
            "Cadence/Cadence Watch App Watch App/WatchRootView+CardioStart.swift")
        #expect(cardioStart.contains("WatchScheduledOccurrenceProvenance(session: session)"))
        #expect(cardioStart.contains("scheduledOccurrence: provenance"))

        let row = try source(
            "Cadence/Cadence Watch App Watch App/WatchRecommendationRow.swift")
        #expect(row.contains("LocalizedStringKey(\"Scheduled\")"))

        let cardioSync = try source(
            "Cadence/Cadence Watch App Watch App/WatchWorkoutManagerCardioSync.swift")
        #expect(cardioSync.contains("scheduledWorkoutID: activeScheduledOccurrence?.scheduledWorkoutID"))

        let appModel = try source("Cadence/Cadence/App/AppModel.swift")
        #expect(appModel.contains("WatchScheduledOccurrenceLinker.completeCardio"))
        #expect(appModel.contains(".scheduledWorkoutChanged"))

        // Phone-started and linked sessions keep the original occurrence key
        // so completion/abandonment always targets the right day after a move.
        let materialize = try source(
            "Cadence/Cadence/Features/Home/HomeView+MaterializePlan.swift")
        #expect(materialize.contains("session.scheduledOccurrenceDayKey"))
        let actions = try source(
            "Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(actions.contains("occurrenceDayKey: session.scheduledOccurrenceDayKey"))
        let rootTab = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(rootTab.contains("occurrenceDayKey: session.scheduledOccurrenceDayKey"))

        // Automatic Watch cardio finish clears the persisted occurrence link
        // even before the cardio screen disappears.
        let inactivity = try source(
            "Cadence/Cadence Watch App Watch App/WatchWorkoutManager+CardioInactivity.swift")
        #expect(inactivity.contains("setActiveScheduledOccurrence(nil)"))

        let catalog = try Data(contentsOf: root().appendingPathComponent(
            "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"))
        let object = try #require(try JSONSerialization.jsonObject(with: catalog) as? [String: Any])
        let strings = try #require(object["strings"] as? [String: Any])
        let entry = try #require(strings["Scheduled"] as? [String: Any])
        let locales = try #require(entry["localizations"] as? [String: Any])
        for locale in ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"] {
            let localization = try #require(locales[locale] as? [String: Any])
            let unit = try #require(localization["stringUnit"] as? [String: Any])
            let value = try #require(unit["value"] as? String)
            #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
