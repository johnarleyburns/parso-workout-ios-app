import Testing
import CadencePhoneFeatures

struct ProgressMuscleCoverageModeTests {
    @Test func thisWeekHasOnlyMapAndList() {
        #expect(ProgressMuscleCoverageMode.allCases == [.map, .list])
        #expect(ProgressMuscleCoverageMode.map.displayName == "Map")
        #expect(ProgressMuscleCoverageMode.list.displayName == "List")
    }
}
