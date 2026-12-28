import Foundation
import Testing
@testable import CadenceCore

/// Histories exported by Strong, Hevy, FitNotes and Fitbod.
struct WorkoutLogFileTests {
    private let utc = TimeZone(secondsFromGMT: 0)!
    private func read(_ text: String, unit: MeasurementUnitPreference = .kilograms) throws -> WorkoutLogFile {
        try WorkoutLogFile(data: Data(text.utf8), unit: unit, timeZone: utc)
    }

    private let strong = """
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Bench Press (Barbell)",W,45,10,0,0,"","Felt good",
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Bench Press (Barbell)",1,185,8,0,0,"paused","Felt good",8.5
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Bench Press (Barbell)",D,135,12,0,0,"","Felt good",
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Bench Press (Barbell)",Rest Timer,0,0,0,90,"","Felt good",
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Plank",1,0,0,0,60,"","Felt good",
    2025-03-04 18:03:22,"Push, heavy",1h 5m,"Running",1,0,0,2,1200,"","Felt good",
    2025-03-06 07:00:00,Pull,45m,"Pull Up",1,0,9,0,0,"","",
    """

    @Test func strongInPounds() throws {
        let file = try read(strong, unit: .pounds)
        #expect(file.source == .strong && file.declaredUnit == nil)
        #expect(file.workouts.count == 2 && file.setCount == 4 && file.timedSets == 1)
        let push = file.workouts[0]
        #expect(push.title == "Push, heavy" && push.notes == "Felt good")
        #expect(push.start == ISO8601DateFormatter().date(from: "2025-03-04T18:03:22Z"))
        #expect(push.end == push.start.addingTimeInterval(65 * 60))
        let bench = push.exercises[0].sets
        #expect(bench.map(\.kind) == [.warmup, .working, .drop])
        #expect(abs(bench[1].weight - 83.914) < 0.01 && bench[1].reps == 8 && bench[1].rpe == 8.5 && bench[1].note == "paused")
        #expect(push.cardio.count == 1 && push.cardio[0].type == .run && push.cardio[0].seconds == 1_200)
        #expect(abs((push.cardio[0].meters ?? 0) - 3_218.688) < 0.01)
    }

    @Test func strongWithSemicolonsNamesItsUnits() throws {
        let file = try read("""
        Workout #;Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (kg);Reps;RPE;Distance (meters);Seconds;Notes;Workout Notes
        "1";"2025-03-04 18:03:22";"Legs";"3600";"Squat (Barbell)";"1";"102,5";"5";"";"";"";"";""
        "1";"2025-03-04 18:03:22";"Legs";"3600";"Squat (Barbell)";"Note";"";"";"";"";"";"Belt";""
        """, unit: .pounds)
        #expect(file.source == .strong && file.declaredUnit == .kilograms && file.setCount == 1)
        #expect(file.workouts[0].exercises[0].sets[0].weight == 102.5)
        #expect(file.workouts[0].end == file.workouts[0].start.addingTimeInterval(3_600))
    }

    @Test func hevy() throws {
        let file = try read("""
        "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_lbs","reps","distance_miles","duration_seconds","rpe"
        "Upper","22 Dec 2025, 18:03","22 Dec 2025, 19:10","","Bicep Curl (Dumbbell)",,"",0,"normal",30,12,,,9
        "Upper","22 Dec 2025, 18:03","22 Dec 2025, 19:10","","Bicep Curl (Dumbbell)",,"",1,"failure",30,9,,,10
        "Upper","22 Dec 2025, 18:03","22 Dec 2025, 19:10","","Treadmill",,"",0,"normal",,,1,600,
        """)
        #expect(file.source == .hevy && file.declaredUnit == .pounds)
        let workout = file.workouts[0]
        #expect(workout.end?.timeIntervalSince(workout.start) == 4_020.0)
        #expect(workout.exercises[0].sets.map(\.kind) == [.working, .failure])
        #expect(abs(workout.exercises[0].sets[0].weight - 13.608) < 0.01)
        #expect(workout.cardio[0].meters == DistanceFormat.metersPerMile)
    }

