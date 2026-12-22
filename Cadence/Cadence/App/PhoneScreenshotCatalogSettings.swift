#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var settingsScreens: some View {
        switch screen {
        case .settingsView:
            NavigationStack { SettingsView() }
        case .platesAndBarSettingsView:
            NavigationStack { PlatesAndBarSettingsView() }
        case .settingsAdvancedView:
            NavigationStack { SettingsAdvancedView() }
        case .transparencyCenterView:
            NavigationStack { TransparencyCenterView() }
        case .backupRestoreCenterView:
            NavigationStack { BackupRestoreCenterView() }
        case .exportView:
            NavigationStack { ExportView() }
        case .importView:
            NavigationStack { ImportView() }
        case .aboutView:
            NavigationStack { AboutView() }
        case .contributionSupportView:
            NavigationStack { ContributionSupportView(store: contributions.store) }
        case .customExerciseListView:
            NavigationStack { CustomExerciseListView() }
        case .excludedExercisesView:
            NavigationStack { ExcludedExercisesView() }
        case .exerciseSuggestionExclusionSheet:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                ExerciseSuggestionExclusionSheet(exercise: exercise)
            } else {
                EmptyView()
            }
        case .equipmentRestrictionsView:
            NavigationStack { EquipmentRestrictionsView() }
        case .equipmentRestrictionInfoSheet:
            if let item = EquipmentCatalog.items.first(where: { $0.id == "barbell" })
                ?? EquipmentCatalog.items.first {
                EquipmentRestrictionInfoSheet(item: item)
            } else {
                EmptyView()
            }
        case .weeklyGoalsView:
            NavigationStack { WeeklyGoalsView() }
        case .cardioIntensitySettingsView:
            NavigationStack { CardioIntensitySettingsView() }
        case .cardioIntensityScienceView:
            NavigationStack { CardioIntensityScienceView() }
        case .hRMSettingsView:
            NavigationStack { HRMSettingsView() }
        case .healthPrimingView:
            HealthPrimingView(onResult: { _ in })
        default:
            EmptyView()
        }
    }
}
#endif
