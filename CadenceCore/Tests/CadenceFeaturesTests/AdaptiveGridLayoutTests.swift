import Testing
@testable import CadenceFeatures

struct AdaptiveGridLayoutTests {
    @Test func regularWidthExercisesUseTwoColumnsAtReadableSizes() {
        #expect(AdaptiveGridLayout.columnCount(isRegularWidth: true,
                                              isAccessibilitySize: false) == 2)
        #expect(AdaptiveGridLayout.columnCount(isRegularWidth: false,
                                              isAccessibilitySize: false) == 1)
        #expect(AdaptiveGridLayout.columnCount(isRegularWidth: true,
                                              isAccessibilitySize: true) == 1)
    }

    @Test func rowChunksKeepOrderAndPadNothingBeyondTheInput() {
        #expect(AdaptiveGridLayout.rows([1, 2, 3, 4, 5], columns: 2) == [[1, 2], [3, 4], [5]])
        #expect(AdaptiveGridLayout.rows([1, 2, 3], columns: 1) == [[1], [2], [3]])
        #expect(AdaptiveGridLayout.rows([Int](), columns: 2).isEmpty)
    }

    @Test func nonPositiveColumnsFallBackToOne() {
        #expect(AdaptiveGridLayout.rows([1, 2, 3], columns: 0) == [[1], [2], [3]])
    }
}
