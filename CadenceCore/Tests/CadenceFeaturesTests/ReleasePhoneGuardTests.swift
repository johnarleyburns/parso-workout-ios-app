import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Structural and policy guards for the phone field bugfix batch.
struct ReleasePhoneGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func scheduleSectionHasCustomPillRoundedDefaultAndFullSizeWeekdayChecks() throws {
        let section = try source("Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift")
        let weekday = try source("Cadence/Cadence/Features/Calendar/ScheduleWeekdayCheckbox.swift")
        #expect(section.contains("ScheduledWorkoutDefaults.defaultDate()"))
        #expect(section.contains("schedule.duration.custom"))
        #expect(section.contains("Custom minutes"))
        #expect(section.contains("durationChoice"))
        #expect(section.contains("hasDurationEstimate"))
        #expect(section.contains("ScheduledWorkoutDefaults.durationChoice"))
        #expect(section.contains("durationPill"))
        #expect(weekday.contains("Image(systemName: isSelected ? \"checkmark.square.fill\" : \"square\")"))
        #expect(weekday.contains(".cadenceFont(.bodySemibold)"))
        #expect(weekday.contains("minWidth: 44, minHeight: 44"))
        #expect(!weekday.contains(".font(CadenceType.captionSemibold)\n                Text(symbol)"))
    }

    @Test func scheduleCallersPassEstimateAvailability() throws {
        let callers = [
            ("Cadence/Cadence/Features/Library/RoutineDetailView.swift", true),
            ("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift", true),
            ("Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift", true),
            ("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Volume.swift", true),
            ("Cadence/Cadence/Features/Home/WorkoutForYouModalityView.swift", true),
            ("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift", true),
            ("Cadence/Cadence/Features/Intervals/IntervalSetupView.swift", true),
            ("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift", true),
            ("Cadence/Cadence/Features/Cardio/CardioLogViews.swift", true),
            ("Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift", true),
        ]
        for (path, expected) in callers {
            let text = try source(path)
            #expect(text.contains("hasDurationEstimate:") == expected, "\(path)")
        }
    }

    @Test func calendarEditShowsAndEditsFullWorkoutAndRefreshesName() throws {
        let edit = try source("Cadence/Cadence/Features/Calendar/CalendarEditScheduleView.swift")
        #expect(edit.contains("CalendarEditableWorkout"))
        #expect(edit.contains("CalendarWorkoutContentEditor"))
        #expect(edit.contains("calendar.edit.name"))
        #expect(edit.contains("TextField(\"Workout name\""))
        #expect(edit.contains("calendar.edit.workout"))
        #expect(edit.contains("ScheduleWorkoutSection("))
        #expect(edit.contains("existingRecordID: recordID"))
        #expect(edit.contains("payloadData: draftPayloadData"))
        #expect(edit.contains("title: draftTitle"))
        #expect(edit.contains("forcedOn: true"))
        #expect(!edit.contains(".background(.background.secondary"))
        #expect(edit.contains("ScheduledWorkoutStore.cancel"))

        let content = try source("Cadence/Cadence/Features/Calendar/CalendarWorkoutContentEditor.swift")
        #expect(content.contains("CalendarStrengthWorkoutEditor"))
        #expect(content.contains("CalendarCardioWorkoutEditor"))
        #expect(content.contains("CalendarYogaWorkoutEditor"))
        #expect(content.contains("calendar.edit.addExercise"))
        #expect(content.contains("calendar.edit.addSet"))
        #expect(content.contains("calendar.edit.cardioType"))
        #expect(content.contains("calendar.edit.hold"))
        #expect(!content.contains(".background(.background.secondary"))

        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(calendar.contains("scheduleRefreshToken"))
        #expect(calendar.contains(".onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutChanged))"))
        #expect(calendar.contains(".onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutCreated))"))
        #expect(calendar.contains("ScheduledWorkoutDefaults.defaultDate"))
    }

    @Test func customRoutineEditHasNoExtraEditButtonAndHidesStartAndSchedule() throws {
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
            + "\n" + source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(!editor.contains("CadenceToolbarEditButton"))
        #expect(editor.contains("RoutineReorderRow"))
        #expect(editor.contains("routineEditor.moveUp."))
        #expect(editor.contains("routineEditor.moveDown."))
        #expect(editor.contains("if editingID == nil {\n                    routineScheduleSection"))
        #expect(editor.contains("if !scheduleOnly, editingID == nil, let onStart"))
        #expect(editor.contains("syncExistingSchedule"))
        let schedule = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(schedule.contains("ScheduledWorkoutStore.updateSchedules"))
        #expect(schedule.contains("scheduledWorkoutChanged"))
        let detail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        #expect(detail.contains("CustomRoutineFactory.planIDPrefix"))
        #expect(detail.contains("customRoutineID: scheduleRoutineID"))

        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift")
        #expect(!yoga.contains("CadenceToolbarEditButton"))
        #expect(yoga.contains("RoutineReorderRow"))
        #expect(yoga.contains("yogaBuilder.moveUp."))
        #expect(yoga.contains("yogaBuilder.moveDown."))
        #expect(yoga.contains("if editingID == nil {\n                    Section"))
        #expect(yoga.contains("if !scheduleOnly, editingID == nil"))
        #expect(yoga.contains("ScheduledWorkoutStore.updateSchedules"))

        let reorder = try source("Cadence/Cadence/Features/Shared/RoutineReorderRow.swift")
        #expect(reorder.contains("chevron.up"))
        #expect(reorder.contains("chevron.down"))
        #expect(reorder.contains("Move up"))
        #expect(reorder.contains("Move down"))
    }

    @Test func homeResumeUsesTheExplicitResumeAction() throws {
        let actions = try source("Cadence/Cadence/Features/Home/HomeView+Actions.swift")
        #expect(actions.contains("active.resumeFromHome(session"))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("resumeWeekSession(session)"))
        #expect(!content.contains("active.present()\n                    } label: {\n                        Label(\"Resume workout\""))
        let model = try source("CadenceCore/Sources/CadencePhoneFeatures/ActiveWorkoutModel.swift")
        #expect(model.contains("public func resumeFromHome("))
        #expect(model.contains("recordActivityAutoResume(now: now)"))
    }

    @Test func layoutCardsAreRemovedFromExercisesAndSchedule() throws {
        let routine = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        let scheduleStart = try #require(routine.range(of: "ScheduleWorkoutSection("))
        let scheduleTail = String(routine[scheduleStart.lowerBound...])
        #expect(!scheduleTail.prefix(700).contains(".background(.background.secondary"))
        #expect(!routine.contains(".padding()\n        .background(.background.secondary"))
        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(!editing.contains(".workoutPlanRowCard()"))
        let volume = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Volume.swift")
        #expect(!volume.contains(".background(.background.secondary"))
        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift")
        #expect(!yoga.contains(".background(.background.secondary"))
        let modality = try source("Cadence/Cadence/Features/Home/WorkoutForYouModalityView.swift")
        let modalitySchedule = try #require(modality.range(of: "ScheduleWorkoutSection("))
        let modalityTail = String(modality[modalitySchedule.lowerBound...])
        #expect(!modalityTail.prefix(700).contains(".background(.background.secondary"))
    }

    @Test func recommendedCardReasonWrapsWithoutTruncation() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(card.contains("home.recommendedForYou.reason"))
        #expect(!card.contains(".lineLimit(2)"))
        #expect(!card.contains(".truncationMode(.tail)"))
        #expect(card.contains(".fixedSize(horizontal: false, vertical: true)"))
        #expect(card.contains("LayoutMetrics.recommendedCardHeight"))
    }

    @Test func observationsFullPageExpandsEverySuggestionWithoutToggle() throws {
        let first = HomeSuggestion(id: "a", category: .progress, title: "A", message: "mA",
                                   citationID: nil, sourceClaimKey: "a", priority: 1, confidence: 3)
        let second = HomeSuggestion(id: "b", category: .progress, title: "B", message: "mB",
                                    citationID: nil, sourceClaimKey: "b", priority: 2, confidence: 3)
        let blocks = ObservationsPresenter.blocks(suggestions: [first, second],
                                                  expanded: false, allExpanded: true)
        #expect(blocks == [.heading, .suggestion(first), .suggestion(second)])
        let collapsed = ObservationsPresenter.blocks(suggestions: [first, second],
                                                     expanded: false)
        #expect(collapsed.contains(.showMore(expanded: false)))

        let section = try source("Cadence/Cadence/Features/Shared/ObservationsSection.swift")
        #expect(section.contains("var allExpanded: Bool = false"))
        #expect(section.contains("allExpanded: allExpanded"))
        let bar = try source("Cadence/Cadence/Features/Home/HomeObservationsBar.swift")
        #expect(bar.contains("allExpanded: true"))
    }

    @Test func newVisibleStringsAreLocalizedInPhoneAndWatchCatalogs() throws {
        let phone = try source("Cadence/Cadence/Localizable.xcstrings")
        for key in ["Custom minutes", "Move up", "Move down", "Remove set",
                    "This workout could not be read.", "Workout name"] {
            #expect(phone.contains("\"\(key)\""), "missing phone key \(key)")
        }
        let watch = try source("Cadence/Cadence Watch App Watch App/Localizable.xcstrings")
        #expect(watch.contains("\"Dismiss\""))
    }
}
