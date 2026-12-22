import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// MARK: - Weekly volume

struct ProgVolumeDetailView: View {
    let rows: [HomeDashboardState.VolumeRow]
    let experience: ExperienceLevel
    let onSelectSection: (ProgressQuestion) -> Void

    private var trackedRows: [HomeDashboardState.VolumeRow] {
        HomeDashboardPresenter.sortedVolumeRows(rows.filter(\.isTracked))
    }

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Weekly volume"),
            subtitle: String(localized: "Sets per week"),
            current: nil,
            onSelectSection: onSelectSection
        ) {
            if trackedRows.isEmpty {
                Text("Log working sets to see weekly volume against your training ranges.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .cadenceCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(trackedRows.enumerated()), id: \.offset) { index, row in
                        volumeRow(row)
                        if index < trackedRows.count - 1 {
                            Divider().padding(.leading, CadenceTheme.cardInset)
                        }
                    }
                }
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
            }
        }
    }

    private func volumeRow(_ row: HomeDashboardState.VolumeRow) -> some View {
        let bands = VolumeLandmarks.bands(for: row.group, experience: experience)
        let zone = VolumeLandmarks.zone(sets: row.sets, for: row.group, experience: experience)
        let status = RedesignProgressPresenter.volumeStatus(for: row.zone)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(row.displayName)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: status)
                    .cadenceFont(.body)
                    .foregroundStyle(row.zone == .productive
                                     ? CadenceTheme.textSecondary : CadenceTheme.warning)
            }
            VolumeLandmarkBar(group: row.group, sets: row.sets, bands: bands,
                              zone: zone, showsLabels: false)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, CadenceTheme.rowVerticalPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.displayName): \(Format.sets(row.sets)) sets, \(status)")
        .accessibilityIdentifier("progress.volume.row.\(row.group.rawValue)")
    }
}

// MARK: - Muscles

struct ProgMusclesDetailView: View {
    let rows: [HomeDashboardState.VolumeRow]
    let setsPerMuscleGoal: Int
    let muscleHistory: [HomeMuscleHistory]
    let unit: MeasurementUnitPreference
    let onFindBackExercise: () -> Void
    let onSelectSection: (ProgressQuestion) -> Void
    @State private var selectedMuscle: MuscleGroup?

    private var muscleRows: [RedesignProgressMuscleRow] {
        RedesignProgressPresenter.muscleRows(rows: rows, goal: setsPerMuscleGoal)
    }

    private var behindText: String? {
        RedesignProgressPresenter.muscleBehindText(rows: rows, goal: setsPerMuscleGoal)
    }

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Muscles"),
            subtitle: String(localized: "Sets this week"),
            current: nil,
            onSelectSection: onSelectSection
        ) {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                mapCard
                if !muscleRows.isEmpty {
                    rowsCard
                }
                CadencePrimaryButton(title: "Find a back exercise",
                                     tint: CadenceTheme.strength) {
                    onFindBackExercise()
                }
                .accessibilityIdentifier("progress.muscles.findBack")
            }
        }
        .sheet(item: $selectedMuscle) { group in
            let cached = muscleHistory.first(where: { $0.group == group })
            let row = rows.first(where: { $0.group == group })
            HomeMuscleDetailSheet(
                history: HomeMuscleHistory(
                    group: group,
                    displayName: cached?.displayName ?? group.displayName,
                    creditedSets: cached?.creditedSets ?? row?.sets ?? 0,
                    exercises: cached?.exercises ?? []),
                unit: unit)
        }
    }

    private var mapCard: some View {
        HStack(alignment: .center, spacing: CadenceTheme.cardInset) {
            HStack(alignment: .top, spacing: 4) {
                HomeMuscleMapView(
                    rows: rows,
                    selectedPanel: .constant(.front),
                    onSelect: { selectedMuscle = $0 },
                    lockedPanel: .front,
                    displayHeight: 150,
                    setsPerMuscleGoal: setsPerMuscleGoal,
                    showsLegend: false)
                HomeMuscleMapView(
                    rows: rows,
                    selectedPanel: .constant(.back),
                    onSelect: { selectedMuscle = $0 },
                    lockedPanel: .back,
                    displayHeight: 150,
                    setsPerMuscleGoal: setsPerMuscleGoal,
                    showsLegend: false)
            }
            .frame(maxWidth: .infinity)
            if let behindText {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BEHIND")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.warning)
                    Text(verbatim: behindText)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 140, alignment: .leading)
            }
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("progress.muscles.map")
    }

    private var rowsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(muscleRows.enumerated()), id: \.offset) { index, row in
                Button {
                    Haptics.selection()
                    selectedMuscle = row.group
                } label: {
                    HStack(spacing: 12) {
                        Text(row.title)
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: 72, maxWidth: 120, alignment: .leading)
                        ProgressView(value: row.progress)
                            .tint(row.isBehind ? CadenceTheme.warning : CadenceTheme.strength)
                        Text(row.value)
                            .cadenceFont(.caption)
                            .monospacedDigit()
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("progress.muscles.row.\(row.group.rawValue)")
                if index < muscleRows.count - 1 {
                    Divider().padding(.leading, CadenceTheme.cardInset)
                }
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
    }
}

