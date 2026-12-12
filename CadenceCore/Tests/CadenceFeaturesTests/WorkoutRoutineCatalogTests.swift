import Foundation
import Testing
@testable import CadenceCore
@testable import CadencePhoneFeatures

@Suite("Workout routine catalog")
struct WorkoutRoutineCatalogTests {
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
            $0.info.groupName == RoutineInfoCatalog.fiveByFive.groupName
        })
        #expect(fiveByFive.plans.map(\.id) == ["preset-5x5-1a", "preset-5x5-1b",
                                               "preset-5x5-2a", "preset-5x5-2b"])
    }

    @Test func gvtStaysOutOfThePicker() {
        // RoutineInfoCatalog keeps GVT as an advanced, explicitly chosen
        // template with a caveat; it has no built-in plan and must not appear.
        #expect(!WorkoutRoutineCatalog.all.contains {
            $0.info.groupName == RoutineInfoCatalog.gvt.groupName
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
