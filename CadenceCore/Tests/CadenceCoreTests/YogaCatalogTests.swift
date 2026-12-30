import Foundation
import Testing
@testable import CadenceCore

struct YogaCatalogTests {
    private let fixture = """
    {
      "metadata": {
        "schemaVersion": "0.1.0",
        "releaseStatus": "preview",
        "localization": {
          "defaultLocale": "en",
          "supportedLocales": ["en", "es", "zh-Hans", "pt-BR"]
        }
      },
      "muscleOntology": [],
      "movementPatterns": [],
      "evidence": {
        "references": {
          "testSafety": {
            "title": "Safety review",
            "authors": "Test A",
            "year": 2024,
            "type": "systematic_review",
            "url": "https://example.com/safety"
          }
        }
      },
      "poses": {
        "test-pose": {
          "poseId": "test-pose",
          "source": {
            "name": "Test Pose",
            "sanskrit": "Testasana",
            "category": "standing",
            "description": "Stand tall.",
            "breathCue": "Breathe.",
            "alignmentCues": ["Stack the ribs"],
            "modifications": ["Use a wall"],
            "avoidIf": ["Pain"],
            "defaultHoldSec": 30
          },
          "annotation": {},
          "classification": {},
          "media": {"primaryMediaId": "media-test", "mediaIds": ["media-test"], "status": "approved"},
          "localizedNames": {
            "es": {"preferred": "Postura", "aliases": ["Prueba"]}
          },
          "localizedInstructions": {
            "es": {"description": "Mantente de pie.", "alignmentCues": ["Alinea las costillas"]}
          }
        },
        "test-pose-2": {
          "poseId": "test-pose-2",
          "source": {
            "name": "Second Pose",
            "sanskrit": "Dvithiyasana",
            "category": "seated",
            "description": "Sit tall.",
            "breathCue": "Exhale.",
            "alignmentCues": [],
            "modifications": [],
            "avoidIf": [],
            "defaultHoldSec": 30
          },
          "annotation": {},
          "classification": {},
          "media": {"status": "no-media"},
          "localizedNames": {},
          "localizedInstructions": {}
        }
      },
      "flows": {},
      "routines": {
        "test-routine": {
          "routineId": "test-routine",
          "title": "Test Routine",
          "minutes": 1,
          "level": "beginner",
          "intent": ["mobility"],
          "provenance": {
            "source": "Original composition",
            "sourceRefs": ["fydb:test"],
            "license": "CC-BY-4.0",
            "changes": "Test pacing.",
            "isExactPublishedSequence": false
          },
          "evidence": {
            "level": "none",
            "scienceCitationIDs": [],
            "safetyCitationIDs": ["testSafety"],
            "note": "No direct studies of this test sequence."
          },
          "steps": [
            {"section": "Practice", "poseId": "test-pose", "holdSec": 30, "side": "none", "rounds": 1},
            {"section": "Practice", "poseId": "test-pose-2", "holdSec": 30, "side": "none", "rounds": 1}
          ],
          "localizedRoutines": {
            "es": {"title": "Rutina", "summary": "Resumen"}
          },
          "media": {"primaryMediaId": "media-routine-test"}
        }
      },
      "media": {
        "media-routine-test": {
          "mediaId": "media-routine-test",
          "routineId": "test-routine",
          "file": "thumbs/test-routine.jpg",
          "author": "Routine Tester",
          "license": "CC-BY-4.0",
          "licenseUrl": "https://creativecommons.org/licenses/by/4.0/",
          "filePageUrl": "https://commons.wikimedia.org/wiki/File:TestRoutine.jpg",
          "attributionText": "Test routine image"
        },
        "media-test": {
          "mediaId": "media-test",
          "poseId": "test-pose",
          "file": "thumbs/test-pose.jpg",
          "author": "Tester",
          "license": "CC-BY-4.0",
          "licenseUrl": "https://creativecommons.org/licenses/by/4.0/",
          "filePageUrl": "https://commons.wikimedia.org/wiki/File:Test.jpg",
          "attributionText": "Test image"
        }
      },
      "translations": {}
    }
    """

    private func catalog() throws -> YogaCatalog {
        try YogaCatalogLoader.load(data: Data(fixture.utf8))
    }

    @Test func mapsPoseMediaAndLocalization() throws {
        let catalog = try catalog()
        #expect(catalog.poses.count == 2)
        let pose = try #require(catalog.pose("test-pose"))
        #expect(pose.englishName == "Test Pose")
        #expect(pose.sanskritName == "Testasana")
        #expect(pose.defaultHoldSeconds == 30)
        #expect(pose.media?.license == "CC-BY-4.0")
        #expect(pose.media?.file == "thumbs/test-pose.jpg")
        #expect(pose.text(for: "es").name == "Postura")
        #expect(pose.text(for: "es").instructions == "Mantente de pie.")
        #expect(pose.text(for: "en-GB").name == "Test Pose")
        #expect(pose.text(for: "ja").name == "Test Pose")
    }