    @Test func fitNotesHasDaysInsteadOfWorkouts() throws {
        let file = try read("""
        Date,Exercise,Category,Weight,Weight Unit,Reps,Distance,Distance Unit,Time,Comment
        2024-08-03,Flat Barbell Bench Press,Chest,45.0,kgs,12,,,,
        2024-08-03,Barbell Curl,Biceps,50,lbs,10,,,,easy
        2024-08-03,Cycling,Cardio,,,,5,km,0:20:00,
        2024-08-05,Barbell Squat,Legs,80,kgs,5,,,,
        """)
        #expect(file.source == .fitNotes && file.workouts.count == 2)
        #expect(file.workouts[0].exercises[1].sets[0].weight < 23)
        #expect(file.workouts[0].cardio[0] == .init(type: .cycle, name: "Cycling", seconds: 1_200, meters: 5_000))
    }

    @Test func fitbodIsAlwaysInKilograms() throws {
        let file = try read("""
        Date,Exercise,Reps,Weight(kg),Duration(s),Distance(m),Incline,Resistance,isWarmup,Note,multiplier
        2021-12-01 17:00:00 +0000,Barbell Shoulder Press,10,20.0,0.0,0.0,0.0,0.0,true,,1.0
        2021-12-01 17:04:00 +0000,Barbell Shoulder Press,8,40.0,0.0,0.0,0.0,0.0,false,,1.0
        """, unit: .pounds)
        #expect(file.source == .fitbod && file.workouts.count == 1)
        #expect(file.workouts[0].exercises[0].sets.map(\.kind) == [.warmup, .working])
        #expect(file.workouts[0].exercises[0].sets[1].weight == 40)
    }

    @Test func theSameFileGivesTheSameWorkouts() throws {
        #expect(try read(strong).workouts.map(\.id) == read(strong).workouts.map(\.id))
        #expect(Set(try read(strong).workouts.map(\.id)).count == 2)
    }

    @Test func otherFilesAreRefused() {
        #expect(throws: WorkoutLogFile.Failure.unknownFile) { try read("Name,Price\nTea,3") }
        #expect(throws: WorkoutLogFile.Failure.unknownFile) { try read("") }
        #expect(throws: WorkoutLogFile.Failure.noWorkouts) {
            try read("Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps\n")
        }
    }

    @Test func everyNameWeTranslateToIsInTheLibrary() {
        for ours in WorkoutLogNames.names.keys {
            #expect(ExerciseLibrary.template(matching: ours) != nil, "\(ours)")
        }
        // One name must not point at two exercises.
        var seen: [Set<String>: String] = [:]
        for (ours, theirs) in WorkoutLogNames.names {
            for name in theirs {
                let words = WorkoutLogNames.words(name)
                if let other = seen[words] { #expect(other == ours, "\(name): \(other) and \(ours)") }
                seen[words] = ours
            }
        }
    }

    @Test(arguments: [
        ("Bench Press (Barbell)", "Bench Press"), ("Squat (Barbell)", "Back Squat"), ("Deadlift (Barbell)", "Deadlift"),
        ("Overhead Press (Barbell)", "Overhead Press"), ("Lat Pulldown (Cable)", "Lat Pulldown"),
        ("Shrug (Barbell)", "Barbell Shrug"), ("Shrug (Dumbbell)", "Dumbbell Shrug"), ("Pull Up", "Pull-Up"),
        ("Incline Bench Press (Dumbbell)", "Incline Dumbbell Bench Press"), ("Triceps Rope Pushdown", "Triceps Pushdown"),
        ("Flat Barbell Bench Press", "Bench Press"), ("Barbell Squat", "Back Squat"), ("Hip Thrust (Barbell)", "Hip Thrust"),
        ("Reverse Fly (Dumbbell)", "Rear Delt Fly"), ("Bent Over Row (Barbell)", "Barbell Row"),
    ])
    func commonLiftsMeetOurs(theirs: String, ours: String) {
        #expect(WorkoutLogNames.template(for: theirs)?.name == ours)
    }

    @Test func anUnknownExerciseStaysTheirsWithItsEquipment() {
        #expect(WorkoutLogNames.template(for: "Zorblatt Press (Dumbbell)") == nil)
        #expect(WorkoutLogNames.equipment(in: "Zorblatt Press (Dumbbell)") == .dumbbell)
        #expect(WorkoutLogNames.equipment(in: "Zorblatt Press") == nil)
    }
}
