import SwiftUI
import Charts
import MapKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

enum CardioSummarySheet: String, Identifiable {
    case activity, heartRate, route, warmCool, laps, intervals, intensity

    var id: String { rawValue }
}

/// Cardio post-workout summary in the redesign's quiet layout (SPEC §4.8
/// `CardioDone`, `CardioRoute`): four numbers, on-demand rows that open sheets
/// for heart rate, route, warm-up/cool-down, laps, intervals, and intensity,
/// then Done.
struct CardioSummaryRedesign: View {
    let data: WorkoutSummaryData
    var onDone: (() -> Void)? = nil

    @Environment(AppSettings.self) private var settings
    @State private var activeSheet: CardioSummarySheet? = nil

    private var display: RedesignCardioSummaryDisplay {
        RedesignCardioSummaryPresenter.make(data: data)
    }

    var body: some View {
        let display = self.display
        return VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: display.completionTitle)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("summary.title")
                if let subtitle = display.subtitle {
                    Text(verbatim: subtitle)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(verbatim: data.date.formatted(date: .abbreviated, time: .shortened))
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textTertiary)
            }
            metricsGrid(display.metrics)
            rowsCard(display.rows)
        }
        .frame(maxWidth: 680, alignment: .leading)
        .sheet(item: $activeSheet) { sheet in
            sheetContent(sheet)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onDone {
                CadenceBottomBar {
                    CadencePrimaryButton(title: "Done", tint: CadenceTheme.cardio) {
                        onDone()
                    }
                    .accessibilityIdentifier("summary.done")
                }
            }
        }
    }

    private func metricsGrid(_ metrics: [RedesignCardioSummaryMetric]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)],
                  alignment: .leading, spacing: 16) {
            ForEach(metrics, id: \.title) { metric in
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: metric.title)
                        .textCase(.uppercase)
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Text(verbatim: metric.value)
                        .cadenceFont(.summaryMetric)
                        .foregroundStyle(tint(for: metric.tintRole))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("summary.metric.\(metric.title.lowercased())")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func tint(for role: CardioSummaryTintRole) -> Color {
        switch role {
        case .time: return CadenceTheme.time
        case .distance: return CadenceTheme.distance
        case .pace: return CadenceTheme.pace
        case .heartRate: return CadenceTheme.heartRate
        case .primary: return CadenceTheme.textPrimary
        }
    }

    private func rowsCard(_ rows: [RedesignCardioSummaryRow]) -> some View {
        RedesignGroupedCard {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button {
                    Haptics.selection()
                    activeSheet = sheet(for: row.id)
                } label: {
                    HStack(spacing: 8) {
                        Text(verbatim: row.title)
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if let value = row.value, !value.isEmpty {
                            Text(verbatim: value)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .multilineTextAlignment(.trailing)
                        }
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
                .accessibilityIdentifier("summary.row.\(row.id)")
                if index < rows.count - 1 {
                    Divider().overlay(CadenceTheme.separator)
                }
            }
        }
    }

    private func sheet(for id: RedesignCardioSummaryRow.RowID) -> CardioSummarySheet {
        switch id {
        case .activity: return .activity
        case .heartRate: return .heartRate
        case .route: return .route
        case .warmCool: return .warmCool
        case .laps: return .laps
        case .intervals: return .intervals
        case .intensity: return .intensity
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: CardioSummarySheet) -> some View {
        switch sheet {
        case .activity: SavedActivityView(id: data.workoutID)
        case .heartRate: heartRateSheet
        case .route: routeSheet
        case .warmCool: warmCoolSheet
        case .laps: lapsSheet
        case .intervals: intervalsSheet
        case .intensity: intensitySheet
        }
    }

    private var maxHR: Double {
        CardioIntensityProfile.resolved(
            userEnteredMaximumHR: settings.cardioMaximumHROverride,
            age: settings.userAge).maximumHR ?? CardioMath.defaultMaxHR(age: settings.userAge)
    }

    private var heartRateSheet: some View {
        let trace = HeartRateTracePresenter.make(
            samples: data.hr.map { HeartRatePoint(t: $0.t, bpm: $0.bpm) },
            maxHR: maxHR)
        return StrengthSheetChrome(title: String(localized: "Heart rate")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        hrMetric("MAX", data.maxHR.map { "\(Int($0.rounded())) bpm" } ?? "—",
                                 id: "summary.hr.max")
                        hrMetric("AVERAGE", data.avgHR.map { "\(Int($0.rounded())) bpm" } ?? "—",
                                 id: "summary.hr.average")
                    }
                    if trace.sampleCount == 0 {
                        Text("No heart-rate samples were recorded for this workout.")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityIdentifier("summary.hrChart.empty")
                    } else {
                        Chart {
                            ForEach(Array(trace.segments.enumerated()), id: \.offset) { index, segment in
                                ForEach(Array(segment.points.enumerated()), id: \.offset) { _, point in
                                    LineMark(x: .value("Time", point.t),
                                             y: .value("BPM", point.bpm),
                                             series: .value("Segment", index))
                                        .foregroundStyle(CadenceTheme.heartRate)
                                        .interpolationMethod(.catmullRom)
                                }
                            }
                            if let average = trace.averageBPM {
                                RuleMark(y: .value("Average", average))
                                    .foregroundStyle(CadenceTheme.textSecondary.opacity(0.7))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            }
                        }
                        .chartLegend(.hidden)
                        .frame(minHeight: 180)
                        .accessibilityIdentifier("summary.hrChart")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Heart rate over time")
                        .accessibilityValue(WorkoutSummaryPresenter.hrChartAXSummary(data.hr.map(\.bpm)))
                    }
                    Text("Dashed line is your average.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    if let coverage = data.hrCoveragePresentation {
                        Text(verbatim: coverage.text)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.bottom, 12)
            }
            sheetDoneButton()
        }
    }

    private func hrMetric(_ title: LocalizedStringKey, _ value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(verbatim: value)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.heartRate)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var routeSheet: some View {
        StrengthSheetChrome(title: String(localized: "Route")) {
            Map(initialPosition: .region(routeRegion)) {
                MapPolyline(coordinates: data.route.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
                })
                .stroke(CadenceTheme.cardio, lineWidth: 4)
            }
            .frame(minHeight: 300)
            .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                        style: .continuous))
            .accessibilityIdentifier("summary.map")
            Spacer(minLength: 0)
            sheetDoneButton()
        }
    }

    private var routeRegion: MKCoordinateRegion {
        let lats = data.route.map(\.lat), lons = data.route.map(\.lon)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0
        let minLon = lons.min() ?? 0, maxLon = lons.max() ?? 0
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLon + maxLon) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.005, (maxLat - minLat) * 1.4),
                                    longitudeDelta: max(0.005, (maxLon - minLon) * 1.4))
        return MKCoordinateRegion(center: center, span: span)
    }

    private var warmCoolSheet: some View {
        let warm = data.interval?.warmupSeconds ?? data.warmupSec
        let cool = data.interval?.cooldownSeconds ?? data.cooldownSec
        return StrengthSheetChrome(title: String(localized: "Warm-up and cool-down")) {
            VStack(spacing: 0) {
                CardioMetricRow(title: "Warm-up", value: Format.duration(warm),
                                identifier: "summary.warmup")
                Divider().overlay(CadenceTheme.separator)
                CardioMetricRow(title: "Cool-down", value: Format.duration(cool),
                                identifier: "summary.cooldown")
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            Spacer(minLength: 0)
            sheetDoneButton()
        }
    }

    private var lapsSheet: some View {
        StrengthSheetChrome(title: String(localized: "Laps")) {
            VStack(spacing: 0) {
                CardioMetricRow(title: "Laps",
                                value: data.laps.map { "\($0)" } ?? "—",
                                identifier: "summary.laps")
                Divider().overlay(CadenceTheme.separator)
                CardioMetricRow(title: "Target laps",
                                value: data.targetLaps.map { "\($0)" } ?? "—",
                                identifier: "summary.targetLaps")
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            Spacer(minLength: 0)
            sheetDoneButton()
        }
    }

    private var intervalsSheet: some View {
        StrengthSheetChrome(title: String(localized: "Intervals")) {
            if let interval = data.interval {
                VStack(spacing: 0) {
                    CardioMetricRow(title: "Protocol", value: interval.protocolName,
                                    identifier: "summary.interval.protocol")
                    Divider().overlay(CadenceTheme.separator)
                    CardioMetricRow(title: "Rounds",
                                    value: "completed \(interval.completedRounds)/\(interval.rounds)",
                                    identifier: "summary.interval.rounds")
                    Divider().overlay(CadenceTheme.separator)
                    CardioMetricRow(title: "Work / Rest",
                                    value: "\(Format.duration(interval.workSeconds)) / \(Format.duration(interval.restSeconds))",
                                    identifier: "summary.interval.workRest")
                    if interval.warmupSeconds > 0 {
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Warm-up", value: Format.duration(interval.warmupSeconds),
                                        identifier: "summary.interval.warmup")
                    }
                    if interval.cooldownSeconds > 0 {
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Cool-down", value: Format.duration(interval.cooldownSeconds),
                                        identifier: "summary.interval.cooldown")
                    }
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
            }
            Spacer(minLength: 0)
            sheetDoneButton()
        }
    }

    private var intensitySheet: some View {
        StrengthSheetChrome(title: String(localized: "Intensity")) {
            ScrollView {
                if let intensity = data.cardioIntensity {
                    VStack(spacing: 0) {
                        CardioMetricRow(title: "Actual exercise",
                                        value: "\(wholeMinutes(intensity.actualDuration)) min")
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Below moderate",
                                        value: "\(wholeMinutes(intensity.belowModerateDuration)) min · 0 credited")
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Moderate",
                                        value: "\(wholeMinutes(intensity.moderateDuration)) min · \(wholeMinutes(intensity.moderateDuration)) credited")
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Vigorous",
                                        value: "\(wholeMinutes(intensity.vigorousDuration)) min · \(wholeMinutes(intensity.vigorousDuration * 2)) credited")
                        Divider().overlay(CadenceTheme.separator)
                        CardioMetricRow(title: "Guideline credit",
                                        value: "\(wholeMinutes(intensity.moderateEquivalentMinutes * 60)) min")
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    CoachSourcesLink(citationIds: CardioIntensityPolicy.citationIDs,
                                     contexts: CardioIntensitySourceContexts.contexts,
                                     identifier: "summary.cardio.intensity.science")
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
            sheetDoneButton()
        }
    }

    private func sheetDoneButton() -> some View {
        CadencePrimaryButton(title: "Done", tint: CadenceTheme.cardio) {
            activeSheet = nil
        }
        .accessibilityIdentifier("summary.sheet.done")
    }

    private func wholeMinutes(_ seconds: TimeInterval) -> String {
        String(Int((seconds / 60).rounded()))
    }
}
