import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressAnalyticsView {
    @ViewBuilder
    func progressDetailDestination(_ route: ProgressDetailRoute) -> some View {
        switch route {
        case .strength:
            ProgStrengthDetailView(
                data: preparedStrengthData,
                selectedNames: $selectedStrengthNames,
                unit: settings.unit,
                onAddLift: addLift,
                onSelectSection: openProgressSection,
                extraCards: {
                    intensityCard
                    effortCard
                    readinessCard
                })
        case .records:
            ProgRecordsDetailView(
                events: preparedPREvents,
                unit: settings.unit,
                onSelectSection: openProgressSection)
        case .consistency:
            ProgConsistencyDetailView(
                sessionDates: progressHistory.consistencyDates,
                onSelectSection: openProgressSection)
        case .weeklyVolume:
            ProgVolumeDetailView(
                rows: progressVolumeRows,
                experience: settings.experienceLevel,
                onSelectSection: openProgressSection)
        case .muscles:
            ProgMusclesDetailView(
                rows: progressVolumeRows,
                setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
                muscleHistory: preparedMuscleHistory,
                unit: settings.unit,
                onFindBackExercise: openFindBackExercise,
                onSelectSection: openProgressSection)
        case .tests:
            ProgTestsDetailView(
                facts: preparedFacts,
                assessmentSummaries: progressHistory.assessmentSummaries,
                unit: settings.unit,
                onSelectSection: openProgressSection)
        case .history:
            HistoryView(path: $path)
        case .endurance:
            EnduranceView()
        }
    }

    /// Runs, rides and swims have a page of their own.
    var enduranceRow: some View {
        Button {
            Haptics.selection()
            path.append(ProgressDetailRoute.endurance)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Distance and races")
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text("Weekly distance, race plans, best times, shoes, Garmin and Strava import")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(CadenceTheme.cardInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius, style: .continuous))
        .accessibilityIdentifier("progress.endurance")
    }

    func openProgressSection(_ question: ProgressQuestion) {
        let route: ProgressDetailRoute
        switch question {
        case .strengthOverTime, .intensity, .effort, .readiness:
            route = .strength
        case .personalRecords:
            route = .records
        case .consistency:
            route = .consistency
        case .tests:
            route = .tests
        case .workoutHistory, .observations:
            route = .strength
        }
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    func openFindBackExercise() {
        Haptics.selection()
        rootTabSelection.wrappedValue = .search
        // The Find tab mounts lazily on the selection change; post after it
        // exists so the search query is not dropped on a cold Progress → Find jump.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            NotificationCenter.default.post(name: .cadenceFindExerciseSearch,
                                            object: String(localized: "back"))
        }
    }
}

struct ProgressDetailScaffold<Content: View>: View {
    let title: String
    let subtitle: String?
    let current: ProgressQuestion?
    let onSelectSection: (ProgressQuestion) -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: title)
                            .cadenceFont(.screenTitle)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let subtitle, !subtitle.isEmpty {
                            Text(verbatim: subtitle)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    content()
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceCircleButton(systemImage: "chevron.left",
                                    label: "Back",
                                    accessibilityIdentifier: "progress.detail.back") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                ProgressDetailSectionMenu(current: current,
                                          onSelect: onSelectSection)
            }
        }
    }
}

// MARK: - Strength

struct ProgStrengthDetailView<ExtraCards: View>: View {
    let data: StrengthProgressChartData?
    @Binding var selectedNames: Set<String>
    let unit: MeasurementUnitPreference
    let onAddLift: (String) -> Void
    let onSelectSection: (ProgressQuestion) -> Void
    let extraCards: () -> ExtraCards
    @State private var months = 3

    init(data: StrengthProgressChartData?,
         selectedNames: Binding<Set<String>>,
         unit: MeasurementUnitPreference,
         onAddLift: @escaping (String) -> Void,
         onSelectSection: @escaping (ProgressQuestion) -> Void,
         @ViewBuilder extraCards: @escaping () -> ExtraCards) {
        self.data = data
        self._selectedNames = selectedNames
        self.unit = unit
        self.onAddLift = onAddLift
        self.onSelectSection = onSelectSection
        self.extraCards = extraCards
    }

    private var primarySeries: E1RMSeries? {
        guard let data else { return nil }
        return data.series.first {
            selectedNames.isEmpty || selectedNames.contains($0.exercise)
        } ?? data.series.first
    }

    private var filteredData: StrengthProgressChartData? {
        guard let data else { return nil }
        return RedesignProgressPresenter.filtered(data, months: months)
    }

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Strength"),
            subtitle: nil,
            current: .strengthOverTime,
            onSelectSection: onSelectSection
        ) {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                if let headline = RedesignProgressPresenter.strengthHeadline(
                    series: primarySeries, unit: unit) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(headline.exerciseName)
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text("ESTIMATED 1RM")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(verbatim: headline.valueText)
                                .cadenceFont(.display)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Text(verbatim: headline.unitText)
                                .cadenceFont(.title)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        if let delta = headline.deltaText {
                            Text(verbatim: delta)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.strength)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let filteredData {
                    ProgressStrengthChartView(data: filteredData,
                                              unit: unit,
                                              selectedNames: $selectedNames,
                                              onAddLift: onAddLift)
                        .cadenceCard()
                }
                CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                    rangeChip("1M", value: 1)
                    rangeChip("3M", value: 3)
                    rangeChip("1Y", value: 12)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                extraCards()
            }
        }
    }

    private func rangeChip(_ title: String, value: Int) -> some View {
        CadenceFilterPill(title: title, isSelected: months == value) {
            months = value
        }
        .accessibilityIdentifier("progress.strength.range.\(title)")
    }
}

// MARK: - Records

struct ProgRecordsDetailView: View {
    let events: [PREvent]
    let unit: MeasurementUnitPreference
    let onSelectSection: (ProgressQuestion) -> Void

    private var latest: [PREvent] {
        RedesignProgressPresenter.latestRecords(events)
    }

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Records"),
            subtitle: String(localized: "Estimated 1RM"),
            current: .personalRecords,
            onSelectSection: onSelectSection
        ) {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                if latest.isEmpty {
                    Text("Log working sets and every time you beat an all-time best it lands here.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .cadenceCard()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(latest.enumerated()), id: \.element.id) { index, event in
                            latestRow(event)
                            if index < latest.count - 1 {
                                Divider().padding(.leading, 52)
                            }
                        }
                    }
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                }
                PRTimelineView(events: events)
            }
        }
    }

    private func latestRow(_ event: PREvent) -> some View {
        let row = PRTimelinePresenter.row(for: event, unit: unit)
        return HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: "trophy")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.strength)
                .frame(width: 28, height: 28)
                .background(CadenceTheme.strength.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.exerciseName.localizedExerciseName)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text(verbatim: row.dateLabel)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer(minLength: 8)
            Text(verbatim: row.valueLabel)
                .cadenceFont(.bodySemibold)
                .monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("progress.records.\(event.exerciseName)")
    }
}

// MARK: - Consistency

struct ProgConsistencyDetailView: View {
    let sessionDates: [Date]
    let onSelectSection: (ProgressQuestion) -> Void

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Consistency"),
            subtitle: RedesignProgressPresenter.consistencySubtitle,
            current: .consistency,
            onSelectSection: onSelectSection
        ) {
            ConsistencyHeatmapView(sessionDates: sessionDates, weeks: 5, showsHeader: false)
        }
    }
}
