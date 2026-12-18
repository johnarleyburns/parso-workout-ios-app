#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Partner rotation order on the Watch: the user can reorder partners and put
/// a partner first instead of the device owner.
struct WatchPartnerRotationTests {
    private func makeModel(_ context: ModelContext, partners: [String] = ["Alex", "Sam"]) -> WatchStrengthFlowModel {
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                           cooldownDefault: 5, restDefault: 30)
        model.start(title: "Lift", plannedExerciseNames: ["Bench Press"],
                    repLadder: [8, 8, 8], initialPartnerNames: partners, createSession: true)
        return model
    }

    @Test func defaultRotationStartsWithOwnerThenPartners() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let model = makeModel(context)
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Me", "Alex", "Sam"])
        #expect(model.performerOptionsInRotationOrder.map(\.index) == [0, 1, 2])
        #expect(model.currentPerformerIsOwner)
        #expect(model.nextPerformerIndex(after: 0) == 1)
        #expect(model.nextPerformerIndex(after: 1) == 2)
        #expect(model.nextPerformerIndex(after: 2) == 0)
    }

    @Test func movingAPartnerToTheFrontMakesThemGoFirst() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let model = makeModel(context)
        #expect(model.movePerformerAtRotationOffset(1, to: 0))
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Alex", "Me", "Sam"])
        #expect(model.currentPerformerName == "Alex")
        #expect(!model.currentPerformerIsOwner)
        #expect(model.nextPerformerIndex(after: 1) == 0)
        #expect(model.nextPerformerIndex(after: 0) == 2)
        #expect(model.nextPerformerIndex(after: 2) == 1)
        #expect(model.movePerformerAtRotationOffset(0, by: 2))
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Me", "Sam", "Alex"])
        #expect(model.currentPerformerName == "Me")
    }

    @Test func startingWithNamedPartnerReordersWithoutChangingIdentity() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let model = makeModel(context)
        #expect(model.startWithPerformer(named: "sam"))
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Sam", "Me", "Alex"])
        #expect(model.performerOptionsInRotationOrder.map(\.index) == [2, 0, 1])
        #expect(model.currentPerformerName == "Sam")
        #expect(model.partners.count == 2)
        #expect(!model.startWithPerformer(named: "Nobody"))
    }

    @Test func addingAndRemovingPartnersKeepsRotationValid() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let model = makeModel(context, partners: ["Alex"])
        model.addPartner(named: "Sam")
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Me", "Alex", "Sam"])
        _ = model.movePerformerAtRotationOffset(1, to: 0)
        model.removePartner(at: 0)
        #expect(model.performerOptionsInRotationOrder.map(\.name) == ["Me", "Sam"])
        #expect(model.currentPerformerName == "Me")
        #expect(model.nextPerformerIndex(after: 0) == 1)
        #expect(model.nextPerformerIndex(after: 1) == 0)
    }

    @Test func previewSetupTracksStartingPartnerAndPartnerOrder() throws {
        let source = WatchLiftLaunch(title: "Lift", exerciseNames: ["Bench Press"], repLadder: [8, 8, 8])
        var setup = WatchStrengthPreviewSetup(launch: source)
        setup.partnerNames = ["Alex", "Sam"]
        setup.startingLifterName = "sam"
        #expect(setup.normalizedStartingLifterName == "Sam")
        setup.reorderPartner("Sam", by: -1)
        #expect(setup.normalizedPartnerNames == ["Sam", "Alex"])
        setup.startingLifterName = "Me"
        #expect(setup.normalizedStartingLifterName == nil)
        setup.startingLifterName = "Gone"
        #expect(setup.normalizedStartingLifterName == nil)
        setup.startingLifterName = "Sam"
        setup.togglePartner("Sam")
        #expect(setup.normalizedStartingLifterName == nil)
    }

    @Test func previewDefaultsResolveStoredStartingLifter() {
        #expect(WatchStrengthPreviewDefaults.startingLifter(stored: "", partnerNames: ["Alex"]) == nil)
        #expect(WatchStrengthPreviewDefaults.startingLifter(stored: "Me", partnerNames: ["Alex"]) == nil)
        #expect(WatchStrengthPreviewDefaults.startingLifter(stored: "alex", partnerNames: ["Alex", "Sam"]) == "Alex")
        #expect(WatchStrengthPreviewDefaults.startingLifter(stored: "Gone", partnerNames: ["Alex"]) == nil)
        #expect(WatchStrengthPreviewDefaults.partnersText([]) == "No partner")
        #expect(WatchStrengthPreviewDefaults.partnersValueText([]) == "None")
        #expect(WatchStrengthPreviewDefaults.partnersValueText(["Alex"]) == "Alex")
    }
}
#endif
