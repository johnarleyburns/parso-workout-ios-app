import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct IphoneV2ActiveToolsTests {
    private let p64Pairs = [
        PlatePairInventory(weight: 45, count: 1),
        PlatePairInventory(weight: 25, count: 1),
        PlatePairInventory(weight: 10, count: 1),
        PlatePairInventory(weight: 5, count: 1),
        PlatePairInventory(weight: Decimal(string: "2.5")!, count: 1)
    ]

    @Test func plateMathFixtures() {
        let exact = PlateLoadSolver.solve(targetTotal: 185, barWeight: 45, pairs: p64Pairs)
        #expect(exact.selectedOption?.perSidePlates == [45, 25])
        #expect(exact.selectedOption?.plateTotal == 140)
        #expect(exact.selectedOption?.effectiveTotal == 185)

        let miss = PlateLoadSolver.solve(targetTotal: 188, barWeight: 45, pairs: p64Pairs)
        guard case .approximate(let lower, let upper) = miss else {
            Issue.record("188 lb should not be exact")
            return
        }
        #expect(lower?.effectiveTotal == 185)
        #expect(upper?.effectiveTotal == 190)
        #expect(upper?.perSidePlates == [45, 25, Decimal(string: "2.5")!])
        #expect(PlateLoadSolver.option(targetTotal: 188, barWeight: 45,
                                       pairs: p64Pairs, plateTotal: 145) == upper)

        let kgPairs = [PlatePairInventory(weight: 20, count: 2)]
        let kg = PlateLoadSolver.solve(targetTotal: 100, barWeight: 20, pairs: kgPairs)
        #expect(kg.selectedOption?.perSidePlates == [20, 20])
        #expect(kg.selectedOption?.plateTotal == 80)
        #expect(kg.selectedOption?.effectiveTotal == 100)

        let barOnly = PlateLoadSolver.solve(targetTotal: 45, barWeight: 45, pairs: p64Pairs)
        #expect(barOnly.selectedOption?.perSidePlates == [])
        #expect(barOnly.selectedOption?.plateTotal == 0)
        #expect(barOnly.selectedOption?.effectiveTotal == 45)

        let belowBar = PlateLoadSolver.solve(targetTotal: 40, barWeight: 45, pairs: p64Pairs)
        #expect(belowBar == .invalid(.barExceedsTarget))

        let alex = PlateLoadSolver.solve(
            targetTotal: 115, barWeight: 45,
            pairs: [PlatePairInventory(weight: 25, count: 1),
                    PlatePairInventory(weight: 10, count: 1),
                    PlatePairInventory(weight: 5, count: 1),
                    PlatePairInventory(weight: Decimal(string: "2.5")!, count: 1)])
        #expect(alex.selectedOption?.perSidePlates == [25, 10])
        let me = PlateLoadSolver.solve(
            targetTotal: 185, barWeight: 45,
            pairs: [PlatePairInventory(weight: 45, count: 1),
                    PlatePairInventory(weight: 25, count: 1)])
        #expect(me.selectedOption?.perSidePlates == [45, 25])
    }

    @Test func plateMathUsesBoundedSubsetSumAndNonGreedyChoiceAndTieBreak() {
        let pairs = [
            PlatePairInventory(weight: 30, count: 1),
            PlatePairInventory(weight: 20, count: 2)
        ]
        let target40 = PlateLoadSolver.solve(targetTotal: 100, barWeight: 20, pairs: pairs)
        #expect(target40.selectedOption?.perSidePlates == [20, 20])

        // Same count tie: [25, 5] beats [15, 15] lexicographically by descending list.
        let tiePairs = [
            PlatePairInventory(weight: 25, count: 1),
            PlatePairInventory(weight: 15, count: 2),
            PlatePairInventory(weight: 5, count: 1)
        ]
        let tie = PlateLoadSolver.solve(targetTotal: 60, barWeight: 0, pairs: tiePairs)
        #expect(tie.selectedOption?.perSidePlates == [25, 5])

        // Bounded inventory prevents reusing a pair more times than available.
        let bounded = PlateLoadSolver.solve(
            targetTotal: 95, barWeight: 5,
            pairs: [PlatePairInventory(weight: 45, count: 1),
                    PlatePairInventory(weight: 25, count: 0)])
        #expect(bounded.selectedOption?.perSidePlates == [45])
        let bounded2 = PlateLoadSolver.solve(
            targetTotal: 185, barWeight: 5,
            pairs: [PlatePairInventory(weight: 45, count: 1)])
        #expect(bounded2.selectedOption == nil)
        if case .approximate(let lower, let upper) = bounded2 {
            #expect(lower?.effectiveTotal == 95)
            #expect(upper == nil)
        } else {
            Issue.record("A single pair cannot reach 185 lb")
        }
    }

    @Test func movementReplacementKeepsCommittedSetsAndComputesPerLifterRemaining() {
        let slotID = UUID(), newID = UUID()
        let alex = UUID()
        let committed = [UUID(), UUID()]
        let proposed = SessionMovementReplacement.propose(
            slotID: slotID,
            originalName: "Bench Press",
            originalCommittedSetIDs: committed,
            replacementMovementID: newID,
            replacementName: "Incline Press",
            lifterPending: SessionMovementReplacement.pendingAfterSwap(
                lifters: [nil, alex],
                planned: [nil: 3, alex: 3],
                committed: [nil: 1, alex: 2],
                replacementTargets: [nil: 8...10, alex: 8...10]))
        guard case .insertAfter(let retainedSlot, let movementID, let name, let retainedIDs) = proposed.placement else {
            Issue.record("Saved sets must retain the original movement and insert the replacement after it")
            return
        }
        #expect(retainedSlot == slotID)
        #expect(movementID == newID)
        #expect(name == "Incline Press")
        #expect(retainedIDs == committed)
        #expect(proposed.pendingPrescriptions.first { $0.performerID == nil }?.pendingSets == 2)
        #expect(proposed.pendingPrescriptions.first { $0.performerID == alex }?.pendingSets == 1)
        #expect(proposed.totalPlannedWork == 3)

        let clean = SessionMovementReplacement.propose(
            slotID: slotID, originalName: "Bench Press", originalCommittedSetIDs: [],
            replacementMovementID: newID, replacementName: "Incline Press", lifterPending: [])
        if case .replaceInPlace = clean.placement { } else {
            Issue.record("Zero saved sets should replace in place")
        }
    }

    @Test func turnPlanStandingAlexFirstWrapsWithOneRest() {
        let alex = SessionTurnOwner.partner(UUID())
        var plan = SessionTurnPlan(rosterOrder: [alex, .me])
        #expect(plan.activeTurn == alex)
        let a1 = plan.commitWorkingSet(by: alex)
        #expect(!a1.restDue && a1.next == .me)
        let m1 = plan.commitWorkingSet(by: .me)
        #expect(m1.restDue && m1.next == alex && m1.completedRound == 1 && m1.startedRound == 2)
        let a2 = plan.commitWorkingSet(by: alex)
        #expect(!a2.restDue && a2.next == .me)
    }

    @Test func switchOnceConsumesAfterWorkingSetOnly() {
        let alex = SessionTurnOwner.partner(UUID())
        var plan = SessionTurnPlan(rosterOrder: [.me, alex])
        _ = plan.commitWorkingSet(by: .me)
        let round1 = plan.commitWorkingSet(by: alex)
        #expect(round1.restDue)
        #expect(plan.activeTurn == .me)
        let switched = plan.switchOnce(to: alex)
        #expect(switched)
        #expect(plan.activeTurn == alex)
        let failed = plan.commitWorkingSet(by: alex, succeeded: false)
        #expect(!failed.accepted)
        #expect(plan.activeTurn == alex)
        #expect(plan.oneTimeOverride == alex)
        let a2 = plan.commitWorkingSet(by: alex)
        #expect(a2.consumedOverride)
        #expect(!a2.restDue && a2.next == .me)
        #expect(plan.oneTimeOverride == nil)
        let m2 = plan.commitWorkingSet(by: .me)
        #expect(m2.restDue && m2.startedRound == 3)
        #expect(plan.activeTurn == .me, "Normal order returns after the one-time switch")
    }

    @Test func permanentOrderChangeStartsAtNextBoundaryAndKeepsCurrentRound() {
        let alex = SessionTurnOwner.partner(UUID())
        var plan = SessionTurnPlan(rosterOrder: [.me, alex])
        _ = plan.commitWorkingSet(by: .me)
        let r1 = plan.commitWorkingSet(by: alex)
        #expect(r1.restDue)
        let m2 = plan.commitWorkingSet(by: .me)
        #expect(!m2.restDue && m2.next == alex)
        // Change future rounds after Me 2 while Alex 2 still belongs to round 2.
        let startingRound = plan.stageOrder([alex, .me])
        #expect(startingRound == 3)
        #expect(plan.activeTurn == alex)
        let a2 = plan.commitWorkingSet(by: alex)
        #expect(a2.restDue && a2.startedRound == 3)
        #expect(plan.activeTurn == alex)
        let a3 = plan.commitWorkingSet(by: alex)
        #expect(a3.next == .me)
    }

    @Test func switchBeforeFirstSetAndThreePeopleSkipFinished() {
        let alex = SessionTurnOwner.partner(UUID())
        let sam = SessionTurnOwner.partner(UUID())
        var plan = SessionTurnPlan(rosterOrder: [.me, alex, sam])
        let staged = plan.stageOrder([alex, .me, sam])
        #expect(staged == 1)
        #expect(plan.activeTurn == alex)
        _ = plan.commitWorkingSet(by: alex)
        _ = plan.commitWorkingSet(by: .me)
        _ = plan.commitWorkingSet(by: sam)
        #expect(plan.roundOrdinal == 2)
        #expect(plan.activeTurn == alex)
        // Three-person queue never triggers rest inside a round.
        let againA = plan.commitWorkingSet(by: alex)
        #expect(!againA.restDue && againA.next == .me)
        // Warm-up/failed duplicate does not advance.
        let duplicate = plan.commitWorkingSet(by: alex)
        #expect(!duplicate.accepted)
        #expect(plan.activeTurn == .me)
        plan.removeFromFuture(alex)
        #expect(!plan.rosterOrder.contains(alex))
        #expect(plan.pendingOrder == [.me, sam])
        _ = plan.commitWorkingSet(by: .me)
        let samWrap = plan.commitWorkingSet(by: sam)
        #expect(samWrap.restDue && samWrap.next == .me)
    }

    @Test func turnPlanPersistsStagedOrderAndOverride() {
        let alex = SessionTurnOwner.partner(UUID())
        var plan = SessionTurnPlan(rosterOrder: [.me, alex])
        _ = plan.commitWorkingSet(by: .me)
        _ = plan.stageOrder([alex, .me])
        _ = plan.switchOnce(to: alex)
        let data = plan.encode()
        let restored = data.flatMap(SessionTurnPlan.decode)
        #expect(restored == plan)
        #expect(restored?.oneTimeOverride == alex)
        #expect(restored?.pendingOrder == [alex, .me])
    }

    @Test func activeStrengthRouteCoversAllSheetCases() {
        let routes: [ActiveStrengthRoute] = [
            .add, .suggestion, .exerciseActions, .swap, .info,
            .plateMath, .equipment, .addPartner, .roster, .chooseTurn
        ]
        #expect(Set(routes.map(\.rawValue)).count == 10)
        #expect(ActiveStrengthRoute.add.sheetIdentity == "activeStrength.add")
    }

    @Test func touchedViewsRouteThroughSingleSheetAndPlateInventoryPersistence() throws {
        let solver = try source("CadenceCore/Sources/CadenceWorkoutFeatures/PlateLoadSolver.swift")
        #expect(solver.contains("PlateLoadOutcome"))
        #expect(solver.contains("isBetter("))
        let defaults = UserDefaults(suiteName: "plate-inventory-tests")!
        defaults.removePersistentDomain(forName: "plate-inventory-tests")
        let store = PlateInventoryStore(defaults: defaults)
        let inventory = PlateInventory(
            profileID: "barbell", unit: .pounds,
            pairs: [PlatePairInventory(weight: 45, count: 1)], confirmed: true)
        store.save(inventory)
        #expect(store.load(profileID: "barbell", unit: .pounds) == inventory)
        #expect(store.load(profileID: "barbell", unit: .kilograms) == nil)
        #expect(PlateInventory.example(profileID: "barbell", unit: .kilograms).confirmed == false)
    }

    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }
}
