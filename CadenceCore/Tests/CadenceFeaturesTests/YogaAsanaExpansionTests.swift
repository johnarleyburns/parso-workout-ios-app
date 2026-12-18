import Testing
@testable import CadencePhoneFeatures

@Suite("Yoga asana expansion")
struct YogaAsanaExpansionTests {
    @Test func toggleOpensAndClosesOnlyTheTappedAsana() {
        var expansion = YogaAsanaExpansion()
        expansion.toggle(2)

        #expect(expansion.isExpanded(2))
        #expect(!expansion.isExpanded(0))
        #expect(!expansion.isExpanded(1))

        expansion.toggle(2)
        #expect(!expansion.isExpanded(2))
        #expect(expansion.expandedStepIDs.isEmpty)
    }

    @Test func expandAllMarksEveryAsana() {
        var expansion = YogaAsanaExpansion()
        let ids = [0, 1, 2, 3]

        expansion.expandAll(ids)

        #expect(expansion.isAllExpanded(ids))
        #expect(expansion.expandedStepIDs == Set(ids))
    }

    @Test func expandAllKeepsAnEarlierSingleExpansion() {
        var expansion = YogaAsanaExpansion()
        expansion.toggle(1)
        expansion.expandAll([0, 1, 2])

        #expect(expansion.expandedStepIDs == [0, 1, 2])
    }

    @Test func collapseAllResetsThePoster() {
        var expansion = YogaAsanaExpansion()
        expansion.expandAll([0, 1, 2])

        expansion.collapseAll()

        #expect(expansion.expandedStepIDs.isEmpty)
        #expect(!expansion.isAllExpanded([0, 1, 2]))
    }

    @Test func collapsingOneAsanaLeavesTheOthersOpen() {
        var expansion = YogaAsanaExpansion()
        expansion.expandAll([0, 1, 2])

        expansion.toggle(1)

        #expect(expansion.isExpanded(0))
        #expect(!expansion.isExpanded(1))
        #expect(expansion.isExpanded(2))
        #expect(!expansion.isAllExpanded([0, 1, 2]))
    }

    @Test func emptyRoutineNeverReadsAsAllExpanded() {
        var expansion = YogaAsanaExpansion()
        expansion.expandAll([])

        #expect(!expansion.isAllExpanded([]))
        #expect(expansion.expandedStepIDs.isEmpty)
    }
}
