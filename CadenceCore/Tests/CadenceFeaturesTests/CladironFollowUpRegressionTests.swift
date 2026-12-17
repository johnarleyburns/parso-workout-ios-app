import Foundation
import Testing

/// Regression guards for the Cladiron follow-up: Watch set-entry fallback,
/// cardio setup goals, planned-workout detail actions, phone set editor and
/// summary polish, and Find's expand-all coverage.
struct CladironFollowUpRegressionTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func watchSetEntryTriesFullThenCompactThenScroll() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("ViewThatFits(in: .vertical)"))
        let full = try #require(keypad.range(of: "bodyContent(card, isCompact: false)"))
        let compact = try #require(keypad.range(of: "bodyContent(card, isCompact: true)"))
        #expect(full.lowerBound < compact.lowerBound)
        #expect(!keypad.contains("pinnedColumn"))
        #expect(keypad.contains("ToolbarItem(placement: .bottomBar)"))

        let bodyStart = try #require(keypad.range(of: "private func bodyContent"))
        let actionsStart = try #require(keypad.range(of: "private func toolbarActions"))
        let body = String(keypad[bodyStart.lowerBound..<actionsStart.lowerBound])
        #expect(body.contains("if !isCompact, let last = card.lastTimeText"))
        let sheetStart = try #require(keypad.range(of: ".sheet(isPresented: $showingExerciseInfo)"))
        let tail = String(keypad[sheetStart.lowerBound...])
        #expect(tail.contains("watchSet.info.lastTime"))
        #expect(tail.contains("if let last = card.lastTimeText"))
    }

    @Test func watchSetEntryUsesLocalizedRepsUnitAndCompletedOrdinal() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("String(localized: \"reps\")"))
        #expect(!keypad.contains("\"rps\""))
        let policy = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WorkoutLayoutPolicy.swift")
        #expect(policy.contains("completed < plannedWorkingSets"))
        #expect(policy.contains("return completed > 0 ? .completed(completed) : nil"))
    }

    @Test func watchCardioSetupOffersGoalOptionsAndKeepsStartLabels() throws {
        let setup = try watch("WatchCardioSetupView.swift")
        #expect(setup.contains("goalOptions"))
        #expect(setup.contains("watch.cardio.goal.duration.none"))
        #expect(setup.contains("watch.cardio.goal.duration."))
        #expect(setup.contains("watch.cardio.goal.zone.none"))
        #expect(setup.contains("watch.cardio.goal.zone."))
        #expect(setup.contains("plannedDurationSeconds: goalDurationSeconds"))
        #expect(setup.contains("targetZone: goalZone"))
        #expect(setup.contains("goalDurationSeconds = plannedDurationSeconds"))
        #expect(setup.contains("goalZone = targetZone"))
        #expect(setup.contains("Text(\"Goal\")"))
        #expect(setup.contains("Text(\"Duration\")"))
        #expect(setup.contains("Text(\"Zone\")"))
    }

    @Test func watchPlannedWorkoutDetailShowsPrescriptionAndStart() throws {
        let detail = try watch("WatchWorkoutSummaryViews.swift")
        #expect(detail.contains("watch.plannedDetail.start"))
        #expect(detail.contains("planPayload?.strength?.prescriptions"))
        #expect(detail.contains("exerciseRow(name: prescription.exerciseName"))
        #expect(detail.contains("Finish your current workout first."))
        #expect(detail.contains("onStartPlanned"))
    }

    @Test func watchQuickCardioFailureStopsAndOffersRetry() throws {
        let start = try watch("WatchHomeStartControls.swift")
        #expect(start.contains("let onStart: () -> String?"))
        #expect(start.contains("Button(\"Try Again\")"))
        #expect(start.contains("watch.quickCardio.retry"))
        #expect(!start.contains("repeatForever"))
        let root = try watch("WatchRootView.swift")
        #expect(!root.contains("quickCardioDestination:"))
        let navigation = try watch("WatchHomeStartControls.swift")
        #expect(navigation.contains("case .quickCardio:\n            cardioDestination(.other)"))
        let cardio = try watch("WatchRootView+CardioStart.swift")
        #expect(cardio.contains("func startQuickCardioFromHome() -> String?"))
    }

    @Test func watchCitationCardUsesReadableOrderAndAccessibleLink() throws {
        let kit = try watch("WatchKitComponents.swift")
        let title = try #require(kit.range(of: "Text(citation.title)"))
        let authors = try #require(kit.range(of: "Text(verbatim: citation.authors)"))
        let year = try #require(kit.range(of: "Text(verbatim: \"\\(citation.year) · \\(citation.source)\")"))
        let link = try #require(kit.range(of: "Link(destination: url)"))
        #expect(title.lowerBound < authors.lowerBound)
        #expect(authors.lowerBound < year.lowerBound)
        #expect(year.lowerBound < link.lowerBound)
        #expect(kit.contains("Label(\"Open source\", systemImage: \"safari\")"))
        #expect(kit.contains(".accessibilityElement(children: .contain)"))
    }

    @Test func watchYogaPlayerKeepsCueAndNextPoseUnclipped() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(!player.contains("lineLimit(2)"))
        #expect(player.contains("sideLabel(step.side)"))
        #expect(player.contains("String(localized: \"Left\")"))
        #expect(player.contains("String(localized: \"Right\")"))
        #expect(player.contains("String(localized: \"Both\")"))
    }

    @Test func phoneSetEditorShowsRIRWrapsChipsAndGuardsDismissal() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
        let panels = try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Panels.swift")
        #expect(editor.contains("config.effortMode == .rpe || config.effortMode == .rir"))
        #expect(panels.contains("draft.effortMode == .rir ? String(localized: \"RIR\") : String(localized: \"RPE\")"))
        #expect(editor.contains(".interactiveDismissDisabled(hasUnsavedChanges)"))
        #expect(editor.contains("CadenceFlowLayout"))
        #expect(!editor.contains("ScrollViewReader"))
        #expect(editor.contains(".navigationTitle(Text(\"\\(config.exerciseName.localizedExerciseName) · \\(config.setNumberText)\"))"))
        #expect(editor.contains(".frame(width: 44, height: 44)"))
        #expect(editor.contains("DashboardLayoutPolicy.centeredMaxWidth"))
        #expect(!editor.contains("lineLimit(2)"))
    }

    @Test func phoneSummaryUsesAdaptiveMetricsGridAndFullExerciseList() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        let strength = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Strength.swift")
        #expect(summary.contains("ViewThatFits(in: .horizontal)"))
        #expect(summary.contains("let metrics = summaryMetrics"))
        #expect(summary.contains("CadenceTheme.raisedSurface"))
        #expect(!summary.contains(".lineLimit(2)"))
        #expect(!strength.contains("DisclosureGroup"))
        #expect(strength.contains("ForEach(data.exercises"))
        #expect(strength.contains("var summaryMetrics:"))
        let duration = try position(of: "String(localized: \"Duration\")", in: strength)
        let sets = try position(of: "String(localized: \"Sets\")", in: strength)
        #expect(duration < sets)
    }

    @Test func findExpandAllIncludesMuscleOnlyRows() throws {
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        #expect(picker.contains("entries.filter(hasExpandableDetail)"))
        #expect(picker.contains("catalog.entries.filter(hasExpandableDetail)"))
        #expect(picker.contains("hasPhoto(entry)"))
        #expect(picker.contains("!entry.directMuscleGroups.isEmpty"))
        #expect(picker.contains("!entry.indirectMuscleGroups.isEmpty"))
        let row = try source("Cadence/Cadence/Features/Shared/ExercisePhotoExpansionRow.swift")
        #expect(row.contains("hasDetail"))
    }

    @Test func historyCoalescesSaveNotificationRefreshes() throws {
        let history = try source("Cadence/Cadence/Features/History/HistoryView.swift")
        #expect(history.contains("saveRefreshTask"))
        #expect(history.contains("scheduleRefresh()"))
        #expect(history.contains("Task.sleep(for: .milliseconds(150))"))
        #expect(history.contains(".onDisappear"))
    }

    @Test func statusHeaderWrapsAndLocalizesPausedAccessibility() throws {
        let status = try source("Cadence/Cadence/Features/Train/SessionView+StatusHeader.swift")
        #expect(!status.contains("lineLimit(2)"))
        #expect(status.contains("String(localized: \"Paused\")"))
        #expect(!status.contains("\", paused\""))
        let header = try source("Cadence/Cadence/Features/Shared/WorkoutElapsedHeader.swift")
        #expect(header.contains("String(localized: \"Paused\")"))
        #expect(!header.contains("\", paused\""))
    }

    private func position(of needle: String, in haystack: String) throws -> Int {
        let range = try #require(haystack.range(of: needle))
        return haystack.distance(from: haystack.startIndex, to: range.lowerBound)
    }
}