    @Test func mapsRoutineStepsAndEvidence() throws {
        let catalog = try catalog()
        let routine = try #require(catalog.routine("test-routine"))
        #expect(routine.steps.count == 2)
        #expect(routine.steps.map(\.poseID) == ["test-pose", "test-pose-2"])
        #expect(routine.totalHoldSeconds == 60)
        #expect(routine.title(for: "es") == "Rutina")
        #expect(routine.summary(for: "es") == "Resumen")
        #expect(routine.safety.map(\.id) == ["testSafety"])
        #expect(routine.science.isEmpty)
        #expect(!routine.provenance.isExactPublishedSequence)
        #expect(routine.media?.mediaID == "media-routine-test")
        #expect(routine.media?.attribution == "Test routine image")
    }

    @Test func planAndRunnerCountDownAndFinish() throws {
        let catalog = try catalog()
        let routine = try #require(catalog.routine("test-routine"))
        let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: "en")
        #expect(plan.steps.count == 2)
        #expect(plan.plannedDurationSeconds == 60)
        #expect(plan.media?.mediaID == "media-routine-test")
        #expect(plan.coverMedia?.mediaID == "media-routine-test")

        var runner = YogaRoutineRunner(plan: plan)
        #expect(runner.currentStep?.pose.id == "test-pose")
        #expect(runner.remainingSeconds == 30)

        for _ in 0..<29 { runner.tick() }
        #expect(runner.remainingSeconds == 1)
        #expect(runner.stepIndex == 0)

        runner.tick()
        #expect(runner.stepIndex == 1)
        #expect(runner.currentStep?.pose.id == "test-pose-2")
        #expect(runner.remainingSeconds == 30)
        #expect(runner.completedSteps == 1)

        for _ in 0..<30 { runner.tick() }
        #expect(runner.isFinished)
        #expect(runner.currentStep == nil)
        #expect(runner.progress == 1)
    }

    @Test func wallClockTickConsumesGapsAndStopsAtFinish() throws {
        let catalog = try catalog()
        let routine = try #require(catalog.routine("test-routine"))
        let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: "en")
        var runner = YogaRoutineRunner(plan: plan)

        runner.tick(by: 45)
        #expect(runner.stepIndex == 1)
        #expect(runner.remainingSeconds == 15)

        runner.tick(by: 120)
        #expect(runner.isFinished)
        #expect(runner.remainingSeconds == 0)
        #expect(runner.progress == 1)
    }

    @Test func pauseStopsCountdownAndBackRestoresStep() throws {
        let catalog = try catalog()
        let routine = try #require(catalog.routine("test-routine"))
        let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: "en")
        var runner = YogaRoutineRunner(plan: plan)

        runner.togglePause()
        for _ in 0..<10 { runner.tick() }
        #expect(runner.remainingSeconds == 30)
        #expect(runner.isPaused)
        runner.togglePause()

        for _ in 0..<30 { runner.tick() }
        #expect(runner.stepIndex == 1)
        runner.goBack()
        #expect(runner.stepIndex == 0)
        #expect(runner.remainingSeconds == 30)
    }

    @Test func localeResolutionFallsBackToBaseThenEnglish() {
        let available: Set<String> = ["en", "es", "zh-Hans", "pt-BR"]
        #expect(YogaLocale.resolve("en-GB", available: available) == "en")
        #expect(YogaLocale.resolve("es-MX", available: available) == "es")
        #expect(YogaLocale.resolve("zh-Hans-CN", available: available) == "zh-Hans")
        #expect(YogaLocale.resolve("pt-BR", available: available) == "pt-BR")
        #expect(YogaLocale.resolve("pt_BR", available: available) == "pt-BR")
        #expect(YogaLocale.resolve("en_US", available: available) == "en")
        #expect(YogaLocale.resolve("ja", available: available) == "en")
    }

    @Test func everyBundledRoutineCarriesItsOwnPractitionerMedia() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        #expect(catalog.routines.count == 8)
        for routine in catalog.routines {
            let media = try #require(routine.media, "\(routine.id) is missing routine media")
            #expect(!media.file.isEmpty, "\(routine.id)")
            #expect(!media.attribution.isEmpty, "\(routine.id)")
            #expect(!media.author.isEmpty, "\(routine.id)")
            #expect(!media.license.isEmpty, "\(routine.id)")
            let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: "en")
            #expect(plan.coverMedia?.mediaID == media.mediaID, "\(routine.id)")
        }
    }

    /// 2026-12-29: Apple rejected build 1388 because the Watch app was over 75 MB.
    /// The database carried every pose translation twice; the app reads the one
    /// kept with the pose.
    @Test func bundledDatabaseCarriesEachTranslationOnce() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/CadenceCore/Resources/free-yoga-db-plusplus.json")
        let data = try Data(contentsOf: file)
        #expect(data.count < 9_000_000)
        let document = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let translations = try #require(document["translations"] as? [String: Any])
        #expect(translations["catalogs"] == nil)
        #expect(translations["instructionCatalogs"] == nil)
        let poses = try #require(document["poses"] as? [String: [String: Any]])
        #expect(poses.count == 340)
        for (id, pose) in poses {
            for field in ["localizedNames", "localizedInstructions"] {
                let own = try #require(pose[field] as? [String: Any])
                #expect(own.count >= 14, "\(id) \(field)")
            }
        }
    }
}
