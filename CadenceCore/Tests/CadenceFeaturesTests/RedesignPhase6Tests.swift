import Foundation
import Testing

/// Phase 6 of the iPhone/iPad redesign (SPEC §6 phase 6): iPad split layout,
/// the accessibility pass (VoiceOver labels, Dynamic Type, Reduce Motion),
/// the screenshot catalogue update, and the localisation contract. Rendered
/// layout is verified on device; these are source-contract and catalogue
/// checks that run headlessly.
struct RedesignPhase6Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    // MARK: iPad layout (SPEC §4.6)

    @Test func ipadStrengthLayoutSplitsPlanChecklistAndLargerSetCard() throws {
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(focus.contains("layout.columns == 2"))
        #expect(focus.contains("strengthTabletPlanColumn"))
        #expect(focus.contains("strengthFocusMainContent(isLarge: true"))
        let setCard = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        #expect(setCard.contains("isLarge ? 28"))
        let adaptive = try source("Cadence/Cadence/Features/Train/SessionView+AdaptiveLayout.swift")
        #expect(adaptive.contains("DashboardLayoutPolicy.resolve"))
        #expect(adaptive.contains("isAccessibilitySize: dynamicTypeSize.isAccessibilitySize"))
    }

    // MARK: Accessibility pass (SPEC §3, §7)

    @Test func sharedControlsKeepTouchTargetsAndWrapPrimaryActions() throws {
        let components = try source("Cadence/Cadence/Shared/CadenceComponents.swift")
        #expect(components.contains("CadenceTheme.primaryButtonHeight"))
        #expect(components.contains(".fixedSize(horizontal: false, vertical: true)"))
        #expect(components.contains("minHeight: CadenceTheme.rowMinHeight"))
        #expect(components.contains("CadenceTheme.circleButtonDiameter"))
        let theme = try source("Cadence/Cadence/Shared/CadenceTheme.swift")
        #expect(theme.contains("circleButtonDiameter: CGFloat = 44"))
        #expect(theme.contains("primaryButtonHeight: CGFloat = 60"))
        #expect(theme.contains("heroRadius: CGFloat = 28"))
        #expect(theme.contains("sheetTopRadius: CGFloat = 32"))
        #expect(theme.contains("sheetGrabberWidth: CGFloat = 38"))
        #expect(theme.contains("chipHeight: CGFloat = 40"))
    }

    @Test func heartRateRowsExposeButtonActionsInsteadOfTapGestures() throws {
        let hr = try source("Cadence/Cadence/Features/Shared/HRConnectView.swift")
        #expect(!hr.contains(".onTapGesture"))
        #expect(hr.contains("hrConnect.appleWatch"))
        #expect(hr.contains("hrConnect.chestStrap"))
        #expect(hr.contains("hrConnect.nearby."))
        #expect(hr.contains(".accessibilityElement(children: .combine)"))
    }

    @Test func iconOnlyRedesignControlsCarryAccessibilityLabels() throws {
        let checks: [(String, [String])] = [
            ("Cadence/Cadence/Features/Home/TodayRedesignViews.swift",
             ["label: \"Settings\"", "accessibilityLabel(\"More\")",
              "accessibilityHint(\"Shows a thank-you message\")"]),
            ("Cadence/Cadence/Features/Home/ThisWeekDetailView.swift",
             ["label: \"Back\""]),
            ("Cadence/Cadence/Features/Home/WhyWorkoutView.swift",
             ["label: \"Back\"", "accessibilityIdentifier(\"why.sources\")"]),
            ("Cadence/Cadence/Features/History/HistoryView.swift",
             ["label: \"Back\"", "accessibilityLabel(\"More\")", "label: \"Done\""]),
            ("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift",
             ["label: \"Workout options\"", "accessibilityLabel(Text(\"How to do"]),
            ("Cadence/Cadence/Features/Train/StrengthPlanSheets.swift",
             ["label: \"Close plan\"", "accessibilityLabel(\"Plan options\")"]),
            ("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift",
             ["label: \"Close\""]),
            ("Cadence/Cadence/Features/Train/StrengthSetsSheet.swift",
             ["label: \"Back to plan\""]),
            ("Cadence/Cadence/Features/Train/StrengthPlateHowToSheets.swift",
             ["accessibilityLabel(\"Plates, each side\")"]),
            ("Cadence/Cadence/Features/Cardio/CardioLiveRedesignViews.swift",
             ["label: \"Minimize\"", "accessibilityLabel(Text(\"More\"))"]),
            ("Cadence/Cadence/Features/Yoga/YogaStartView.swift",
             ["label: \"Close\""]),
            ("Cadence/Cadence/Features/Calendar/CalendarView.swift",
             ["label: \"Settings\"", "accessibilityLabel(Text(\"Add workout\"))"])
        ]
        for (path, tokens) in checks {
            let text = try source(path)
            for token in tokens {
                #expect(text.contains(token), "\(path) missing accessible control marker \(token)")
            }
        }
    }

    @Test func accessibilitySizesReorderOrStackRedesignLayouts() throws {
        let tabs = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(tabs.contains("dynamicTypeSize.isAccessibilitySize"))
        #expect(tabs.contains("if dynamicTypeSize.isAccessibilitySize { return 1 }"))
        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(calendar.contains("dynamicTypeSize.isAccessibilitySize ? [] : month.dates"))
        #expect(calendar.contains("if dynamicTypeSize.isAccessibilitySize {"))
        #expect(calendar.contains("groupedAgenda(occurrencesByDay: occurrences)"))
        let focusLayout = try source("Cadence/Cadence/Features/Train/SessionView+AdaptiveLayout.swift")
        #expect(focusLayout.contains("isAccessibilitySize: dynamicTypeSize.isAccessibilitySize"))
    }

    @Test func redesignedAnimationsRespectReduceMotion() throws {
        let files = [
            "Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift",
            "Cadence/Cadence/Features/Train/StrengthPlanSheets.swift",
            "Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift",
            "Cadence/Cadence/Features/Yoga/YogaHomeView.swift",
            "Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift",
            "Cadence/Cadence/Features/Progress/ProgressSectionMenuButton.swift",
            "Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift"
        ]
        for path in files {
            let url = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            #expect(text.contains("reduceMotion"), "\(path) must honor Reduce Motion")
        }
        let plan = try source("Cadence/Cadence/Features/Train/StrengthPlanSheets.swift")
        #expect(!plan.contains("withAnimation(.easeInOut(duration: 0.15))"))
        let schedule = try source("Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift")
        #expect(!schedule.contains("withAnimation(.easeInOut(duration: 0.18))"))
        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaHomeView.swift")
        #expect(!yoga.contains("withAnimation { undoDelete"))
        #expect(!yoga.contains(".animation(.easeInOut(duration: 0.16), value: undoDelete?.id)"))
    }

    // MARK: Screenshot catalogue update (SPEC §6 phase 6)

    @Test func phoneScreenshotCatalogCoversRedesignedSurfaces() throws {
        let catalog = try source("Cadence/Cadence/App/PhoneScreenshotCatalog.swift")
        let expected: [(raw: String, name: String)] = [
            ("StrengthStartView", "strengthStartView"),
            ("StrengthSetCardSurface", "strengthSetCardSurface"),
            ("StrengthRestSurface", "strengthRestSurface"),
            ("StrengthOptionsSheet", "strengthOptionsSheet"),
            ("StrengthPlanSheet", "strengthPlanSheet"),
            ("StrengthSetsSheet", "strengthSetsSheet"),
            ("StrengthAddExerciseSheet", "strengthAddExerciseSheet"),
            ("StrengthPlatesSheet", "strengthPlatesSheet"),
            ("StrengthHowToSheet", "strengthHowToSheet"),
            ("StrengthKeypadSheet", "strengthKeypadSheet"),
            ("StrengthLastTimeSheet", "strengthLastTimeSheet"),
            ("StrengthRemoveConfirmationSheet", "strengthRemoveConfirmationSheet"),
            ("StrengthFinishSheet", "strengthFinishSheet"),
            ("ThisWeekDetailView", "thisWeekDetailView"),
            ("WhyWorkoutView", "whyWorkoutView"),
            ("CardioAllActivitiesView", "cardioAllActivitiesView"),
            ("CardioGoalPickerView", "cardioGoalPickerView"),
            ("HRConnectView", "hrConnectView"),
            ("YogaStartView", "yogaStartView"),
            ("PlatesAndBarSettingsView", "platesAndBarSettingsView")
        ]
        for item in expected {
            #expect(catalog.contains("case \(item.name) = \"\(item.raw)\""),
                    "catalog missing \(item.raw)")
        }
        let content = try source("Cadence/Cadence/App/PhoneScreenshotCatalogContent.swift")
        for item in expected {
            #expect(content.contains(".\(item.name)"),
                    "group switch missing \(item.raw)")
        }
    }

    @Test func screenshotCatalogEntriesHaveRenderersAndFixtures() throws {
        let fixtures = try source("Cadence/Cadence/App/PhoneScreenshotFixtures.swift")
        #expect(fixtures.contains("coachPresentationFixture"))
        #expect(fixtures.contains("dashboardFixture"))
        #expect(fixtures.contains("weekDisplayFixture"))
        #expect(fixtures.contains("screen == .strengthAddExerciseSheet"))
        #expect(fixtures.contains(".yogaStartView"))
        let train = try source("Cadence/Cadence/App/PhoneScreenshotCatalogTrain.swift")
        #expect(train.contains("StrengthStartTodayWorkout("))
        #expect(train.contains("StrengthPlanRow("))
        #expect(train.contains("StrengthFocusDraft("))
        #expect(train.contains("StrengthRestSurface("))
        let cardio = try source("Cadence/Cadence/App/PhoneScreenshotCatalogCardio.swift")
        #expect(cardio.contains("CardioAllActivitiesView("))
        #expect(cardio.contains("CardioGoalPickerView("))
        #expect(cardio.contains("HRConnectView("))
        let home = try source("Cadence/Cadence/App/PhoneScreenshotCatalogRootHome.swift")
        #expect(home.contains("ThisWeekDetailView("))
        #expect(home.contains("WhyWorkoutView("))
        let settings = try source("Cadence/Cadence/App/PhoneScreenshotCatalogSettings.swift")
        #expect(settings.contains("PlatesAndBarSettingsView()"))
        let yoga = try source("Cadence/Cadence/App/PhoneScreenshotCatalogYoga.swift")
        #expect(yoga.contains("YogaStartView(onFinish:"))
    }

    @Test func phoneScreenshotCatalogCoversProgressDetails() throws {
        let catalog = try source("Cadence/Cadence/App/PhoneScreenshotCatalog.swift")
        let content = try source("Cadence/Cadence/App/PhoneScreenshotCatalogContent.swift")
        let renderers = try source("Cadence/Cadence/App/PhoneScreenshotCatalogCoachProgress.swift")
        for item in [
            ("ProgStrengthDetailView", "progStrengthDetailView"),
            ("ProgRecordsDetailView", "progRecordsDetailView"),
            ("ProgConsistencyDetailView", "progConsistencyDetailView"),
            ("ProgVolumeDetailView", "progVolumeDetailView"),
            ("ProgMusclesDetailView", "progMusclesDetailView"),
            ("ProgTestsDetailView", "progTestsDetailView")
        ] {
            #expect(catalog.contains("case \(item.1) = \"\(item.0)\""))
            #expect(content.contains(".\(item.1)"))
            #expect(renderers.contains("case .\(item.1):"))
        }
    }

    // MARK: Localisation (SPEC §6 phase 6)

    @Test func redesignCopyLivesInThePhoneCatalog() throws {
        let phone = try source("Cadence/Cadence/Localizable.xcstrings")
        for key in [
            "TODAY’S WORKOUT", "Strength routines", "Yoga routines",
            "Empty workout", "Repeat last workout", "Search exercises",
            "Minimize workout", "Finish workout", "Set type",
            "Plates, each side", "Last time", "Got it",
            "This week", "Why this workout", "Muscle balance",
            "Heart rate", "Rest timer",
            "Start set %lld", "TIME", "LAPS", "DISTANCE", "POSES",
            "AVG PACE", "Loading exercise…", "Current set", "Planned set"
        ] {
            #expect(phone.contains("\"\(key)\""), "phone catalog missing \(key)")
        }
    }
}
