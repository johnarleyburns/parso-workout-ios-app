#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var yogaScreens: some View {
        if let catalog = fixtures.yogaCatalog, let plan = fixtures.yogaPlan {
            yogaContent(catalog: catalog, plan: plan)
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private func yogaContent(catalog: YogaCatalog, plan: YogaRoutinePlan) -> some View {
        switch screen {
        case .yogaStartView:
            NavigationStack { YogaStartView(onFinish: {}) }
        case .yogaHomeView:
            NavigationStack { YogaHomeView(onFinish: {}) }
        case .yogaRoutineDetailView:
            NavigationStack { YogaRoutineDetailView(plan: plan, catalog: catalog) }
        case .customYogaRoutineDetailView:
            if let id = fixtures.customYogaRoutineID {
                NavigationStack {
                    CustomYogaRoutineDetailView(
                        routineID: id,
                        catalog: catalog,
                        onEdit: { _ in })
                }
            } else {
                EmptyView()
            }
        case .yogaRoutinePlayerView:
            NavigationStack {
                YogaRoutinePlayerView(plan: plan, catalog: catalog)
            }
        case .yogaSessionSummaryView:
            NavigationStack {
                YogaSessionSummaryView(
                    plan: plan,
                    practiceSeconds: 600,
                    completedSteps: min(4, plan.steps.count),
                    onDone: {})
            }
        case .yogaRoutineBuilderView:
            YogaRoutineBuilderView(
                mode: .copy(plan),
                catalog: catalog,
                onFinish: {})
        case .yogaRoutineBuilderStartChoiceView:
            YogaRoutineBuilderStartChoiceView(
                catalog: catalog,
                customRoutines: fixtures.customYogaRoutines(in: context),
                onChoose: { _ in })
        case .yogaPosePickerView:
            YogaPosePickerView(catalog: catalog, onPick: { _ in })
        case .yogaRoutineInfoView:
            YogaRoutineInfoView(plan: plan, catalog: catalog)
        case .yogaPoseInfoView:
            if let step = plan.steps.first {
                YogaPoseInfoView(
                    step: step,
                    plan: plan,
                    catalog: catalog,
                    locale: Locale(identifier: "en_US"))
            } else if let pose = fixtures.yogaPose {
                YogaPoseInfoView(pose: pose, locale: Locale(identifier: "en_US"))
            } else {
                EmptyView()
            }
        case .customYogaPoseEditView:
            CustomYogaPoseEditView(onSave: { _ in })
        default:
            EmptyView()
        }
    }
}
#endif
