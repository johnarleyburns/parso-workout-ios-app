#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
import CadenceCore

@Suite("Custom exercise authoring")
struct CustomExerciseAuthoringTests {
    private func store() throws -> ModelContext {
        ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
    }

    @Test @MainActor func photosAndMuscleRolesSurviveExportAndMerge() throws {
        let source = try store()
        let created = try WorkoutRepository.createCustomExercise(
            named: "Owner Curl",
            primaryMuscles: ["biceps"],
            secondaryMuscles: ["forearms"],
            instructions: ["Curl slowly"],
            customPhotoData: [Data([1, 2]), Data([3])],
            in: source)
        #expect(created.customPhotoData == [Data([1, 2]), Data([3])])
        #expect(created.directMuscles == [.biceps])
        #expect(created.indirectMuscles == [.forearms])

        let export = try WorkoutRepository.buildExport(source)
        let decoded = try DataExport.decodeAny(DataExport.encodeJSON(export))
        #expect(decoded.exercises.first?.customPhotoData == [Data([1, 2]), Data([3])])

        let destination = try store()
        _ = try WorkoutRepository.merge(decoded, in: destination)
        let restored = try destination.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.name == "Owner Curl" })).first
        #expect(restored?.customPhotoData == [Data([1, 2]), Data([3])])
        #expect(restored?.directMuscles == [.biceps])
        #expect(restored?.indirectMuscles == [.forearms])
        #expect(restored?.instructions == ["Curl slowly"])
    }

    @Test @MainActor func editingReplacesPhotosAndRecomputesRoles() throws {
        let context = try store()
        let exercise = try WorkoutRepository.createCustomExercise(
            named: "Owner Press",
            primaryMuscles: ["chest"],
            secondaryMuscles: ["triceps", "shoulders"],
            customPhotoData: [Data([1]), Data([2])],
            in: context)

        try WorkoutRepository.updateExercise(
            exercise,
            primaryMuscles: ["shoulders"],
            secondaryMuscles: ["triceps", "shoulders"],
            name: "Owner Shoulder Press",
            instructions: ["Press overhead"],
            customPhotoData: [Data([9])],
            in: context)

        #expect(exercise.name == "Owner Shoulder Press")
        #expect(exercise.customPhotoData == [Data([9])])
        #expect(exercise.directMuscles == [.shoulders])
        #expect(exercise.indirectMuscles == [.triceps])
    }

    @Test @MainActor func duplicateAndEmptyNamesAreRejected() throws {
        let context = try store()
        _ = try WorkoutRepository.createCustomExercise(named: "Owner Row", in: context)
        #expect(throws: ExerciseCreationError.nameAlreadyExists) {
            try WorkoutRepository.createCustomExercise(named: " owner row ", in: context)
        }
        #expect(throws: ExerciseCreationError.emptyName) {
            try WorkoutRepository.createCustomExercise(named: "   ", in: context)
        }
        #expect(throws: ExerciseCreationError.nameAlreadyExists) {
            try WorkoutRepository.createCustomExercise(named: "Bench Press", in: context)
        }
    }
}
#endif
