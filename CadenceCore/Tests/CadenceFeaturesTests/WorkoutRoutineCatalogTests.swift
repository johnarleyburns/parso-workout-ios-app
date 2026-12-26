import Foundation
import Testing
@testable import CadenceCore
@testable import CadencePhoneFeatures

@Suite("Workout routine catalog")
struct WorkoutRoutineCatalogTests {
    @Test func routinesAreListedByStyleWithNothingLeftOut() {
        let sections = WorkoutRoutineCatalog.sections
        #expect(sections.map(\.style) == [.powerlifting, .olympic, .calisthenics, .bodybuilding])
        #expect(sections.flatMap { $0.plans.map(\.id) }.sorted()
                == WorkoutRoutineCatalog.all.flatMap { $0.plans.map(\.id) }.sorted())
        #expect(sections[0].plans.contains { $0.id == "preset-531-squat" })
        #expect(sections[2].plans.allSatisfy { $0.id.hasPrefix("preset-cali") })
        #expect(WorkoutRoutineStyle(category: "something new") == .other)
    }

    @Test func everyGroupCarriesAtLeastOneRoutineAndACitation() throws {
        #expect(!WorkoutRoutineCatalog.all.isEmpty)
        for group in WorkoutRoutineCatalog.all {
            #expect(!group.plans.isEmpty, "\(group.info.groupName) has no routines")
            #expect(!group.info.citations.isEmpty,
                    "\(group.info.groupName) must cite the science behind its routine")
            for citation in group.info.citations {
                #expect(CitationRegistry.citation(forId: citation.id) != nil,
                        "\(citation.id) is not in the citation registry")
            }
        }
    }

    @Test func everyBuiltInRoutineBelongsToExactlyOneGroup() {
        let catalogIDs = WorkoutRoutineCatalog.all.flatMap { $0.plans.map(\.id) }
        #expect(catalogIDs.count == Set(catalogIDs).count, "a routine is listed twice")
        #expect(Set(catalogIDs) == Set(StrengthPresets.all.map(\.id)),
                "every built-in routine must be reachable from the routine picker")
    }

    @Test func groupsExposeTheirRoutinesInCatalogOrder() throws {
        let fiveByFive = try #require(WorkoutRoutineCatalog.all.first {
            $0.info.id == "five-by-five"
        })
        #expect(fiveByFive.plans.map(\.id) == ["preset-5x5-1a", "preset-5x5-1b",
                                               "preset-5x5-2a", "preset-5x5-2b"])
    }

    /// free-exercise-db++ is the single source of truth for the routine data.
    @Test func dbppRoutineLibraryDrivesTheCatalog() throws {
        let library = try #require(StrengthRoutineLibrary.library)
        #expect(WorkoutRoutineCatalog.all.count == library.routines.count)
        #expect(StrengthPresets.all.count == library.plans.count)
        #expect(Set(WorkoutRoutineCatalog.all.flatMap { $0.plans.map(\.id) })
                == Set(library.plans.map(\.planId)))
        for group in WorkoutRoutineCatalog.all {
            #expect(!group.info.summary.isEmpty)
            #expect(group.info.evidenceBasis != nil)
        }
        for routine in library.routines {
            for citation in routine.evidence.citations {
                #expect(CitationRegistry.citation(forId: citation.citationId) != nil,
                        "\(citation.citationId) must resolve for CoachSourcesLink")
            }
        }
    }

    @Test func flexiblePlansKeepTheirChooseAtStartFlag() throws {
        let push = try #require(PlanCatalog.plan(forKey: "preset-push"))
        let fiveByFive = try #require(PlanCatalog.plan(forKey: "preset-5x5-1a"))
        let snatch = try #require(PlanCatalog.plan(forKey: "preset-oly-snatch"))
        #expect(push.flexibleScheme)
        #expect(!fiveByFive.flexibleScheme)
        #expect(!snatch.flexibleScheme)
    }

    @Test func percentageLoadsSurviveTheAdapter() throws {
        let squat = try #require(PlanCatalog.plan(forKey: "preset-531-squat"))
        #expect(squat.items.first?.loadPercentage == 0.75)
    }

    @Test func everyFedbppExerciseResolvesToALocalMovement() throws {
        let library = try #require(StrengthRoutineLibrary.library)
        let localNames = Set(ExerciseLibrary.starter.map { $0.name.lowercased() })
        for plan in library.plans {
            for session in plan.sessions {
                for exercise in session.exercises {
                    let id = try #require(exercise.exerciseId)
                    let name = try #require(StrengthRoutineLibrary.movementName(for: id),
                                            "\(id) has no local movement")
                    #expect(localNames.contains(name.lowercased()),
                            "\(id) resolved to '\(name)', which is not in ExerciseLibrary")
                }
            }
        }
    }

    @Test func gvtStaysOutOfThePicker() {
        // DB++ intentionally excludes GVT: the cited trial found no advantage
        // over 5x10. It must not reappear as a recommended routine.
        #expect(!WorkoutRoutineCatalog.all.contains {
            $0.info.groupName.localizedCaseInsensitiveContains("German Volume")
        })
    }

    /// HARD RULE: citations use the shared, tappable citation components.
    @Test func routineSurfacesUseSharedCitationLinks() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sheet = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Library/RoutineInfoSheet.swift"), encoding: .utf8)
        #expect(sheet.contains("CitationLink(citation:"))
        #expect(!sheet.contains("Link(destination:"))
        let detail = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Library/RoutineDetailView.swift"), encoding: .utf8)
        #expect(detail.contains("CoachSourcesLink(citationIds:"))
        let picker = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/WorkoutRoutinePicker.swift"), encoding: .utf8)
        #expect(picker.contains("CoachSourcesLink(citationIds:"))
        #expect(picker.contains("RoutineInfoSheet(info:"))
    }
}
