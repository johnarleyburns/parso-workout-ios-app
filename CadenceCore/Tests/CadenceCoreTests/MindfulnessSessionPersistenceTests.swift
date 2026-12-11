#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceCore

@MainActor
struct MindfulnessSessionPersistenceTests {
    @Test func saveIfAbsentIsIdempotentByStableID() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let id = UUID()
        let session = MindfulnessSession(
            id: id,
            kind: .yoga,
            start: Date(timeIntervalSince1970: 1_700_000_000),
            endedAt: Date(timeIntervalSince1970: 1_700_000_600),
            plannedDurationSeconds: 600,
            practiceSeconds: 600,
            routineID: "sunrise-salute",
            routineTitle: "Sunrise Salute",
            completedSteps: 4,
            totalSteps: 4,
            source: .watch,
            isLogged: true)

        #expect(try MindfulnessSessionStore.saveIfAbsent(session, in: context))
        #expect(try !MindfulnessSessionStore.saveIfAbsent(session, in: context))
        #expect(try context.fetch(FetchDescriptor<MindfulnessSession>()).count == 1)
    }

    @Test func completionMakesTheSameStableSession() throws {
        let completion = WatchMindfulnessCompletion(
            kind: .yoga,
            start: Date(timeIntervalSince1970: 1_700_000_000),
            endedAt: Date(timeIntervalSince1970: 1_700_000_600),
            plannedDurationSeconds: 600,
            practiceSeconds: 590,
            routineID: "sunrise-salute",
            routineTitle: "Sunrise Salute",
            completedSteps: 3,
            totalSteps: 4,
            source: .watch,
            isLogged: true)
        let session = completion.makeSession()
        #expect(session.id == completion.id)
        #expect(session.kind == .yoga)
        #expect(session.source == .watch)
        #expect(session.routineID == "sunrise-salute")
    }
}
#endif