// MARK: - Tests

struct ProgTestsDetailView: View {
    let facts: TrainingFacts?
    let assessments: [Assessment]
    let unit: MeasurementUnitPreference
    let onSelectSection: (ProgressQuestion) -> Void
    @State private var showAdvanced = false

    private var summaries: [AssessmentSummary] {
        facts?.assessments ?? AssessmentMath.summaries(from: assessments)
    }

    private func summary(for kind: AssessmentKind) -> AssessmentSummary? {
        summaries.first { $0.kind == kind }
    }

    private func isDue(_ kind: AssessmentKind) -> Bool {
        guard let summary = summary(for: kind), let facts else { return false }
        return facts.assessmentsDueForRetest.contains { $0.id == summary.id }
    }

    var body: some View {
        ProgressDetailScaffold(
            title: String(localized: "Tests"),
            subtitle: String(localized: "Re-test on the same protocol to see change"),
            current: .tests,
            onSelectSection: onSelectSection
        ) {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                ForEach(AssessmentCategory.allCases) { category in
                    let kinds = AssessmentKind.defaultBattery.filter { $0.category == category }
                    if !kinds.isEmpty {
                        categorySection(category, kinds: kinds)
                    }
                }
                let advanced = AssessmentKind.allCases.filter(\.isAdvanced)
                if !advanced.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        DisclosureGroup(isExpanded: $showAdvanced) {
                            ForEach(advanced) { kind in
                                testRow(kind)
                                Divider().padding(.leading, 20)
                            }
                        } label: {
                            Text("Advanced tests")
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                        }
                        .tint(CadenceTheme.accentText)
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .accessibilityIdentifier("progress.tests.advanced")
                    }
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                }
            }
        }
    }

    private func categorySection(_ category: AssessmentCategory,
                                 kinds: [AssessmentKind]) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(categoryTitle(category))
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
            VStack(spacing: 0) {
                ForEach(Array(kinds.enumerated()), id: \.offset) { index, kind in
                    testRow(kind)
                    if index < kinds.count - 1 {
                        Divider().padding(.leading, CadenceTheme.cardInset)
                    }
                }
            }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
        }
    }

    private func categoryTitle(_ category: AssessmentCategory) -> LocalizedStringKey {
        switch category {
        case .strength: return "Strength"
        case .strengthEndurance: return "Endurance"
        case .cardio: return "Cardio"
        }
    }

    private func testRow(_ kind: AssessmentKind) -> some View {
        NavigationLink {
            AssessmentDetailView(kind: kind)
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(for: kind))
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    if let latest = summary(for: kind) {
                        Text(verbatim: AssessmentDisplay.value(latest.latest, kind: kind, unit: unit))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer(minLength: 8)
                if isDue(kind) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.warning)
                        .accessibilityLabel(Text("Re-test due"))
                }
                Text(subtitle(for: kind))
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("progress.test.\(kind.rawValue)")
    }

    private func title(for kind: AssessmentKind) -> LocalizedStringKey {
        switch kind {
        case .e1RM: return "One-rep max"
        case .repMax: return "Rep max"
        case .pushupMax: return "Push-ups"
        case .pullupMax: return "Pull-ups"
        case .bodyweightSquatMax: return "Squats"
        case .plankHold: return "Plank hold"
        case .hollowHold: return "Hollow hold"
        case .vo2maxField: return "VO2max field test"
        case .cooper12min: return "Cooper 12 min"
        case .run1_5mile: return "1.5-mile run"
        case .rockportWalk: return "Rockport walk"
        case .queensCollegeStep: return "Step test"
        case .wingate: return "Wingate test"
        }
    }

    private func subtitle(for kind: AssessmentKind) -> LocalizedStringKey {
        switch kind {
        case .e1RM: return "Estimated from a set"
        case .repMax: return "Most reps at a weight"
        case .pushupMax, .pullupMax: return "Max reps"
        case .bodyweightSquatMax: return "Bodyweight, max reps"
        case .plankHold, .hollowHold: return "Seconds"
        case .cooper12min: return "Distance in 12 min"
        case .run1_5mile: return "Time for 1.5 miles"
        case .rockportWalk: return "1 mile walk"
        case .queensCollegeStep: return "3 minutes"
        case .vo2maxField: return "Estimate"
        case .wingate: return "30 s all-out"
        }
    }
}
