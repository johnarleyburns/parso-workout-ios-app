import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Phase 5 of the iPhone/iPad redesign (SPEC §4.10, §4.11, §4.13, §4.14):
/// presentation logic for Calendar/DayDetail/Schedule, the Progress root and
/// details, Find, Settings, and the exercise detail page. Rendered layout is
/// verified on device; these cover the pure decisions behind those screens
/// without changing any existing engine, model, or service.
struct RedesignPhase5Tests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 1
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      _ hour: Int = 9, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    private func occurrence(kind: RoutineReferenceKind?,
                            title: String = "Workout",
                            minutes: Int = 34,
                            on day: Date? = nil,
                            status: ScheduleOccurrenceStatus = .scheduled)
        -> ScheduledWorkoutOccurrence {
        let reference = kind.map { RoutineReference(kind: $0, identifier: "id") }
        return ScheduledWorkoutOccurrence(
            recordID: UUID(),
            date: day ?? date(2026, 12, 18),
            title: title,
            durationMinutes: minutes,
            isRepeating: false,
            occurrenceDayKey: "2026-12-18",
            status: status,
            routineReference: reference)
    }

    // MARK: Calendar (SPEC §4.10)

    @Test func calendarMapsOccurrencesToActivityColorsAndDurationRows() {
        #expect(RedesignCalendarPresenter.activity(for: occurrence(kind: .strengthBuiltIn)) == .strength)
        #expect(RedesignCalendarPresenter.activity(for: occurrence(kind: .strengthCustom)) == .strength)
        #expect(RedesignCalendarPresenter.activity(for: occurrence(kind: .yogaBuiltIn)) == .yoga)
        #expect(RedesignCalendarPresenter.activity(for: occurrence(kind: .cardio)) == .cardio)
        #expect(RedesignCalendarPresenter.activity(for: occurrence(kind: nil)) == .other)

        let row = RedesignCalendarPresenter.agendaRow(
            for: occurrence(kind: .strengthBuiltIn, title: "Upper Strength", minutes: 34))
        #expect(row.title == "Upper Strength")
        #expect(row.durationText == "34 min")
        #expect(row.activity == .strength)
        #expect(row.isRepeating == false)
    }

    @Test func calendarDayMarkersAreUniqueAndOrdered() {
        let markers = RedesignCalendarPresenter.activities(for: [
            occurrence(kind: .yogaBuiltIn),
            occurrence(kind: .cardio),
            occurrence(kind: .strengthBuiltIn),
            occurrence(kind: .cardio)
        ])
        #expect(markers == [.strength, .cardio, .yoga])
    }

    @Test func calendarDayHeaderAndMonthTitleUseTheMockupFormatting() {
        let header = RedesignCalendarPresenter.dayHeader(
            for: date(2026, 12, 18), calendar: calendar, locale: Locale(identifier: "en_US"))
        #expect(header == "FRI, DEC 18")
        #expect(RedesignCalendarPresenter.durationText(minutes: 30) == "30 min")
        #expect(RedesignCalendarPresenter.durationText(minutes: 0) == "1 min")
    }

    // MARK: Schedule (SPEC §4.10)

    @Test func scheduleSegmentsAndSummariesMatchTheMockupCopy() {
        #expect(RedesignSchedulePresenter.kinds.map(\.title) == ["Strength", "Yoga", "Cardio"])
        #expect(RedesignSchedulePresenter.repeatSummary(isRepeating: false, weekdays: []) == "Never")
        #expect(RedesignSchedulePresenter.repeatSummary(isRepeating: true, weekdays: []) == "Never")
        let summary = RedesignSchedulePresenter.dateSummary(
            date(2026, 12, 20), calendar: calendar, locale: Locale(identifier: "en_US"))
        #expect(summary == "Sun, Dec 20")
    }

    @Test func scheduleChoicesFreezeExistingStrengthYogaAndCardioPayloads() throws {
        let plan = try #require(WorkoutRoutineCatalog.all.first?.plans.first)
        let strength = try #require(RedesignSchedulePresenter.strengthChoice(
            plan: plan, unit: .kilograms, warmupMinutes: 5, cooldownMinutes: 5))
        #expect(strength.kind == .strength)
        #expect(strength.title == plan.name)
        let decodedStrength = try ScheduledWorkoutStore.decode(
            strength.payloadData, version: strength.payloadVersion)
        #expect(decodedStrength.title == plan.name)

        let cardio = try #require(RedesignSchedulePresenter.cardioChoice(
            type: .run, title: "Easy run", estimateMinutes: 30))
        #expect(cardio.kind == .cardio)
        #expect(cardio.defaultDurationMinutes == 30)
        #expect(cardio.hasDurationEstimate)
        #expect(try ScheduledWorkoutStore.decodeCardioType(
            cardio.payloadData, version: cardio.payloadVersion) == .run)

        let yogaPlan = YogaRoutinePlan(id: "test-flow", title: "Morning flow",
                                       summary: "", level: "beginner", steps: [])
        let yoga = try #require(RedesignSchedulePresenter.yogaChoice(plan: yogaPlan))
        #expect(yoga.kind == .yoga)
        #expect(try ScheduledWorkoutStore.decodePayload(
            yoga.payloadData, version: yoga.payloadVersion).isYoga)
    }

    // MARK: Progress (SPEC §4.11)

    @Test func progressRootListsTheSixSectionsInOrderWithExactTitles() {
        let rows = RedesignProgressPresenter.rows()
        #expect(rows.map(\.title) == [
            "Strength", "Records", "Consistency", "Weekly volume", "Muscles", "Tests"
        ])
        #expect(rows.map(\.section) == [
            .strength, .records, .consistency, .weeklyVolume, .muscles, .tests
        ])
        #expect(rows.allSatisfy { !$0.accessibilityIdentifier.isEmpty })
        #expect(!rows.contains { $0.title.localizedCaseInsensitiveContains("streak") })
    }

    @Test func progressRootRowsCarryExistingSupportingValues() {
        let rows = RedesignProgressPresenter.rows(
            strength: "+4 kg in 3 months",
            records: "New today",
            muscles: "Back is behind")
        #expect(rows.first { $0.section == .strength }?.value == "+4 kg in 3 months")
        #expect(rows.first { $0.section == .records }?.value == "New today")
        #expect(rows.first { $0.section == .muscles }?.value == "Back is behind")
        #expect(rows.first { $0.section == .tests }?.value == nil)
    }

    @Test func progressRecordsKeepLatestRecordPerExerciseNewestFirst() {
        let events = [
            PREvent(exerciseName: "Bench Press", date: date(2026, 12, 1),
                    kind: .e1RM, value: 100, reps: 5, weightKg: 90, previous: nil),
            PREvent(exerciseName: "Bench Press", date: date(2026, 12, 18),
                    kind: .e1RM, value: 104, reps: 5, weightKg: 92, previous: 100),
            PREvent(exerciseName: "Barbell Row", date: date(2026, 12, 11),
                    kind: .e1RM, value: 82, reps: 8, weightKg: 70, previous: nil)
        ]
        let latest = RedesignProgressPresenter.latestRecords(events)
        #expect(latest.map(\.exerciseName) == ["Bench Press", "Barbell Row"])
        #expect(latest.first?.value == 104)
        let today = RedesignProgressPresenter.recordsValue(
            events: events, now: date(2026, 12, 18, 18), calendar: calendar)
        #expect(today == "New today")
        let yesterday = RedesignProgressPresenter.recordsValue(
            events: events, now: date(2026, 12, 19, 18), calendar: calendar)
        #expect(yesterday == nil)
    }

    @Test func progressTimeframeFiltersChartPointsWithoutChangingTheEngine() {
        let points = [
            E1RMPoint(weekStart: date(2026, 8, 1), e1rm: 90),
            E1RMPoint(weekStart: date(2026, 9, 25), e1rm: 95),
            E1RMPoint(weekStart: date(2026, 11, 25), e1rm: 100),
            E1RMPoint(weekStart: date(2026, 12, 15), e1rm: 104)
        ]
        let series = E1RMSeries(exercise: "Bench Press", points: points)
        let data = StrengthProgressChartData(series: [series])
        let month = RedesignProgressPresenter.filtered(
            data, months: 1, now: date(2026, 12, 20), calendar: calendar)
        #expect(month.series.first?.points.map(\.e1rm) == [100, 104])
        let three = RedesignProgressPresenter.filtered(
            data, months: 3, now: date(2026, 12, 20), calendar: calendar)
        #expect(three.series.first?.points.map(\.e1rm) == [95, 100, 104])
    }

    @Test func progressStrengthHeadlineFormatsTheExistingSeriesValue() {
        let series = E1RMSeries(exercise: "Bench Press", points: [
            E1RMPoint(weekStart: date(2026, 9, 1), e1rm: 100),
            E1RMPoint(weekStart: date(2026, 12, 1), e1rm: 104)
        ])
        let headline = RedesignProgressPresenter.strengthHeadline(
            series: series, unit: .kilograms)
        #expect(headline?.exerciseName == "Bench Press")
        #expect(headline?.valueText == "104")
        #expect(headline?.unitText == "kg")
        #expect(headline?.deltaText == "+4 kg in 3 months")
        #expect(RedesignProgressPresenter.strengthHeadline(series: nil, unit: .kilograms) == nil)
    }

    @Test func progressVolumeAndMuscleRowsUseExistingLandmarksAndGoals() {
        let rows = HomeDashboardPresenter.volumeRows(
            setsByGroup: [.chest: 10, .lats: 6, .quadriceps: 4],
            tracked: [.chest, .lats, .quadriceps])
        #expect(RedesignProgressPresenter.volumeStatus(for: .productive) == "In range")
        #expect(RedesignProgressPresenter.volumeStatus(for: .belowMinimum) == "Below range")
        #expect(RedesignProgressPresenter.volumeStatus(for: .aboveMaximum) == "Above range")

        let muscleRows = RedesignProgressPresenter.muscleRows(rows: rows, goal: 10)
        #expect(muscleRows.first { $0.group == .chest }?.value == "10/10")
        #expect(muscleRows.first { $0.group == .lats }?.value == "6/10")
        #expect(muscleRows.first { $0.group == .quadriceps }?.isBehind == true)
        #expect(muscleRows.first { $0.group == .chest }?.isBehind == false)
        #expect(RedesignProgressPresenter.muscleBehindText(rows: rows, goal: 10) != nil)
    }

    @Test func progressTestsValueReflectsExistingRetestIndicator() {
        let due = AssessmentSummary(
            kind: .e1RM, exerciseName: "Bench Press", latest: 100,
            latestDate: date(2026, 10, 1), baseline: 90,
            baselineDate: date(2026, 8, 1), best: 100, count: 2)
        #expect(RedesignProgressPresenter.testsValue(dueForRetest: [due]) == "Re-test due")
        #expect(RedesignProgressPresenter.testsValue(dueForRetest: []) == nil)
    }

    @Test func progressConsistencySubtitleHasNoStreak() {
        #expect(RedesignProgressPresenter.consistencySubtitle == "Last 5 weeks")
        #expect(!RedesignProgressPresenter.consistencySubtitle.localizedCaseInsensitiveContains("streak"))
    }

    // MARK: Find (SPEC §4.13)

    @Test func findRootRowsUseDynamicCountsAndExactTitles() {
        let rows = RedesignFindPresenter.rows(
            exerciseCount: 938, poseCount: 340,
            strengthRoutineCount: 18, yogaRoutineCount: 12)
        #expect(rows.map(\.title) == [
            "Exercises", "Strength routines", "Poses", "Yoga routines"
        ])
        #expect(rows.map(\.value) == ["938", "18", "340", "12"])
        #expect(RedesignFindPresenter.poseCountText(340) == "340 poses")
        let pending = RedesignFindPresenter.rows(
            exerciseCount: nil, poseCount: nil,
            strengthRoutineCount: nil, yogaRoutineCount: nil)
        #expect(pending.map(\.value) == [nil, nil, nil, nil])
        #expect(RedesignFindPresenter.poseCountText(nil) == nil)
    }

    // MARK: Exercise detail (SPEC §4.13)

    @Test func exerciseDetailPillsAndHistoryUseExistingMuscleRoles() {
        let pills = RedesignExerciseDetailPresenter.musclePills(
            direct: [.lats], indirect: [.biceps, .lats])
        #expect(pills.main == ["Lats"])
        #expect(pills.helping == ["Biceps"])

        #expect(RedesignExerciseDetailPresenter.historyValue(latestDate: nil) == "Never")
        let history = RedesignExerciseDetailPresenter.historyValue(
            latestDate: date(2026, 12, 18), calendar: calendar,
            locale: Locale(identifier: "en_US"))
        #expect(history == "Dec 18")
    }

    // MARK: Settings (SPEC §4.14)

    @Test func settingsGroupsListEveryRowInTheMockupOrder() {
        #expect(RedesignSettingsPresenter.primaryRows.map(\.title) == [
            "Weekly goals", "Restrict equipment", "Training partners", "Coach says"
        ])
        #expect(RedesignSettingsPresenter.advancedRows.map(\.title) == [
            "Units and effort", "Plates and bar", "Heart rate sensors",
            "Apple Watch and Health", "Backup and export", "More"
        ])
        #expect(RedesignSettingsPresenter.advancedSectionTitle == "Advanced")
    }

    @Test func settingsSummariesReflectExistingPreferences() {
        #expect(RedesignSettingsPresenter.coachSaysValue(enabled: true) == "On")
        #expect(RedesignSettingsPresenter.coachSaysValue(enabled: false) == "Off")
        #expect(RedesignSettingsPresenter.unitsSummary(unit: .kilograms,
                                                       distanceUnit: .kilometers) == "kg · km")
        #expect(RedesignSettingsPresenter.unitsSummary(unit: .pounds,
                                                       distanceUnit: .miles) == "lb · mi")
        #expect(RedesignSettingsPresenter.moreSummary(
            prRule: .estimated1RM, formula: .epley, workoutSounds: true)
            == "PR rule, 1RM, sounds")
    }

    @Test func settingsMoreDestinationRetainsEveryExistingLowFrequencySetting() throws {
        let root = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        let advanced = try source("Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift")
        for token in [
            "WeeklyGoalsView()", "EquipmentRestrictionsView()",
            "TrainingPartnersSettingsSection()", "coachSaysEnabled",
            "UnitsAndEffortSettingsView()", "PlatesAndBarSettingsView()",
            "HRMSettingsView()", "AppleWatchAndHealthSettingsView()",
            "BackupRestoreCenterView()", "SettingsAdvancedView()"
        ] {
            #expect(root.contains(token), "missing \(token)")
        }
        #expect(!advanced.contains("TemplatesView"), "Saved Workouts is removed from Settings")
        for token in [
            "TransparencyCenterView()", "GarminFITImportSection",
            "ImportView()", "ExportView(", "AboutView()",
            "CustomExerciseListView()",
            "ExcludedExercisesView()", "CoachSaysStatusView()"
        ] {
            #expect(advanced.contains(token), "missing \(token)")
        }
    }

    @Test func settingsHasNoNewGlobalEffortPreferenceOrSetting() throws {
        // SPEC §4.14 lists RIR vs RPE under Units and effort, but the product
        // has no global effort preference; it is per-workout in Strength
        // Options/rest. The redesign must not invent a new setting.
        let root = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(!root.contains("settings.effortMode"))
        #expect(!root.contains("settings.rirOrRpe"))
    }

    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }
}
