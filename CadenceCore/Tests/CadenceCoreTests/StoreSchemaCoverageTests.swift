#if canImport(SwiftData)
import Testing
import SwiftData
@testable import CadenceCore

/// The explicit SwiftData schema is the source of truth for the local store.
/// Every @Model must be listed here or its data cannot be persisted.
@MainActor
struct StoreSchemaCoverageTests {
    @Test func everyPersistedModelIsIncludedInTheStoreSchema() {
        let expectedModels: [any PersistentModel.Type] = [
            WorkoutSession.self,
            Exercise.self,
            SetEntry.self,
            SessionTemplate.self,
            TemplateExercise.self,
            CardioWorkout.self,
            ReadinessEntry.self,
            HRSample.self,
            RouteSample.self,
            HRMDevice.self,
            Person.self,
            Assessment.self,
            PersistedPlan.self,
            PersistedPlanHeader.self,
            PersistedPlanWeek.self,
            PersistedPlanDay.self,
            PersistedPlanSession.self,
            PersistedPlanItem.self,
            PersistedPlanSet.self,
            PersistedClientRelationship.self,
            ExerciseSuggestionExclusion.self,
            ScheduledWorkout.self,
            PlanningDraft.self,
            CustomRoutine.self,
            CustomYogaRoutine.self,
            CustomYogaPose.self,
            MindfulnessSession.self
        ]

        // `Schema.entity(for:)` is unavailable on the package's macOS 14
        // deployment target, so the count check keeps this guard runnable in
        // the same host test matrix as the rest of CadenceCore.
        #expect(CadenceStore.schema.entities.count == expectedModels.count)
    }

