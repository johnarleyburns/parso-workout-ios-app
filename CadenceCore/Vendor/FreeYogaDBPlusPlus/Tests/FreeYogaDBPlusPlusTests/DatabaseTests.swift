import XCTest
@testable import FreeYogaDBPlusPlus

final class DatabaseTests: XCTestCase {
    private static var previewURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // FreeYogaDBPlusPlusTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // FreeYogaDBPlusPlus
            .deletingLastPathComponent() // swift
            .deletingLastPathComponent() // packages
            .deletingLastPathComponent() // repository root
            .appendingPathComponent("generated/free-yoga-db-plusplus.preview.json")
    }

    private static var parityURL: URL {
        previewURL.deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures/parity.json")
    }

    private var db: Database!

    override func setUpWithError() throws {
        db = try Database.load(from: Self.previewURL)
    }

    func testLoadsPreviewDatabase() throws {
        XCTAssertEqual(db.poses.count, 340)
        XCTAssertEqual(db.routines.count, 8)
        XCTAssertEqual(db.flows.count, 3)
        XCTAssertEqual(db.schemaVersion, "0.1.0")
        XCTAssertEqual(db.releaseStatus, "preview")
        XCTAssertEqual(db.licenses.string("database"), "CC-BY-SA-4.0")
        XCTAssertEqual(db.licenses.string("code"), "MIT")
        XCTAssertEqual(db.locales.count, 15)
    }

    func testSemanticValidationIsClean() {
        XCTAssertEqual(db.validate(), [])
    }

    func testRequiredRoutinesHaveExactDurations() throws {
        let expected: [String: Int] = [
            "sunrise-salute": 600,
            "evening-yin": 1800,
            "power-vinyasa": 2700,
            "ashtanga-primary": 5400,
            "hot-26": 5400,
            "restorative-sleep": 2700,
            "spine-breath-reset": 1200,
            "chair-yoga": 1800,
        ]
        XCTAssertEqual(Set(db.routines.keys), Set(expected.keys))
        for (routineId, seconds) in expected {
            let routine = try db.routine(routineId)
            XCTAssertEqual(routine.totalSec, seconds, routineId)
            XCTAssertTrue(routine.durationMatches, routineId)
        }
    }

    func testFlowsResolveAndTotalTheirEstimates() {
        for flow in db.flows.values {
            XCTAssertFalse(flow.steps.isEmpty, flow.flowId)
            XCTAssertTrue(flow.durationMatches, flow.flowId)
        }
    }

    func testExpandsFlowsAndRounds() throws {
        let routine = try db.routine("sunrise-salute")
        let expanded = try routine.expand(in: db)
        XCTAssertEqual(expanded.count, 60)
        XCTAssertEqual(expanded.reduce(0) { $0 + $1.holdSec }, 600)
        XCTAssertTrue(expanded.allSatisfy { $0.flowId != nil })
        XCTAssertEqual(expanded.first?.pose.poseId, "tadasana-namaskar")
        XCTAssertEqual(expanded.last?.pose.poseId, "tadasana-namaskar")
        XCTAssertEqual(expanded.last?.roundIndex, 5)
    }

    func testScalesAshtangaFlowBlocksToRoutineTotal() throws {
        let routine = try db.routine("ashtanga-primary")
        let expanded = try routine.expand(in: db)
        XCTAssertGreaterThan(expanded.count, routine.steps.count)
        XCTAssertEqual(expanded.reduce(0) { $0 + $1.holdSec }, routine.totalSec)
        XCTAssertTrue(expanded.contains { $0.scaled })
    }

    func testLocaleNormalizationAndFallback() {
        XCTAssertEqual(LocaleSupport.normalize("pt_br"), "pt-BR")
        XCTAssertEqual(LocaleSupport.candidates("es-MX"), ["es-MX", "es", "en"])
        XCTAssertEqual(LocaleSupport.candidates("zh-TW"), ["zh-TW", "zh-Hant", "zh", "en"])
        XCTAssertEqual(LocaleSupport.candidates("en-GB"), ["en-GB", "en"])
        XCTAssertEqual(LocaleSupport.candidates("fr_CA"), ["fr-CA", "fr", "en"])
    }

    func testSearchFoldsDiacritics() throws {
        XCTAssertEqual(LocaleSupport.searchable("Virabhadrāsana"), LocaleSupport.searchable("virabhadrasana"))
        let poses = db.searchPoses("warrior", limit: 5)
        XCTAssertFalse(poses.isEmpty)
        XCTAssertTrue(poses.contains { $0.preferredName().lowercased().contains("warrior") })
        XCTAssertFalse(db.searchRoutines("sleep").isEmpty)
    }

    func testMuscleAndPatternFilters() {
        let hamstrings = db.posesForMuscle("hamstrings")
        XCTAssertFalse(hamstrings.isEmpty)
        XCTAssertTrue(hamstrings.allSatisfy { $0.directMuscles.contains("hamstrings") })
        let folds = db.posesForPattern("forward_fold")
        XCTAssertFalse(folds.isEmpty)
        XCTAssertTrue(folds.allSatisfy { $0.movementPatterns.contains("forward_fold") })
    }

    func testFallsBackToEnglishTextForMissingLocale() throws {
        let pose = try db.pose("mountain")
        XCTAssertEqual(pose.preferredName(locale: "xx"), pose.source.string("name"))
        XCTAssertEqual(pose.description(locale: "xx"), pose.source.string("description"))
        XCTAssertEqual(pose.alignmentCues(locale: "xx"), pose.source.strings("alignmentCues"))
        let routine = try db.routine("sunrise-salute")
        XCTAssertEqual(routine.localizedTitle(locale: "xx"), routine.title)
    }

    func testLoadsLocalizations() throws {
        let mountain = try db.pose("mountain")
        XCTAssertEqual(mountain.preferredName(locale: "es"), "Montaña")
        XCTAssertEqual(mountain.preferredName(locale: "es-MX"), "Montaña")
        XCTAssertEqual(mountain.preferredName(locale: "de"), "Berg")
        XCTAssertEqual(mountain.preferredName(locale: "xx"), mountain.source.string("name"))
        XCTAssertTrue(mountain.aliases(locale: "es").contains("Tadasana"))
        let routine = try db.routine("sunrise-salute")
        XCTAssertEqual(routine.localizedTitle(locale: "es"), "Saludo al Sol")
        XCTAssertTrue(routine.localizedSummary(locale: "de").hasPrefix("Zehn Minut"))
        XCTAssertEqual(routine.localizedTitle(locale: "xx"), routine.title)
    }

    func testEvidenceLookupAndRoutineReferences() throws {
        XCTAssertEqual(try db.evidence("mustian2013YogasSleep").int("year"), 2013)
        for routine in db.routines.values {
            for referenceId in routine.evidence.strings("scienceCitationIDs") {
                XCTAssertNotNil(db.evidenceReferences[referenceId], referenceId)
            }
        }
    }

    func testValidationDetectsBrokenReferencesAndDurations() throws {
        var document = db.document
        var routines = document.object("routines")
        var sunrise = routines.object("sunrise-salute")
        var steps = sunrise.array("steps").compactMap { $0 as? [String: Any] }
        var first = steps[0]
        first["flowId"] = "missing-flow"
        steps[0] = first
        sunrise["steps"] = steps
        routines["sunrise-salute"] = sunrise
        document["routines"] = routines
        let broken = try Database(document: document)
        XCTAssertTrue(broken.validate().contains { $0.contains("unknown flowId") })

        var wrong = db.document
        var wrongRoutines = wrong.object("routines")
        var wrongSunrise = wrongRoutines.object("sunrise-salute")
        wrongSunrise["minutes"] = 11
        wrongRoutines["sunrise-salute"] = wrongSunrise
        wrong["routines"] = wrongRoutines
        XCTAssertTrue(try Database(document: wrong).validate().contains { $0.contains("step total") })
    }

    func testMatchesCrossLanguageParityFixture() throws {
        let data = try Data(contentsOf: Self.parityURL)
        let fixture = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let counts = fixture.object("counts")
        XCTAssertEqual(counts.int("poses"), db.poses.count)
        XCTAssertEqual(counts.int("routines"), db.routines.count)
        XCTAssertEqual(counts.int("flows"), db.flows.count)

        for (poseId, value) in fixture.object("poses") {
            let expected = value as! [String: Any]
            let pose = try db.pose(poseId)
            for (locale, name) in expected.object("preferred") {
                XCTAssertEqual(pose.preferredName(locale: locale), name as? String, poseId)
            }
            XCTAssertEqual(pose.movementPatterns, expected.strings("movementPatterns"), poseId)
            XCTAssertEqual(pose.directMuscles, expected.strings("directMuscles"), poseId)
        }

        for (routineId, value) in fixture.object("routines") {
            let expected = value as! [String: Any]
            let routine = try db.routine(routineId)
            XCTAssertEqual(routine.minutes, expected.int("minutes"), routineId)
            XCTAssertEqual(routine.totalSec, expected.int("totalSec"), routineId)
            let expanded = try routine.expand(in: db)
            XCTAssertEqual(expanded.count, expected.int("expandedSteps"), routineId)
            XCTAssertEqual(expanded.reduce(0) { $0 + $1.holdSec }, expected.int("expandedSec"), routineId)
            XCTAssertEqual(expanded.filter { $0.scaled }.count, expected.int("scaledSteps"), routineId)
            for (locale, title) in expected.object("title") {
                XCTAssertEqual(routine.localizedTitle(locale: locale), title as? String, routineId)
            }
        }

        for (locale, chain) in fixture.object("localeChains") {
            XCTAssertEqual(LocaleSupport.candidates(locale), chain as? [String], locale)
        }

        for (referenceId, value) in fixture.object("evidence") {
            let expected = value as! [String: Any]
            let reference = try db.evidence(referenceId)
            XCTAssertEqual(reference.int("year"), expected.int("year"), referenceId)
            XCTAssertEqual(reference.string("type"), expected.string("type"), referenceId)
        }
    }

    func testRejectsUnknownIds() throws {
        XCTAssertThrowsError(try db.pose("not-a-pose"))
        XCTAssertThrowsError(try db.routine("not-a-routine"))
        XCTAssertThrowsError(try db.flow("not-a-flow"))
    }
}
