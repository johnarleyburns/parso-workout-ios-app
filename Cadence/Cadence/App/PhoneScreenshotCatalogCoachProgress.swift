#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var coachProgressScreens: some View {
        switch screen {
        case .coachInsightsView:
            if let insight = fixtures.coachInsight {
                NavigationStack {
                    CoachInsightsView(
                        insights: [insight],
                        onFixCustomExercises: {},
                        onInsightAction: { _ in })
                }
            } else {
                EmptyView()
            }
        case .coachAlternativesView:
            if let decision = fixtures.coachDecision {
                NavigationStack {
                    CoachAlternativesView(decision: decision, onSelect: { _ in })
                }
            } else {
                EmptyView()
            }
        case .coachSchedulePreferencesView:
            NavigationStack { CoachSchedulePreferencesView() }
        case .coachSourcesView:
            NavigationStack {
                CoachSourcesView(citations: Array(CitationRegistry.all.prefix(5)))
            }
        case .citationDetailView:
            if let citation = CitationRegistry.all.first {
                NavigationStack {
                    CitationDetailView(
                        citation: citation,
                        context: "Weekly volume targets translate training frequency and volume into a simple progress check.")
                }
            } else {
                EmptyView()
            }
        case .coachResearchUpdatesView:
            NavigationStack { CoachResearchUpdatesView() }
        case .coachMethodologyView:
            NavigationStack { CoachMethodologyView() }
        case .coachAboutView:
            NavigationStack { CoachAboutView() }
        case .coachSaysStatusView:
            NavigationStack { CoachSaysStatusView() }
        case .coachSaysDetailSheet:
            CoachSaysDetailSheet(
                text: "You have trained consistently this week. Your next upper-body session covers the remaining chest and shoulder volume while keeping a full recovery day between hard sessions.")
        case .settingsCoachInsightsView:
            NavigationStack { SettingsCoachInsightsView() }
        case .trainingProgressView:
            TrainingProgressView()
        case .progressAnalyticsView:
            NavigationStack {
                ProgressAnalyticsView(
                    path: .constant(NavigationPath()),
                    questionSelection: .constant(ProgressQuestionSelection()))
            }
        case .progStrengthDetailView:
            NavigationStack {
                ProgStrengthDetailView(
                    data: nil,
                    selectedNames: .constant([]),
                    unit: .kilograms,
                    onAddLift: { _ in },
                    onSelectSection: { _ in },
                    extraCards: { EmptyView() })
            }
        case .progRecordsDetailView:
            NavigationStack {
                ProgRecordsDetailView(events: [], unit: .kilograms,
                                      onSelectSection: { _ in })
            }
        case .progConsistencyDetailView:
            NavigationStack {
                ProgConsistencyDetailView(sessionDates: [], onSelectSection: { _ in })
            }
        case .progVolumeDetailView:
            NavigationStack {
                ProgVolumeDetailView(rows: fixtures.volumeRows,
                                     experience: .intermediate,
                                     onSelectSection: { _ in })
            }
        case .progMusclesDetailView:
            NavigationStack {
                ProgMusclesDetailView(
                    rows: fixtures.volumeRows,
                    setsPerMuscleGoal: 12,
                    muscleHistory: fixtures.muscleHistory.map { [$0] } ?? [],
                    unit: .kilograms,
                    onFindBackExercise: {},
                    onSelectSection: { _ in })
            }
        case .progTestsDetailView:
            NavigationStack {
                ProgTestsDetailView(facts: nil, assessmentSummaries: [],
                                    unit: .kilograms,
                                    onSelectSection: { _ in })
            }
        case .exerciseProgressView:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                NavigationStack { ExerciseProgressView(exercise: exercise) }
            } else {
                EmptyView()
            }
        case .muscleCoverageFullListView:
            NavigationStack {
                MuscleCoverageFullListView(
                    rows: fixtures.volumeRows,
                    setsPerMuscleGoal: 12,
                    muscleHistory: fixtures.muscleHistory.map { [$0] } ?? [],
                    unit: .kilograms)
            }
        case .historyView:
            NavigationStack {
                HistoryView(path: .constant(NavigationPath()))
            }
        case .testsView:
            TestsView()
        case .assessmentDetailView:
            NavigationStack { AssessmentDetailView(kind: .e1RM) }
        case .recordAssessmentView:
            RecordAssessmentView(kind: .e1RM)
        default:
            EmptyView()
        }
    }
}
#endif
