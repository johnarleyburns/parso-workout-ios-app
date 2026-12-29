import Foundation
import Testing
@testable import CadenceCore
#if canImport(SwiftData)
import SwiftData
#endif

struct WorkoutLogLoadTests {
    @Test func aBarbellTotalIsSplitIntoPlatesAndBar() {
        let load = WorkoutLogLoad(kilograms: 100, mode: .barbell, barKg: 20, doublesPairs: true)
        #expect(load.weight == 80 && load.bar == 20 && load.mode == .barbell)
        let light = WorkoutLogLoad(kilograms: 15, mode: .barbell, barKg: 20, doublesPairs: true)
        #expect(light.weight == 15 && light.bar == 0 && light.mode == nil)
    }

    @Test func aPairOfDumbbellsCountsTogetherOnlyWhenAsked() {
        #expect(WorkoutLogLoad(kilograms: 20, mode: .dualDumbbell, barKg: 0, doublesPairs: true).weight == 40)
        #expect(WorkoutLogLoad(kilograms: 40, mode: .dualDumbbell, barKg: 0, doublesPairs: false).weight == 40)
        #expect(WorkoutLogLoad(kilograms: 20, mode: .singleDumbbell, barKg: 0, doublesPairs: true).weight == 20)
        #expect(WorkoutLogLoad(kilograms: 60, mode: nil, barKg: 0, doublesPairs: true).weight == 60)
    }

    @Test func theFileSaysWhatNeedsAsking() throws {
        let file = try WorkoutLogFile(data: Data(WorkoutLogSample.text.utf8), unit: .kilograms)
        #expect(file.hasPairedWeights)
        #expect(file.unknownExercises == ["Zorblatt Press (Machine)"])
    }
}

enum WorkoutLogSample {
    static let text = """
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2025-03-04 18:03:22,Push,1h,"Bench Press (Barbell)",W,60,10,0,0,"","",
    2025-03-04 18:03:22,Push,1h,"Bench Press (Barbell)",1,100,5,0,0,"","",9
    2025-03-04 18:03:22,Push,1h,"Bicep Curl (Dumbbell)",1,15,12,0,0,"","",
    2025-03-04 18:03:22,Push,1h,"Zorblatt Press (Machine)",1,40,8,0,0,"","",
    2025-03-04 18:03:22,Push,1h,"Running",1,0,0,5,1500,"","",
    2025-03-06 18:00:00,Pull,1h,"Pull Up",1,10,6,0,0,"","",
    """
}

#if canImport(SwiftData)
@MainActor
struct WorkoutLogImportTests {
    private func importSample(_ context: ModelContext) throws -> WorkoutLogImportResult {
        let file = try WorkoutLogFile(data: Data(WorkoutLogSample.text.utf8), unit: .kilograms)
        let session = try WorkoutLogImportSession(context: context, doublesPairs: true)
        for workout in file.workouts { try session.add(workout) }
        return try session.finish()
    }

    @Test func workoutsArriveAsFinishedHistoryWithTheirRealLoads() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let result = try importSample(context)
        #expect(result.sessionIDs.count == 2 && result.sets == 5)
        #expect(result.cardio.addedIDs.count == 1)
        #expect(result.newExercises == ["Zorblatt Press (Machine)"])
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.date)]))
        #expect(sessions.map(\.title) == ["Push", "Pull"])
        #expect(sessions.allSatisfy { $0.isLogged && $0.endedAt != nil })
        let sets = (sessions[0].sets ?? []).sorted { $0.order < $1.order }
        #expect(sets.map { $0.exercise?.name } == ["Bench Press", "Bench Press", "Dumbbell Curl", "Zorblatt Press (Machine)"])
        #expect(sets[0].isWarmup && !sets[1].isWarmup && sets[1].rpe == 9)
        #expect(abs(sets[1].effectiveLoadKg - 100) < 0.001)
        #expect(sets[2].effectiveLoadKg == 30)
        let pullUp = try #require(sessions[1].sets?.first)
        #expect(pullUp.usesBodyweight && pullUp.weight == 10)
        let run = try #require(try context.fetch(FetchDescriptor<CardioWorkout>()).first)
        #expect(run.typeValue == .run && run.distance == 5_000)
    }

    @Test func importingTwiceAddsNothingTwice() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try importSample(context)
        let again = try importSample(context)
        #expect(!again.addedAnything && again.alreadyHere == 3)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 2)
    }

    @Test func undoTakesBackOnlyTheImport() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        context.insert(WorkoutSession(title: "Mine", date: Date(timeIntervalSince1970: 0), endedAt: Date(timeIntervalSince1970: 60)))
        try context.save()
        let result = try importSample(context)
        #expect(try WorkoutLogImportSession.undo(result, in: context) == 3)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).map(\.title) == ["Mine"])
        #expect(try context.fetchCount(FetchDescriptor<CardioWorkout>()) == 0)
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(!exercises.contains { $0.name.hasPrefix("Zorblatt") })
    }

    @Test func undoKeepsAnAddedExerciseThatWasUsedSince() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let result = try importSample(context)
        let added = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.name.hasPrefix("Zorblatt") })
        let mine = WorkoutSession(title: "Mine", date: Date(timeIntervalSince1970: 0), endedAt: Date(timeIntervalSince1970: 60))
        context.insert(mine)
        context.insert(SetEntry(weight: 50, reps: 5, session: mine, exercise: added))
        try context.save()
        _ = try WorkoutLogImportSession.undo(result, in: context)
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.contains { $0.name.hasPrefix("Zorblatt") })
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 1)
    }
}
#endif