    @Test func readinessEntryCanBePersistedThroughTheSharedSchema() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let entry = ReadinessEntry(muscleSoreness: 4, fatigueEnergy: 5,
                                   sleepQuality: 3, stressMood: 4)
        context.insert(entry)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<ReadinessEntry>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.muscleSoreness == 4)
        #expect(fetched.first?.fatigueEnergy == 5)
    }

    @Test func everyPersistedModelHasTheExpectedPersistenceAttributes() {
        let expected: [String: Set<String>] = [
            "Assessment": ["date", "exerciseName", "id", "inputAge",
                            "inputDistance", "inputEndingHR", "inputReps", "inputSex",
                            "inputTime", "inputWeight", "kind", "notes", "originDevice",
                            "protocolName", "updatedAt", "value"],
            "CardioWorkout": ["activeEnergy", "avgHeartRate", "customTitle", "deletedAt",
                               "distance", "end", "healthKitWorkoutUUID", "id",
                               "importedWorkoutKindRaw", "intervalDetailData", "isLogged", "laps",
                               "maxHeartRate", "notes", "originDevice", "source", "start",
                               "targetDistance", "targetLaps", "type", "updatedAt",
                               "cardioAlgorithmVersionRaw", "effectiveRestingHR",
                               "effectiveMaximumHR", "heartRateMaximumSourceRaw",
                               "trainingZonePolicyRaw", "intensitySummaryData", "intensityProfileData",
                               "standardMETMinutes", "standardMETValue", "metBasisRaw", "metMethodRaw", "activityDetailData", "trackArchive",
                               "recordOriginRaw", "healthKitProvenanceData"],
            "Exercise": ["annotationConfidence", "category", "createdAt", "customPhotoData1",
                         "customPhotoData2", "defaultBarWeightKg",
                         "directMusclesData", "equipment", "force", "id",
                         "imageName", "indirectMusclesData", "instructionsData", "isCustom",
                         "isFavorite", "isLateral", "level", "loadAccountingMode",
                         "loadAccountingUserOverride", "mechanics", "modalitiesData",
                         "movementPatternIDsData", "muscleGroupsData", "name", "originDevice",
                         "primaryMusclesData", "searchKeywordsData", "secondaryMusclesData",
                         "requiredSetupData", "sourceExerciseID", "sportContextsData", "stabilizerMusclesData",
                         "trainingTypesData", "updatedAt", "volumeEligible"],
            "HRMDevice": ["id", "isDefault", "lastBattery", "lastConnectedAt", "name", "updatedAt"],
            "HRSample": ["bpm", "id", "t"],
            "PersistedClientRelationship": ["createdAt", "displayName", "goalRaw",
                                              "id", "notes", "shareURLString", "shareZoneID",
                                              "statusRaw", "updatedAt"],
            "PersistedPlan": ["deletedAt", "id", "originDevice", "payloadVersion",
                               "planData", "updatedAt"],
            "PersistedPlanDay": ["id", "weekID", "weekdayRaw"],
            "PersistedPlanHeader": ["authoredOnIdiomRaw", "createdAt", "goalRaw",
                                     "horizonData", "id", "notes", "originDevice", "provenanceData",
                                     "rationaleData", "statusRaw", "title", "updatedAt"],
            "PersistedPlanItem": ["id", "kindRaw", "order", "payloadData", "sessionID"],
            "PersistedPlanSession": ["completedAt", "dayID", "estimatedDurationMinutes",
                                      "goalRaw", "id", "note", "painData", "partnersData", "sessionRPE",
                                      "startedAt", "statusRaw", "title"],
            "PersistedPlanSet": ["id", "itemID", "payloadData", "setIndex"],
            "PersistedPlanWeek": ["id", "index", "intendedProgressionRaw", "isDeload",
                                  "planID"],
            "ExerciseSuggestionExclusion": ["createdAt", "exerciseKey", "exerciseNameSnapshot",
                                              "id", "isActive", "originDevice", "reasonRaw", "updatedAt"],
            "ScheduledWorkout": ["createdAt", "deletedAt", "durationMinutes", "id", "occurrenceStatesData",
                                  "originDevice", "payloadData", "payloadVersion", "repeatEndDayKey",
                                  "repeatWeekdaysRaw", "routineIdentifier", "routineKindRaw",
                                  "scheduledDate", "scheduledDayKey", "startedSessionID",
                                  "statusRaw", "timeZoneIdentifier", "title", "updatedAt"],
            "PlanningDraft": ["createdAt", "deletedAt", "id", "originDevice", "payloadData",
                               "payloadVersion", "title", "updatedAt"],
            "CustomRoutine": ["createdAt", "deletedAt", "exerciseCount", "id", "name",
                               "originDevice", "payloadData", "payloadVersion", "updatedAt"],
            "CustomYogaRoutine": ["createdAt", "deletedAt", "id", "name",
                                   "originDevice", "payloadData", "payloadVersion",
                                   "stepCount", "updatedAt"],
            "CustomYogaPose": ["createdAt", "defaultHoldSeconds", "deletedAt", "details",
                                "id", "imageData", "name", "originDevice", "sanskritName",
                                "updatedAt"],
            "MindfulnessSession": ["completedSteps", "endedAt", "id", "isLogged", "kindRaw",
                                   "notes", "plannedDurationSeconds", "practiceSeconds",
                                   "routineID", "routineTitle", "sourceRaw", "start",
                                   "totalSteps", "updatedAt"],
            "Person": ["createdAt", "id", "isMe", "isArchived", "name", "originDevice", "updatedAt"],
            "ReadinessEntry": ["date", "fatigueEnergy", "hasPainOrIllnessConcern", "id",
                                "muscleSoreness", "sleepQuality", "stressMood", "updatedAt"],
            "RouteSample": ["elevation", "id", "lat", "lon", "t"],
            "SessionTemplate": ["createdAt", "id", "name", "originDevice", "updatedAt"],
            "SetEntry": ["barWeightKg", "completedAt", "id", "isWarmup", "kindRaw", "loadAccountingMode",
                          "loadMultiplier", "note", "order", "originDevice", "reps", "rpe", "updatedAt",
                          "usesBodyweight", "weight", "exerciseID", "exerciseKey",
                          "exerciseNameSnapshot", "performerID"],
            "TemplateExercise": ["exerciseName", "id", "order", "targetReps", "targetSets"],
            "WorkoutSession": ["activePartnerIDsData", "completionID","cooldownSeconds", "date", "deletedAt", "endedAt",
                                "enginePlanId", "enginePlanJSON", "engineRevisionId",
                                "healthKitWorkoutUUID", "lastMeaningfulActivityAt", "inactivityAutoEndedAt", "endReasonRaw", "hrAppliedFinalSequence", "hrCompletionPending", "hrBackupData", "hrCoverageData", "hasManualCardioMinutesOverride", "hrSamplesData", "id", "intensitySummaryData", "isLogged", "notes", "originDevice", "planKey",
                                "planSessionID", "plannedExerciseNamesData", "plannedPerformerPrescriptionsData",
                                "plannedPrescriptionsData", "plannedRepLadderData", "prescribedLoadKg",
                                "scheduledWorkoutID", "scheduledOccurrenceDayKey", "setEntryRepOverridesJSON", "templateName", "title", "updatedAt", "warmupSeconds"]
        ]

        let actual = Dictionary(uniqueKeysWithValues: CadenceStore.schema.entities.map {
            ($0.name, Set($0.attributes.map(\.name)))
        })
        #expect(Set(actual.keys) == Set(expected.keys))
        for (model, attributes) in expected {
            #expect(actual[model] == attributes, "persistence attribute contract drifted for \(model)")
        }
    }
}
#endif
