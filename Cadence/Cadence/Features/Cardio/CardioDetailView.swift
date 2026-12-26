import SwiftUI
import Charts
import MapKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import SwiftData
import CadencePhoneFeatures

/// Cardio workout detail (FR-5.3): summary, HR overlay, and route map.
struct CardioDetailView: View {
    @Bindable var workout: CardioWorkout
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var datePickerPresented = false
    @State private var deletePresented = false
    @State private var titleEditorPresented = false
    @State private var editedTitle = ""

    @State private var analysis = ActivityAnalysis()
    @State private var sharePresented = false

    private struct AnalysisKey: Equatable {
        let id: UUID
        let unit: DistanceUnitPreference
        let updatedAt: Date
    }

    private var metrics: [ActivityMetric] {
        ActivityPresentation.metrics(ActivityFigures(workout: workout, climbMeters: analysis.climbMeters,
                                                     descentMeters: analysis.descentMeters),
                                     unit: settings.distanceUnit)
    }

    private var summarySourceText: String {
        if workout.originValue == .healthKitImported {
            return HealthKitWorkoutOriginPresenter.label(for: workout.healthKitProvenance).primary
        }
        // The app or file an imported activity came from.
        if let source = workout.activityDetail.importSource { return source }
        return workout.sourceValue.rawValue.capitalized
    }

    private var summarySourceDetail: String? {
        guard workout.originValue == .healthKitImported else { return nil }
        return HealthKitWorkoutOriginPresenter.label(for: workout.healthKitProvenance).detail
    }

    private var summarySourceAccessibilityLabel: String? {
        guard workout.originValue == .healthKitImported else { return nil }
        return HealthKitWorkoutOriginPresenter.label(for: workout.healthKitProvenance).accessibilityLabel
    }

