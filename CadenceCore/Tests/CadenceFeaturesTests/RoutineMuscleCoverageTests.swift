import Foundation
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
    @Test func resolvedCoveragePlanOrdersMasksAndPrimaryWinsOverlap() {
        let plan = MuscleCoveragePlan(direct: [.lats, .biceps],
                                      indirect: [.biceps, .middleBack])
        let expectedDirect = MuscleGroup.canonicalOrder.filter { [.lats, .biceps].contains($0) }
        #expect(plan.hasCoverage)
        #expect(plan.directGroups == expectedDirect)
        #expect(Set(plan.directGroups) == [.lats, .biceps])
        #expect(plan.supportingGroups == [.middleBack])
        #expect(plan.front.directMasks.map(\.assetName)
                == expectedDirect.map { MuscleMapLayout.maskAssetName(for: $0, panel: .front) })
        #expect(plan.back.supportingMasks.map(\.assetName)
                == ["MuscleMask-back-middle_back"])
        #expect(plan.front.nonTrainingAssetName == "MuscleMask-front-nonTraining")
        #expect(plan.back.nonTrainingAssetName == "MuscleMask-back-nonTraining")
        #expect(!plan.back.directMasks.contains(where: { $0.group == .middleBack }))
        #expect(!plan.back.supportingMasks.contains(where: { $0.group == .biceps }))
        let empty = MuscleCoveragePlan(direct: [], indirect: [])
        #expect(!empty.hasCoverage)
        #expect(empty.front.directMasks.isEmpty)
    }

    @Test func coverageDiagramReadsCachedResolvedPlanInsteadOfFilteringInBody() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Shared/MuscleCoverageDiagram.swift"), encoding: .utf8)
        #expect(source.contains("@MainActor\nfinal class MuscleCoveragePlanCache"))
        #expect(source.contains("MuscleCoveragePlanCache.shared.plan(direct: direct, indirect: indirect)"))
        #expect(source.contains("ForEach(plan.directMasks)"))
        #expect(source.contains("ForEach(plan.supportingMasks)"))
        #expect(!source.contains("MuscleGroup.canonicalOrder.filter"))
        #expect(!source.contains("MuscleMapLayout.maskAssetName(for:"))
    }
}
