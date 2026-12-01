#if canImport(SwiftData)
import Testing
import Foundation
import CadenceCore
import CadenceWorkoutFeatures

struct EquipmentRestrictionsTests {
    @Test func catalogExposesEveryDBPPItemWithLabels() {
        #expect(EquipmentCatalog.items.count == 70)
        #expect(EquipmentCatalog.allIDs.contains("pull_up_bar"))
        #expect(EquipmentCatalog.allIDs.contains("adjustable_bench"))
        #expect(EquipmentCatalog.label(for: "pull_up_bar",
                                       locale: Locale(identifier: "es")) == "Barra de dominadas")
        #expect(EquipmentCatalog.label(for: "dumbbell",
                                       locale: Locale(identifier: "ja")) == "ダンベル")
    }

    @Test func aliasesNormalizeDocumentedSpellings() {
        #expect(EquipmentCatalog.canonical("pullup bar") == "pull_up_bar")
        #expect(EquipmentCatalog.canonical("pull-up bar") == "pull_up_bar")
        #expect(EquipmentCatalog.canonical("PULL UP BAR") == "pull_up_bar")
        #expect(EquipmentCatalog.canonical("dumbbells") == "dumbbell")
    }

    @Test func capabilityImplicationsAreOneWay() {
        #expect(EquipmentCatalog.allows(requiredSetup: ["bench"], allowed: ["adjustable_bench"]))
        #expect(!EquipmentCatalog.allows(requiredSetup: ["adjustable_bench"], allowed: ["bench"]))
        #expect(EquipmentCatalog.allows(requiredSetup: ["squat_rack"], allowed: ["power_rack"]))
        #expect(!EquipmentCatalog.allows(requiredSetup: ["power_rack"], allowed: ["squat_rack"]))
        #expect(EquipmentCatalog.allows(requiredSetup: ["pull_up_bar", "dip_station"],
                                        allowed: ["pull_up_dip_station"]))
    }

    @Test func policyDefaultsToEverythingAndResetRestoresIt() {
        var policy = EquipmentRestrictionPolicy()
        #expect(policy.allowedIDs == EquipmentCatalog.allIDs)
        policy.setAllowed("barbell", false)
        #expect(!policy.allows(["barbell"]))
        #expect(policy.allows([]))
        policy.reset()
        #expect(policy.excludedIDs.isEmpty)
        #expect(policy.allowedIDs == EquipmentCatalog.allIDs)
    }

    @Test func suggestionInputDropsCandidatesMissingSelectedEquipment() {
        let bench = SuggestedExerciseCandidate(
            id: "bench", name: "Barbell Bench Press", mechanics: .compound,
            primaryMuscles: ["chest"], equipment: .barbell,
            requiredSetup: ["barbell", "bench", "squat_rack"], volumeEligible: true)
        let dumbbell = SuggestedExerciseCandidate(
            id: "dumbbell", name: "Dumbbell Bench Press", mechanics: .compound,
            primaryMuscles: ["chest"], equipment: .dumbbell,
            requiredSetup: ["dumbbell", "bench"], volumeEligible: true)
        let pushup = SuggestedExerciseCandidate(
            id: "pushup", name: "Push-Up", mechanics: .compound,
            primaryMuscles: ["chest"], equipment: .bodyweight,
            requiredSetup: [], volumeEligible: true)
        let input = SuggestedWorkoutInput(
            completedSetsByMuscle: [:],
            candidates: [bench, dumbbell, pushup],
            preferredSetsPerExercise: 3,
            trainingGoal: .hypertrophy,
            allowedEquipmentIDs: ["dumbbell", "bench"])
        let ids = Set(input.restrictedCandidates.map(\.id))
        #expect(ids == Set(["dumbbell", "pushup"]))
    }

    @Test func catalogSnapshotFiltersFindEntries() {
        let barbell = ExerciseCatalogEntry(
            id: UUID(), name: "Barbell Bench Press",
            requiredSetup: ["barbell", "bench", "squat_rack"])
        let bodyweight = ExerciseCatalogEntry(
            id: UUID(), name: "Push-Up", requiredSetup: [])
        let snapshot = ExerciseCatalogSnapshot(entries: [barbell, bodyweight], recent: [])
        let filtered = snapshot.filtering(allowedEquipmentIDs: ["dumbbell", "bench"])
        #expect(filtered.entries.map(\.name) == ["Push-Up"])
    }

    @Test func instructionsUseEveryDBPPLocale() {
        let english = ExerciseInstructionsLocalizer.shared.instructions(
            for: "Pullups", sourceExerciseID: "Pullups", locale: Locale(identifier: "en"))
        #expect(!english.isEmpty)
        for identifier in ["es", "de", "zh-Hans", "zh-Hant", "pt-BR", "fr", "ja",
                           "ko", "hi", "ar", "he", "ru", "nl", "it"] {
            let localized = ExerciseInstructionsLocalizer.shared.instructions(
                for: "Pullups", sourceExerciseID: "Pullups",
                locale: Locale(identifier: identifier))
            #expect(localized.count == english.count, "\(identifier)")
            #expect(localized.allSatisfy { !$0.isEmpty }, "\(identifier)")
        }
        let spanish = ExerciseInstructionsLocalizer.shared.instructions(
            for: "Pullups", sourceExerciseID: "Pullups", locale: Locale(identifier: "es"))
        #expect(spanish.joined(separator: " ").lowercased().contains("barra"))
    }

    @Test func exerciseNamesUseTheSameLocalizedCatalog() {
        #expect(ExerciseNameLocalizer.shared.localizedName(
            for: "Pullups", locale: Locale(identifier: "es")).lowercased().contains("dominada"))
        #expect(!ExerciseNameLocalizer.shared.localizedName(
            for: "Pullups", locale: Locale(identifier: "ja")).isEmpty)
    }
}
#endif