    var body: some View {
        let detail = workout.activityDetail
        List {
            Section {
                CardioSummaryMetricsView(
                    dateText: workout.start.formatted(date: .abbreviated, time: .shortened),
                    metrics: metrics,
                    type: workout.typeValue,
                    sourceText: summarySourceText,
                    sourceDetailText: summarySourceDetail,
                    sourceAccessibilityLabel: summarySourceAccessibilityLabel,
                    sourceDetailAccessibilityLabel: summarySourceDetail)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))

            ActivityGearPicker(workout: workout)
            RaceResultSection(workout: workout, unit: settings.distanceUnit)

            if analysis.route.count > 1 {
                Section("Route") {
                    RouteMap(route: analysis.route)
                        .frame(height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("cardioDetail.map")
                }
            }
            if !analysis.splits.isEmpty {
                ActivitySplitsSection(splits: analysis.splits, type: workout.typeValue, unit: settings.distanceUnit)
            }
            if !detail.laps.isEmpty {
                ActivityLapsSection(laps: detail.laps, type: workout.typeValue, unit: settings.distanceUnit)
            }
            ActivityChartsSection(analysis: analysis, type: workout.typeValue, unit: settings.distanceUnit)
            if !analysis.bestEfforts.isEmpty {
                ActivityBestEffortsSection(efforts: analysis.bestEfforts)
            }

            let hr = workout.heartRatePoints
            if !hr.isEmpty {
                Section("Heart Rate") {
                    HRZoneChart(samples: hr.map { ($0.t, $0.bpm) },
                                maxHR: CardioIntensityProfile.resolved(
                                    userEnteredMaximumHR: settings.cardioMaximumHROverride,
                                    age: settings.userAge).maximumHR ?? CardioMath.defaultMaxHR(age: settings.userAge))
                    .frame(height: 180)
                    .accessibilityIdentifier("cardioDetail.hrChart")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Heart rate over time")
                    .accessibilityValue(hrChartAXSummary(hr.map(\.bpm)))
                }
            }

            if let summary = workout.intensitySummary {
                Section("Intensity") {
                    detailRow(String(localized: "Actual exercise"), String(localized: "\(minutes(summary.actualDuration)) min"))
                    detailRow(String(localized: "Below moderate"), String(localized: "\(minutes(summary.belowModerateDuration)) min · 0 credited"))
                    detailRow(String(localized: "Moderate"), String(localized: "\(minutes(summary.moderateDuration)) min · \(minutes(summary.moderateDuration)) credited"))
                    detailRow(String(localized: "Vigorous"), String(localized: "\(minutes(summary.vigorousDuration)) min · \(minutes(summary.vigorousDuration * 2)) credited"))
                    if summary.unclassifiedDuration > 0 {
                        detailRow(String(localized: "Unclassified"), String(localized: "\(minutes(summary.unclassifiedDuration)) min"))
                    }
                    detailRow(String(localized: "Guideline credit"), String(localized: "\(minutes(summary.moderateEquivalentMinutes * 60)) min"))
                    detailRow(String(localized: "Method"), summary.method.displayName)
                    detailRow(String(localized: "Confidence"), summary.confidence.displayName)
                    CoachSourcesLink(citationIds: CardioIntensityPolicy.citationIDs,
                                     contexts: CardioIntensitySourceContexts.contexts,
                                     identifier: "cardioDetail.intensity.science")
                }
                .accessibilityIdentifier("cardioDetail.intensity")
                if !summary.zoneDurations.isEmpty {
                    Section("Training Zones") {
                        ForEach(summary.zoneDurations.keys.sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) { zone in
                            detailRow(zone.displayName, String(localized: "\(minutes(summary.zoneDurations[zone] ?? 0)) min"))
                        }
                    }
                    .accessibilityIdentifier("cardioDetail.trainingZones")
                }
            } else if workout.duration > 0 {
                Section("Intensity") {
                    Text("This workout predates intensity provenance. It remains in actual history, but its intensity credit is unclassified.")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
                .accessibilityIdentifier("cardioDetail.intensityLegacy")
            }

            if let met = workout.standardMETMinutes {
                Section("Activity Dose") {
                    detailRow(String(localized: "Standard MET"), workout.standardMETValue.map { String(format: "%.1f", $0) } ?? "—")
                    detailRow(String(localized: "MET-minutes"), "\(Int(met.rounded()))")
                    Text("A separate standardized activity estimate; it is not guideline credit.")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    if let citation = CitationRegistry.citation(forId: "compendium2024AdultPhysicalActivities") {
                        CitationLink(citation: citation, context: String(localized: "Adult Compendium of Physical Activities"), compact: true)
                    }
                }
                .accessibilityIdentifier("cardioDetail.activityDose")
            }

            if let interval = workout.intervalSummary {
                Section("Intervals") {
                    intervalRow(interval)
                }
            }

        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle(workout.typeValue.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 14) {
                    Button { sharePresented = true } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share activity")
                    .accessibilityIdentifier("cardioDetail.share")

                    Button { datePickerPresented = true } label: {
                        Image(systemName: "calendar")
                    }
                    .accessibilityLabel("Edit workout date")
                    .accessibilityIdentifier("cardioDetail.editDate")

                    Button(role: .destructive) { deletePresented = true } label: {
                        Image(systemName: "trash")
                    }
                    .foregroundStyle(.red)
                    .accessibilityLabel("Delete workout")
                    .accessibilityIdentifier("cardioDetail.delete")
                }
            }
        }
        .confirmationDialog("Delete this cardio workout?", isPresented: $deletePresented,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                try? WorkoutRepository.softDeleteCardio(workout, in: context)
                NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
                dismiss()
            }
            .accessibilityIdentifier("cardioDetail.deleteConfirm")
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes the cardio workout. You can restore it from History → View Deleted.")
        }
        .task(id: AnalysisKey(id: workout.id, unit: settings.distanceUnit, updatedAt: workout.updatedAt)) {
            analysis = await ActivityAnalysis.make(for: workout, unit: settings.distanceUnit)
        }
        .sheet(isPresented: $sharePresented) {
            ActivityShareSheet(activity: WorkoutRepository.exportRow(workout), route: analysis.route,
                               metrics: metrics, title: workout.displayTitle, type: workout.typeValue)
        }
        .sheet(isPresented: $datePickerPresented) {
            NavigationStack {
                DatePicker("Workout date", selection: Binding(
                    get: { workout.start },
                    set: { workout.start = $0; try? context.save() }
                ))
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle("Edit Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { datePickerPresented = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    /// Spoken summary of an HR series for VoiceOver (the chart itself is opaque).
    private func hrChartAXSummary(_ bpms: [Double]) -> String {
        let valid = bpms.filter { $0 > 0 }
        guard !valid.isEmpty else { return String(localized: "No heart rate samples") }
        let lo = Int(valid.min() ?? 0)
        let hi = Int(valid.max() ?? 0)
        let avg = Int(valid.reduce(0, +) / Double(valid.count))
        return String(localized: "Average \(avg), range \(lo) to \(hi) beats per minute, \(valid.count) samples")
    }

    @ViewBuilder
    private func intervalRow(_ s: IntervalSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            detailRow(String(localized: "Protocol"), s.protocolName)
            detailRow(String(localized: "Rounds"), String(localized: "completed \(s.completedRounds)/\(s.rounds)"))
            detailRow(String(localized: "Work / Rest"),
                      "\(Format.duration(s.workSeconds)) / \(Format.duration(s.restSeconds))")
            if s.warmupSeconds > 0 {
                detailRow(String(localized: "Warm-up"), Format.duration(s.warmupSeconds))
            }
            if s.cooldownSeconds > 0 {
                detailRow(String(localized: "Cool-down"), Format.duration(s.cooldownSeconds))
            }
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 8)
            Text(value).cadenceFont(.bodySemibold).monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
        }
    }

    private func minutes(_ seconds: TimeInterval) -> String {
        String(Int((seconds / 60).rounded()))
    }
}

private struct RouteMap: View {
    let route: [LocationFix]

    var body: some View {
        Map(initialPosition: .region(RouteRegion.region(for: route))) {
            MapPolyline(coordinates: route.map {
                CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
            })
            .stroke(CadenceTheme.cardio, lineWidth: 4)
        }
        .accessibilityLabel(Text("Route map"))
    }
}

/// Shared "How this applies" copy for the single aggregated cardio-intensity science link.
enum CardioIntensitySourceContexts {
    static let contexts: [String: String] = [
        "swainLeutholtz1997HRR": String(localized: "Heart-rate reserve (%HRR) estimates relative effort, which sets the moderate and vigorous bands. Guideline credit is separate from actual minutes and does not credit below-moderate work."),
        "piercy2018PhysicalActivityGuidelines": String(localized: "Guidelines: 150 moderate or 75 vigorous minutes per week; one vigorous minute counts as two moderate minutes."),
        "acsmGarber2011AerobicGuidelines": String(localized: "ACSM intensity classification by percent of heart-rate reserve or maximum heart rate."),
        "mezzani2013AerobicIntensity": String(localized: "Consensus on expressing aerobic exercise intensity relative to heart-rate reserve and peak capacity."),
        "tanakaMaxHR2001": String(localized: "Age-based estimate of maximum heart rate used when no measured maximum is available."),
    ]
}
