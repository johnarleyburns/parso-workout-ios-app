import Foundation
import Testing

/// §7 catalog and localization checks. Static inspection proves renderer
/// presence and catalog completeness; it does not prove rendered layout.
struct CatalogLocalizationTests {
    private struct Entry {
        let id: String
        let symbol: String
        let path: String
    }

    private static let entries: [Entry] = [
        ("W001", "HRSettingsView", "Cadence/Cadence Watch App Watch App/WatchLiveViews.swift"),
        ("W002", "LiveHRView", "Cadence/Cadence Watch App Watch App/WatchLiveViews.swift"),
        ("W003", "WatchAboutView", "Cadence/Cadence Watch App Watch App/WatchAboutView.swift"),
        ("W004", "WatchAddExercisePicker", "Cadence/Cadence Watch App Watch App/WatchAddExercisePicker.swift"),
        ("W005", "WatchAddExercisePreview", "Cadence/Cadence Watch App Watch App/WatchAddExerciseSubviews.swift"),
        ("W006", "WatchAddExerciseView", "Cadence/Cadence Watch App Watch App/WatchAddExerciseView.swift"),
        ("W007", "WatchAllCardioPicker", "Cadence/Cadence Watch App Watch App/WatchHomeChoiceRows.swift"),
        ("W008", "WatchBasicWorkoutFallbackView", "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        ("W009", "WatchCardioControlsView", "Cadence/Cadence Watch App Watch App/WatchCardioControlsView.swift"),
        ("W010", "WatchCardioPickerView", "Cadence/Cadence Watch App Watch App/WatchSettingsView.swift"),
        ("W011", "WatchCardioSessionView", "Cadence/Cadence Watch App Watch App/WatchCardioSessionView.swift"),
        ("W012", "WatchCardioSetupView", "Cadence/Cadence Watch App Watch App/WatchCardioSetupView.swift"),
        ("W013", "WatchCardioSuggestReviewView", "Cadence/Cadence Watch App Watch App/WatchCardioSuggestReviewView.swift"),
        ("W014", "WatchCardioSummaryView", "Cadence/Cadence Watch App Watch App/WatchCardioSummaryView.swift"),
        ("W015", "WatchCardioView", "Cadence/Cadence Watch App Watch App/WatchCardioView.swift"),
        ("W016", "WatchCitationCard", "Cadence/Cadence Watch App Watch App/WatchKitComponents.swift"),
        ("W017", "WatchCoolDownView", "Cadence/Cadence Watch App Watch App/WatchCoolDownView.swift"),
        ("W018", "WatchCustomExerciseForm", "Cadence/Cadence Watch App Watch App/WatchAddExerciseSubviews.swift"),
        ("W019", "WatchHealthAuthorizationView", "Cadence/Cadence Watch App Watch App/WatchHealthAuthorizationView.swift"),
        ("W020", "WatchHeartPage", "Cadence/Cadence Watch App Watch App/WatchStrengthPages.swift"),
        ("W021", "WatchHistoricalWorkoutSummaryView", "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        ("W022", "WatchHomeSuggestedStrengthView", "Cadence/Cadence Watch App Watch App/WatchHomeSuggestedStrengthView.swift"),
        ("W023", "WatchIntervalInfoView", "Cadence/Cadence Watch App Watch App/WatchIntervalPickerView.swift"),
        ("W024", "WatchIntervalPickerView", "Cadence/Cadence Watch App Watch App/WatchIntervalPickerView.swift"),
        ("W025", "WatchIntervalSetupView", "Cadence/Cadence Watch App Watch App/WatchIntervalSetupView.swift"),
        ("W026", "WatchIntervalView", "Cadence/Cadence Watch App Watch App/WatchIntervalView.swift"),
        ("W027", "WatchLiftWhyView", "Cadence/Cadence Watch App Watch App/WatchLiftWhyView.swift"),
        ("W028", "WatchMuscleCoverageView", "Cadence/Cadence Watch App Watch App/WatchMuscleCoverageView.swift"),
        ("W029", "WatchMyWorkoutDestination", "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        ("W030", "WatchMyWorkoutsView", "Cadence/Cadence Watch App Watch App/WatchMyWorkoutsView.swift"),
        ("W031", "WatchPartnersView", "Cadence/Cadence Watch App Watch App/WatchPartnersView.swift"),
        ("W032", "WatchPhaseTimerView", "Cadence/Cadence Watch App Watch App/WatchPhaseTimerView.swift"),
        ("W033", "WatchPhoneWorkoutView", "Cadence/Cadence Watch App Watch App/WatchPhoneWorkoutView.swift"),
        ("W034", "WatchPlannedWorkoutDetailView", "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        ("W035", "WatchPreviewAddExerciseView", "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        ("W036", "WatchPreviewPartnerPicker", "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        ("W037", "WatchPreviewRepPicker", "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        ("W038", "WatchPreviewRestPicker", "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        ("W039", "WatchPreviousDetailView", "Cadence/Cadence Watch App Watch App/WatchLiftSourceViews.swift"),
        ("W040", "WatchPreviousListView", "Cadence/Cadence Watch App Watch App/WatchLiftSourceViews.swift"),
        ("W041", "WatchQuickCardioStartView", "Cadence/Cadence Watch App Watch App/WatchHomeStartControls.swift"),
        ("W042", "WatchRPEPickerSheet", "Cadence/Cadence Watch App Watch App/WatchRPEPickerSheet.swift"),
        ("W043", "WatchRestView", "Cadence/Cadence Watch App Watch App/WatchRestView.swift"),
        ("W044", "WatchRootView", "Cadence/Cadence Watch App Watch App/WatchRootView.swift"),
        ("W045", "WatchSetKeypadView", "Cadence/Cadence Watch App Watch App/WatchSetKeypadView.swift"),
        ("W046", "WatchSettingsView", "Cadence/Cadence Watch App Watch App/WatchSettingsView.swift"),
        ("W047", "WatchStoreRecoveryView", "Cadence/Cadence Watch App Watch App/Cadence_Watch_AppApp.swift"),
        ("W048", "WatchStrengthControlsPage", "Cadence/Cadence Watch App Watch App/WatchStrengthPages.swift"),
        ("W049", "WatchStrengthHomeView", "Cadence/Cadence Watch App Watch App/WatchStrengthHomeView.swift"),
        ("W050", "WatchStrengthPreview", "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        ("W051", "WatchStrengthReviewView", "Cadence/Cadence Watch App Watch App/WatchStrengthReviewView.swift"),
        ("W052", "WatchStrengthSummaryView", "Cadence/Cadence Watch App Watch App/WatchStrengthSummaryView.swift"),
        ("W053", "WatchStrengthView", "Cadence/Cadence Watch App Watch App/WatchStrengthView.swift"),
        ("W054", "WatchSuggestedExerciseInfoView", "Cadence/Cadence Watch App Watch App/WatchSuggestedExerciseInfoView.swift"),
        ("W055", "WatchSuggestedExerciseView", "Cadence/Cadence Watch App Watch App/WatchSuggestedExerciseView.swift"),
        ("W056", "WatchSwimHelpView", "Cadence/Cadence Watch App Watch App/WatchSwimHelpView.swift"),
        ("W057", "WatchUnitsView", "Cadence/Cadence Watch App Watch App/WatchUnitsView.swift"),
        ("W058", "WatchWarmUpView", "Cadence/Cadence Watch App Watch App/WatchWarmUpView.swift"),
        ("W059", "WatchWeekView", "Cadence/Cadence Watch App Watch App/WatchWeekView.swift"),
        ("W060", "WatchYogaHomeView", "Cadence/Cadence Watch App Watch App/WatchYogaHomeView.swift"),
        ("W061", "WatchYogaRoutineDetailView", "Cadence/Cadence Watch App Watch App/WatchYogaRoutineDetailView.swift"),
        ("W062", "WatchYogaRoutinePlayerView", "Cadence/Cadence Watch App Watch App/WatchYogaRoutinePlayerView.swift"),
        ("W063", "WatchYogaSummaryView", "Cadence/Cadence Watch App Watch App/WatchYogaSummaryView.swift"),
        ("P001", "AboutView", "Cadence/Cadence/Features/Settings/AboutView.swift"),
        ("P002", "AdaptiveProgressRoot", "Cadence/Cadence/Shared/AdaptiveAwardLayouts.swift"),
        ("P003", "AdaptiveSessionRoot", "Cadence/Cadence/Shared/AdaptiveAwardLayouts.swift"),
        ("P004", "AssessmentDetailView", "Cadence/Cadence/Features/Plan/AssessmentDetailView.swift"),
        ("P005", "BackupRestoreCenterView", "Cadence/Cadence/Features/Settings/BackupRestoreCenterView.swift"),
        ("P006", "CalendarCardioPickerView", "Cadence/Cadence/Features/Calendar/CalendarCardioPickerView.swift"),
        ("P007", "CalendarEditScheduleView", "Cadence/Cadence/Features/Calendar/CalendarEditScheduleView.swift"),
        ("P008", "CalendarScheduleFlowView", "Cadence/Cadence/Features/Calendar/CalendarScheduleFlowView.swift"),
        ("P009", "CalendarStrengthPickerView", "Cadence/Cadence/Features/Calendar/CalendarStrengthPickerView.swift"),
        ("P010", "CalendarView", "Cadence/Cadence/Features/Calendar/CalendarView.swift"),
        ("P011", "CalendarYogaPickerView", "Cadence/Cadence/Features/Calendar/CalendarYogaPickerView.swift"),
        ("P012", "CardioDetailView", "Cadence/Cadence/Features/Cardio/CardioDetailView.swift"),
        ("P013", "CardioGoalSheet", "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift"),
        ("P014", "CardioIntensityScienceView", "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        ("P015", "CardioIntensitySettingsView", "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        ("P016", "CardioTypePickerView", "Cadence/Cadence/Features/Home/CardioTypePickerView.swift"),
        ("P017", "CardioWeekView", "Cadence/Cadence/Features/Home/ThisWeekView.swift"),
        ("P018", "CitationDetailView", "Cadence/Cadence/Features/Coach/CitationDetailView.swift"),
        ("P019", "CoachAboutView", "Cadence/Cadence/Features/Coach/CoachAboutView.swift"),
        ("P020", "CoachAlternativesView", "Cadence/Cadence/Features/Coach/CoachAlternativesView.swift"),
        ("P021", "CoachInsightsView", "Cadence/Cadence/Features/Coach/CoachInsightsView.swift"),
        ("P022", "CoachMethodologyView", "Cadence/Cadence/Features/Coach/CoachMethodologyView.swift"),
        ("P023", "CoachResearchUpdatesView", "Cadence/Cadence/Features/Coach/CoachResearchUpdatesView.swift"),
        ("P024", "CoachSaysDetailSheet", "Cadence/Cadence/Features/Shared/CoachSaysView.swift"),
        ("P025", "CoachSaysStatusView", "Cadence/Cadence/Features/Shared/CoachSaysStatusView.swift"),
        ("P026", "CoachSchedulePreferencesView", "Cadence/Cadence/Features/Coach/CoachSchedulePreferencesView.swift"),
        ("P027", "CoachSourcesView", "Cadence/Cadence/Features/Coach/CoachSourcesView.swift"),
        ("P028", "ContributionSupportView", "Cadence/Cadence/Features/Settings/ContributionSupportView.swift"),
        ("P029", "CustomExerciseEditView", "Cadence/Cadence/Features/Train/CustomExerciseEditView.swift"),
        ("P030", "CustomExerciseListView", "Cadence/Cadence/Features/Settings/CustomExerciseListView.swift"),
        ("P031", "CustomRepEditor", "Cadence/Cadence/Features/Home/RepSchemePicker.swift"),
        ("P032", "CustomRoutineDetailView", "Cadence/Cadence/Features/Library/CustomRoutineDetailView.swift"),
        ("P033", "CustomRoutineEditorView", "Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift"),
        ("P034", "CustomYogaPoseEditView", "Cadence/Cadence/Features/Yoga/CustomYogaPoseEditView.swift"),
        ("P035", "CustomYogaRoutineDetailView", "Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift"),
        ("P036", "EquipmentRestrictionInfoSheet", "Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift"),
        ("P037", "EquipmentRestrictionsView", "Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift"),
        ("P038", "ExcludedExercisesView", "Cadence/Cadence/Features/Settings/ExerciseSuggestionExclusionViews.swift"),
        ("P039", "ExerciseDetailScreenshotDestination", "Cadence/Cadence/Features/Home/HomeView+DashboardRoutes.swift"),
        ("P040", "ExerciseDetailView", "Cadence/Cadence/Features/Train/ExerciseDetailView.swift"),
        ("P041", "ExercisePickerView", "Cadence/Cadence/Features/Train/ExercisePickerView.swift"),
        ("P042", "ExerciseProgressView", "Cadence/Cadence/Features/Progress/ExerciseProgressView.swift"),
        ("P043", "ExerciseSuggestionExclusionSheet", "Cadence/Cadence/Features/Settings/ExerciseSuggestionExclusionViews.swift"),
        ("P044", "ExerciseSwapView", "Cadence/Cadence/Features/Train/ExerciseSwapView.swift"),
        ("P045", "ExportView", "Cadence/Cadence/Features/Settings/ExportView.swift"),
        ("P046", "FindExercisesView", "Cadence/Cadence/Features/Train/FindExercisesView.swift"),
        ("P047", "GuidedPhaseOverlay", "Cadence/Cadence/Features/Shared/GuidedPhaseOverlay.swift"),
        ("P048", "HRMSettingsView", "Cadence/Cadence/Features/Settings/HRMSettingsView.swift"),
        ("P049", "HealthPrimingView", "Cadence/Cadence/Features/Settings/HealthPrimingView.swift"),
        ("P050", "HistoryView", "Cadence/Cadence/Features/History/HistoryView.swift"),
        ("P051", "HomeHistoryDestinationView", "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        ("P052", "HomeMuscleDetailSheet", "Cadence/Cadence/Features/Home/HomeMuscleHistory.swift"),
        ("P053", "HomeRecommendationDetailSheet", "Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift"),
        ("P054", "HomeView", "Cadence/Cadence/Features/Home/HomeView.swift"),
        ("P055", "ImportView", "Cadence/Cadence/Features/Settings/ImportView.swift"),
        ("P056", "InlineSetEditorView", "Cadence/Cadence/Features/Train/InlineSetEditorView.swift"),
        ("P057", "IntervalInfoView", "Cadence/Cadence/Features/Cardio/IntervalInfoView.swift"),
        ("P058", "IntervalPickerView", "Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift"),
        ("P059", "IntervalSetupView", "Cadence/Cadence/Features/Intervals/IntervalSetupView.swift"),
        ("P060", "IntervalView", "Cadence/Cadence/Features/Intervals/IntervalView.swift"),
        ("P061", "LiveWorkoutVolumeSummary", "Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift"),
        ("P062", "LogCardioView", "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        ("P063", "LogStrengthEntryView", "Cadence/Cadence/Features/Train/LogStrengthViews.swift"),
        ("P064", "LogWorkoutPicker", "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        ("P065", "MissingWorkoutRouteView", "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        ("P066", "MuscleCoverageFullListView", "Cadence/Cadence/Features/Progress/ProgressMuscleCoverageView.swift"),
        ("P067", "MuscleGroupQuickStartView", "Cadence/Cadence/Features/Home/MuscleGroupQuickStartView.swift"),
        ("P068", "OtherCardioEntryView", "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        ("P069", "OutdoorCardioView", "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift"),
        ("P070", "PlannedWorkoutDetailView", "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        ("P071", "PlannedWorkoutsListView", "Cadence/Cadence/Features/Home/PlannedWorkoutsSection.swift"),
        ("P072", "PreWorkoutCountdownView", "Cadence/Cadence/Features/Home/PreWorkoutCountdownView.swift"),
        ("P073", "PreWorkoutHRView", "Cadence/Cadence/Features/Shared/PreWorkoutHRView.swift"),
        ("P074", "PreviousWorkoutPicker", "Cadence/Cadence/Features/Train/SessionView.swift"),
        ("P075", "ProgressAnalyticsView", "Cadence/Cadence/Features/Progress/ProgressView.swift"),
        ("P076", "QuickLiftRoutineView", "Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift"),
        ("P077", "ReadinessCheckInView", "Cadence/Cadence/Features/Home/ReadinessCheckInView.swift"),
        ("P078", "RecommendationRationaleSheet", "Cadence/Cadence/Features/Home/RecommendationRationaleView.swift"),
        ("P079", "RecordAssessmentView", "Cadence/Cadence/Features/Plan/RecordAssessmentView.swift"),
        ("P080", "RecordCardioView", "Cadence/Cadence/Features/Cardio/RecordCardioView.swift"),
        ("P081", "RecoveryOptionsView", "Cadence/Cadence/Features/Home/RecoveryOptionsView.swift"),
        ("P082", "RepSchemePicker", "Cadence/Cadence/Features/Home/RepSchemePicker.swift"),
        ("P083", "RepSchemeSheet", "Cadence/Cadence/Features/Home/WorkoutPlanExerciseSection.swift"),
        ("P084", "RootTabView", "Cadence/Cadence/App/RootTabView.swift"),
        ("P085", "RoutineBuilderStartChoiceView", "Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift"),
        ("P086", "RoutineDetailView", "Cadence/Cadence/Features/Library/RoutineDetailView.swift"),
        ("P087", "RoutineExerciseInfoSheet", "Cadence/Cadence/Features/Library/RoutineExerciseInfoSheet.swift"),
        ("P088", "RoutineInfoSheet", "Cadence/Cadence/Features/Library/RoutineInfoSheet.swift"),
        ("P089", "SessionInlineEditorSheet", "Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift"),
        ("P090", "SessionView", "Cadence/Cadence/Features/Train/SessionView.swift"),
        ("P091", "SettingsAdvancedView", "Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift"),
        ("P092", "SettingsCoachInsightsView", "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        ("P093", "SettingsView", "Cadence/Cadence/Features/Settings/SettingsView.swift"),
        ("P094", "StrengthView", "Cadence/Cadence/Features/Home/ThisWeekView.swift"),
        ("P095", "SuggestExerciseView", "Cadence/Cadence/Features/Home/SuggestExerciseView.swift"),
        ("P096", "SuggestedCardioPreviewView", "Cadence/Cadence/Features/Home/WorkoutForYouModalityView.swift"),
        ("P097", "SuggestedExerciseInfoView", "Cadence/Cadence/Features/Home/SuggestedExerciseInfoView.swift"),
        ("P098", "SwimRecordView", "Cadence/Cadence/Features/Cardio/SwimRecordView.swift"),
        ("P099", "TemplateEditorView", "Cadence/Cadence/Features/Train/TemplatesView.swift"),
        ("P100", "TemplatesView", "Cadence/Cadence/Features/Train/TemplatesView.swift"),
        ("P101", "TestsView", "Cadence/Cadence/Features/Tests/TestsView.swift"),
        ("P102", "TimerCardioSetupView", "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift"),
        ("P103", "TrainingProgressView", "Cadence/Cadence/Features/Progress/ProgressView.swift"),
        ("P104", "TransparencyCenterView", "Cadence/Cadence/Features/Settings/TransparencyCenterView.swift"),
        ("P105", "WarmupPhaseCover", "Cadence/Cadence/Features/Home/WarmupCover.swift"),
        ("P106", "WeekSurfaceView", "Cadence/Cadence/App/WeekSurface.swift"),
        ("P107", "WeeklyGoalsView", "Cadence/Cadence/Features/Settings/WeeklyGoalsView.swift"),
        ("P108", "WorkoutOptionsSheet", "Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift"),
        ("P109", "WorkoutPlanEditor", "Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift"),
        ("P110", "WorkoutRoutinePicker", "Cadence/Cadence/Features/Train/WorkoutRoutinePicker.swift"),
        ("P111", "WorkoutSettingsSheet", "Cadence/Cadence/Features/Home/WorkoutSettingsSheet.swift"),
        ("P112", "WorkoutSummaryView", "Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift"),
        ("P113", "YogaHomeView", "Cadence/Cadence/Features/Yoga/YogaHomeView.swift"),
        ("P114", "YogaPoseInfoView", "Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift"),
        ("P115", "YogaPosePickerView", "Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift"),
        ("P116", "YogaRoutineBuilderStartChoiceView", "Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift"),
        ("P117", "YogaRoutineBuilderView", "Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift"),
        ("P118", "YogaRoutineDetailView", "Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift"),
        ("P119", "YogaRoutineInfoView", "Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift"),
        ("P120", "YogaRoutinePlayerView", "Cadence/Cadence/Features/Yoga/YogaRoutinePlayerView.swift"),
        ("P121", "YogaSessionSummaryView", "Cadence/Cadence/Features/Yoga/YogaSessionSummaryView.swift"),
    ]

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    @Test func everyCatalogScreenHasItsRenderer() throws {
        let root = root()
        #expect(Self.entries.count == 184)
        for entry in Self.entries {
            let url = root.appendingPathComponent(entry.path)
            let source = try String(contentsOf: url, encoding: .utf8)
            let declaration = try Regex(#"\b(struct|enum|class|actor)\s+"# + entry.symbol + #"\b"#)
            #expect(source.firstMatch(of: declaration) != nil,
                    "\(entry.id) \(entry.symbol) missing from \(entry.path)")
        }
    }

    @Test func bothCatalogsCoverAllNineLocales() throws {
        let root = root()
        let paths = [
            "Cadence/Cadence/Localizable.xcstrings",
            "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"
        ]
        let locales = ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"]
        for path in paths {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let strings = object["strings"] as? [String: Any] ?? [:]
            #expect(!strings.isEmpty, "\(path) has no keys")
            for (key, value) in strings {
                guard let entry = value as? [String: Any] else { continue }
                if (entry["shouldTranslate"] as? Bool) == false { continue }
                if (entry["extractionState"] as? String) == "stale" { continue }
                let localizations = entry["localizations"] as? [String: Any] ?? [:]
                for locale in locales {
                    let unit = localizations[locale]
                    #expect(unit != nil, "\(path): \(key) missing \(locale)")
                }
            }
        }
    }

    @Test func glossaryKeysUseExactTranslationsInBothCatalogs() throws {
        let root = root()
        let expected: [String: [String: String]] = [
            "Today": [
                "en-GB": "Today", "de": "Heute", "es": "Hoy", "fr": "Aujourd’hui",
                "nl": "Vandaag", "pt-BR": "Hoje", "zh-Hans": "今天", "zh-Hant": "今天"
            ],
            "reps": [
                "en-GB": "reps", "de": "Wdh.", "es": "reps.", "fr": "rép.",
                "nl": "herh.", "pt-BR": "rep.", "zh-Hans": "次", "zh-Hant": "次"
            ],
            "Skip": [
                "en-GB": "Skip", "de": "Überspringen", "es": "Omitir", "fr": "Passer",
                "nl": "Overslaan", "pt-BR": "Pular", "zh-Hans": "跳过", "zh-Hant": "略過"
            ],
            "Training preferences": [
                "en-GB": "Training preferences", "de": "Trainingsoptionen",
                "es": "Preferencias de entrenamiento", "fr": "Préférences d’entraînement",
                "nl": "Trainingsvoorkeuren", "pt-BR": "Preferências de treino",
                "zh-Hans": "训练偏好", "zh-Hant": "訓練偏好"
            ],
            "Health and Apple Watch": [
                "en-GB": "Health and Apple Watch", "de": "Health und Apple Watch",
                "es": "Salud y Apple Watch", "fr": "Santé et Apple Watch",
                "nl": "Gezondheid en Apple Watch", "pt-BR": "Saúde e Apple Watch",
                "zh-Hans": "健康与 Apple Watch", "zh-Hant": "健康與 Apple Watch"
            ],
            "Data and privacy": [
                "en-GB": "Data and privacy", "de": "Daten und Datenschutz",
                "es": "Datos y privacidad", "fr": "Données et confidentialité",
                "nl": "Gegevens en privacy", "pt-BR": "Dados e privacidade",
                "zh-Hans": "数据与隐私", "zh-Hant": "資料與隱私權"
            ],
            "About and support": [
                "en-GB": "About and support", "de": "Info und Support",
                "es": "Información y soporte", "fr": "Informations et assistance",
                "nl": "Info en ondersteuning", "pt-BR": "Sobre e suporte",
                "zh-Hans": "关于与支持", "zh-Hant": "關於與支援"
            ]
        ]
        for path in ["Cadence/Cadence/Localizable.xcstrings",
                     "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"] {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let strings = object["strings"] as? [String: Any] ?? [:]
            for (key, translations) in expected {
                guard let entry = strings[key] as? [String: Any],
                      let locs = entry["localizations"] as? [String: Any] else {
                    Issue.record("\(path): missing glossary key \(key)")
                    continue
                }
                for (locale, value) in translations {
                    let loc = locs[locale] as? [String: Any] ?? [:]
                    let unit = loc["stringUnit"] as? [String: Any] ?? [:]
                    let actual = unit["value"] as? String ?? ""
                    #expect(actual == value, "\(path): \(key) [\(locale)] = \(actual), expected \(value)")
                }
            }
        }
    }
}
