import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressAnalyticsView {
    /// Selected analysis column. The question menu in the navigation toolbar
    /// changes this content once; the summary is never duplicated here.
    @ViewBuilder
    var progressDetailColumn: some View {
        ProgressQuestionContentView(
            selection: questionSelection,
            sessionDates: progressHistory.consistencyDates,
            detailContent: { progressQuestionContent(for: $0) })
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
