import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct TestsView: View {
    @Environment(AppSettings.self) private var settings
    @Query(sort: \Assessment.date, order: .reverse) private var assessments: [Assessment]

    @State private var showAdvanced = false

    private var summaries: [AssessmentSummary] { AssessmentMath.summaries(from: assessments) }

    private func latestSummary(for kind: AssessmentKind) -> AssessmentSummary? {
        summaries.first { $0.kind == kind }
    }

    private var advancedKinds: [AssessmentKind] {
        AssessmentKind.allCases.filter { $0.isAdvanced }
    }

    private var latestVO2max: Double? {
        let cardioKinds: [AssessmentKind] = [.cooper12min, .run1_5mile, .rockportWalk, .queensCollegeStep, .vo2maxField]
        return cardioKinds.compactMap { latestSummary(for: $0)?.latest }.max()
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if summaries.isEmpty {
                        Text("Run tests below to build your baseline. Results feed the coach\u{2019}s prescriptions.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    } else {
                        baselineContent
                    }
                } header: {
                    CadenceSectionHeader("Your Fitness")
                        .accessibilityIdentifier("tests.baseline.header")
                }

                Section {
                    Text("Standardized tests your coach tracks over time. Re-test on the same protocol after a training block to measure real change.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("tests.assessments.intro")
                }

                ForEach(AssessmentCategory.allCases) { category in
                    let kinds = AssessmentKind.defaultBattery.filter { $0.category == category }
                    if !kinds.isEmpty {
                        Section {
                            ForEach(kinds) { kind in
                                NavigationLink {
                                    AssessmentDetailView(kind: kind)
                                } label: {
                                    batteryRow(kind)
                                }
                                .accessibilityIdentifier("tests.assessment.\(kind.rawValue)")
                            }
                        } header: {
                            Text(category.displayName)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                        }
                    }
                }

                if !advancedKinds.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $showAdvanced) {
                            Text("These tests require specialized equipment.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            ForEach(advancedKinds) { kind in
                                NavigationLink {
                                    AssessmentDetailView(kind: kind)
                                } label: {
                                    batteryRow(kind)
                                }
                                .accessibilityIdentifier("tests.assessment.\(kind.rawValue)")
                            }
                        } label: {
                            Text("Advanced Tests")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                        }
                        .accessibilityIdentifier("tests.advanced")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Tests")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("tests.assessments.list")
        }
    }

    // MARK: - Fitness Baseline

    @ViewBuilder
    private var baselineContent: some View {
        let strengthSummaries = summaries.filter { $0.kind == .e1RM }
        let enduranceSummaries = summaries.filter { $0.kind.category == .strengthEndurance }

        if !strengthSummaries.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Strength").cadenceFont(.bodySemibold)
                ForEach(strengthSummaries.prefix(4)) { s in
                    baselineRow(title: AssessmentDisplay.seriesTitle(s),
                                value: AssessmentDisplay.value(s.latest, kind: s.kind, unit: settings.unit),
                                trend: s.count >= 2 ? s.trend : nil,
                                retestDue: AssessmentMath.isRetestDue(s))
                }
            }
        }

        if let vo2 = latestVO2max {
            VStack(alignment: .leading, spacing: 8) {
                Text("Cardio").cadenceFont(.bodySemibold)
                let category = CardioMath.fitnessCategory(vo2max: vo2, ageYears: 30, sexCode: 1)
                baselineRow(title: "VO\u{2082}max",
                            value: String(format: "%.1f mL/kg/min (%@)", vo2, category.rawValue),
                            trend: nil,
                            retestDue: false)
            }
        }

        if !enduranceSummaries.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Endurance").cadenceFont(.bodySemibold)
                ForEach(enduranceSummaries.prefix(4)) { s in
                    baselineRow(title: s.kind.displayName,
                                value: AssessmentDisplay.value(s.latest, kind: s.kind, unit: settings.unit),
                                trend: s.count >= 2 ? s.trend : nil,
                                retestDue: AssessmentMath.isRetestDue(s))
                }
            }
        }
    }

    private func baselineRow(title: String, value: String, trend: AssessmentTrend?,
                             retestDue: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
            Text(title)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .cadenceFont(.captionMedium)
                .monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
                .multilineTextAlignment(.trailing)
            if let trend {
                TrendBadge(trend: trend)
            }
            if retestDue {
                Image(systemName: "exclamationmark.triangle.fill")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.warning)
                    .accessibilityLabel("Re-test due")
            }
        }
        .frame(minHeight: 32)
    }

    // MARK: - Battery Row

    @ViewBuilder
    private func batteryRow(_ kind: AssessmentKind) -> some View {
        let latest = latestSummary(for: kind)
        HStack(alignment: .center, spacing: CadenceTheme.rowGap) {
            Image(systemName: kind.symbol)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(kind.displayName)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                if let latest {
                    Text(AssessmentDisplay.value(latest.latest, kind: kind, unit: settings.unit))
                        .cadenceFont(.body)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(latest.latestDate.formatted(date: .abbreviated, time: .omitted))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                } else {
                    Text("Not tested yet")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            Spacer(minLength: 8)
            if let latest, latest.count >= 2 {
                TrendBadge(trend: latest.trend)
            }
        }
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
