import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct ProgressQuestionSummaryView<DetailContent: View>: View {
    @Binding var selection: ProgressQuestionSelection
    let sessionDates: [Date]
    @ViewBuilder let detailContent: (ProgressQuestion) -> DetailContent

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            questionPicker
            if showsFocused { focusedQuestion }
        }
    }

    /// Picker only; the caller owns the content below so the bar keeps one
    /// stable identity (and scroll position) across every question.
    static func pickerOnly(selection: Binding<ProgressQuestionSelection>) -> some View {
        ProgressQuestionSummaryView<EmptyView>(selection: selection, sessionDates: [],
                                               detailContent: { _ in EmptyView() },
                                               showsFocused: false)
    }

    var showsFocused = true

    private var questionPicker: some View {
        CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
            ForEach(ProgressQuestion.alphabetical) { question in
                let isSelected = selection.selected == question
                CadenceFilterPill(
                    title: question.displayName,
                    isSelected: isSelected,
                    systemImage: isSelected ? "checkmark.circle.fill" : nil) {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection.select(question)
                    }
                }
                .accessibilityIdentifier("progress.question.\(question.rawValue)")
            }
        }
        .accessibilityIdentifier("progress.question")
    }

    @ViewBuilder
    private var focusedQuestion: some View {
        switch selection.selected {
        case .consistency:
            ConsistencyHeatmapView(sessionDates: sessionDates)
        case .strengthOverTime, .tests, .personalRecords, .intensity, .effort, .readiness:
            detailContent(selection.selected)
        case .workoutHistory, .observations:
            EmptyView()
        }
    }
}

/// Content for the selected question, rendered below the pinned picker.
struct ProgressQuestionContentView<DetailContent: View>: View {
    let selection: ProgressQuestionSelection
    let sessionDates: [Date]
    @ViewBuilder let detailContent: (ProgressQuestion) -> DetailContent

    var body: some View {
        switch selection.selected {
        case .consistency:
            ConsistencyHeatmapView(sessionDates: sessionDates)
        case .strengthOverTime, .tests, .personalRecords, .intensity, .effort, .readiness:
            detailContent(selection.selected)
        case .workoutHistory, .observations:
            EmptyView()
        }
    }
}
