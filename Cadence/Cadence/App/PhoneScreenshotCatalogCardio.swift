#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var cardioScreens: some View {
        switch screen {
        case .cardioDetailView:
            if let workout = fixtures.sampleCardio(in: context) {
                NavigationStack { CardioDetailView(workout: workout) }
            } else {
                EmptyView()
            }
        case .cardioAllActivitiesView:
            NavigationStack {
                CardioAllActivitiesView(
                    selectedType: .run,
                    onSelect: { _ in },
                    onCustom: {},
                    onClose: {})
            }
        case .cardioGoalPickerView:
            CardioGoalPickerView(
                type: .run,
                selectedGoalMeters: Binding<Double?>.constant(5000.0),
                onClose: {})
        case .hrConnectView:
            HRConnectView(workoutType: .run, onDone: { _, _ in })
        case .cardioGoalSheet:
            CardioGoalSheet(type: .run, onStart: { _, _, _, _ in })
        case .logWorkoutPicker:
            LogWorkoutPicker()
        case .logCardioView:
            NavigationStack { LogCardioView(type: .run, onSaved: {}) }
        case .otherCardioEntryView:
            NavigationStack {
                OtherCardioEntryView(onStart: { _, _, _, _ in })
            }
        case .intervalPickerView:
            IntervalPickerView(
                selectedID: IntervalProtocolCatalog.fallbackID,
                onSelect: { _ in },
                onClose: {})
        case .intervalInfoView:
            if let option = IntervalProtocolCatalog.all.first {
                IntervalInfoView(option: option)
            } else {
                EmptyView()
            }
        case .outdoorCardioView:
            OutdoorCardioView(
                type: .run,
                customTitle: "Morning Run",
                goalMeters: 5_000,
                captureHR: false,
                showsCoachSays: false)
        case .recordCardioView:
            RecordCardioView(
                initialType: .run,
                tracksGPS: true,
                showsCoachSays: false)
        case .swimRecordView:
            SwimRecordView(showsCoachSays: false)
        case .timerCardioSetupView:
            TimerCardioSetupView(type: .run, suggestedMinutes: 30)
        case .intervalSetupView:
            IntervalSetupView(type: .hiit, onSelect: { _ in })
        case .intervalView:
            if let option = IntervalProtocolCatalog.all.first {
                IntervalView(
                    plan: option.plan,
                    saveType: .run,
                    showsCoachSays: false)
            } else {
                EmptyView()
            }
        default:
            EmptyView()
        }
    }
}
#endif
