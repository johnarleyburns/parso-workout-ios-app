import Testing
import CadenceCore
import CadencePhoneFeatures

struct RoutineMuscleCoverageTests {
    @Test func countsEveryPrescribedSetAsDirectOrIndirect() {
        let plan = WorkoutPlan(
            id: "test", name: "Test", source: .user, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Bench Press", targetSets: 3),
                PlanItem(id: 1, movement: "Barbell Row", targetSets: 4)
            ])
        let roles = [
            ExerciseLibrary.lookupKey("Bench Press"): MovementMuscleRoles(
                direct: [.chest, .triceps], indirect: [.shoulders]),
            ExerciseLibrary.lookupKey("Barbell Row"): MovementMuscleRoles(
                direct: [.lats, .middleBack], indirect: [.biceps])
        ]
        let coverage = RoutineMuscleCoverage.make(plan: plan, roles: roles)
        #expect(coverage.totalSets == 7)
        #expect(coverage.directSets[.chest] == 3)
        #expect(coverage.directSets[.lats] == 4)
        #expect(coverage.indirectSets[.shoulders] == 3)
        #expect(coverage.indirectSets[.biceps] == 4)
        #expect(coverage.orderedGroups.contains(.chest))
    }

    @Test func missingSetsStillCountAsOnePrescribedSetAndUnknownMovementsAreIgnored() {
        let plan = WorkoutPlan(
            id: "test", name: "Test", source: .user, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Bench Press"),
                PlanItem(id: 1, movement: "Unknown Movement", targetSets: 5)
            ])
        let coverage = RoutineMuscleCoverage.make(
            plan: plan,
            roles: [ExerciseLibrary.lookupKey("Bench Press"):
                    MovementMuscleRoles(direct: [.chest], indirect: [])])
        #expect(coverage.totalSets == 6)
        #expect(coverage.directSets[.chest] == 1)
    }

    @Test func roleSplitDoesNotDoubleCountAPrimaryMuscleAsIndirect() {
        let roles = MovementMuscleRoles(direct: [.chest], indirect: [.chest, .triceps])
        #expect(roles.direct == [.chest])
        #expect(roles.indirect == [.triceps])
    }
}
