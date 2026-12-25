import SwiftUI
import Charts
import MapKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The always-on post-workout summary (field-testing Round 4 A3). Renders a pure
/// `WorkoutSummaryData` — strength rolls up exercises + set count; cardio shows
/// distance/pace/calories/HR plus an HR chart and route map when present.
struct WorkoutSummaryView: View {
    let data: WorkoutSummaryData
    @Environment(AppSettings.self) var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    /// Strength only: persist a summary `HKWorkout`. `nil` ⇒ no button.
    var onSaveHealth: (() async -> Void)? = nil
    /// Strength history only: open the set editor. `nil` ⇒ no Edit button.
    var onEdit: (() -> Void)? = nil
    var repairSession: WorkoutSession? = nil
    /// Modal presentation wraps itself in a `NavigationStack`; nil ⇒ pushed.
    var onDone: (() -> Void)? = nil
    /// Strength history only: save hand-entered cardio minutes.
    var onEditCardioMinutes: ((Int, Int) throws -> Void)? = nil
    var historyDetail: Bool = false
    var onRepeat: (() -> Void)? = nil
    @State private var editingMinutes = false
    @State private var minutesSaveFailed = false
    @State private var moderateInput = 0
    @State private var vigorousInput = 0
    @State private var healthSaved = false
    @State var expandedExerciseIDs: Set<String> = []
    @State private var summaryVolumeExpanded = false
    @State private var intensityExpanded = false
    @State private var didFinish = false
    var body: some View {
        if onDone != nil {
            NavigationStack { content }
        } else {
            content
        }
    }
    private var content: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                if data.kind == .strength {
                    StrengthSummaryRedesign(data: data, repairSession: repairSession,
                                            historyDetail: historyDetail,
                                            onEdit: onEdit)
                        .padding(.top, CadenceTheme.pageTopInset)
                        .padding(.bottom, CadenceTheme.pageBottomInset)
                } else {
                    LazyVStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        CardioSummaryRedesign(
                            data: data,
                            onDone: onDone.map { done in
                                { guard !didFinish else { return }; didFinish = true; done() }
                            })
                    }
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
            }
        }
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(onDone == nil)
        .toolbar {
            if onDone == nil {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceToolbarIconButton(
                        systemImage: "chevron.backward",
                        label: "Back",
                        accessibilityIdentifier: "summary.back") {
                            dismiss()
                        }
                }
            }
            if data.kind != .strength, let onEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Edit workout", action: onEdit)
                        if onEditCardioMinutes != nil {
                            Button("Edit cardio minutes", action: beginEditingCardioMinutes)
                                .accessibilityIdentifier("summary.edit.cardioMinutes")
                        }
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .cadenceStableMenu()
                    .accessibilityLabel("Edit")
                    .accessibilityIdentifier("summary.edit")
                }
            } else if data.kind != .strength, onEditCardioMinutes != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(systemImage: "pencil", label: "Edit") { beginEditingCardioMinutes() }
                        .accessibilityIdentifier("summary.edit")
                }
            }
            if let onDone, data.kind != .strength {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") {
                        guard !didFinish else { return }
                        didFinish = true
                        onDone()
                    }.accessibilityIdentifier("summary.done")
                }
            }
        }
        .sheet(isPresented: $editingMinutes) { minutesEditor }
        .safeAreaInset(edge: .bottom) {
            if data.kind == .strength {
                if onSaveHealth != nil || onDone != nil || onRepeat != nil {
                    CadenceBottomBar {
                        if let onSaveHealth {
                            Button {
                                Task { await onSaveHealth(); withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { healthSaved = true } }
                            } label: {
                                Label(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                                      systemImage: healthSaved ? "checkmark.circle.fill" : "heart.text.square")
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle(tint: healthSaved ? CadenceTheme.success : CadenceTheme.accentText))
                            .disabled(healthSaved)
                            .accessibilityIdentifier("summary.saveHealth")
                        }
                        if let onDone {
                            CadencePrimaryButton(title: "Done", tint: CadenceTheme.strength) {
                                guard !didFinish else { return }
                                didFinish = true
                                onDone()
                            }.accessibilityIdentifier("summary.done")
                        }
                        if let onRepeat {
                            CadencePrimaryButton(title: "Repeat workout", tint: CadenceTheme.strength) {
                                Haptics.selection()
                                onRepeat()
                            }.accessibilityIdentifier("dayDetail.repeat")
                        }
                    }
                }
            } else if let onSaveHealth {
                CadenceBottomBar {
                    Button {
                        Task { await onSaveHealth(); withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { healthSaved = true } }
                    } label: {
                        Label(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                              systemImage: healthSaved ? "checkmark.circle.fill" : "heart.text.square")
                    }
                    .buttonStyle(CadenceSecondaryButtonStyle(tint: healthSaved ? CadenceTheme.success : CadenceTheme.accentText))
                    .disabled(healthSaved)
                    .accessibilityIdentifier("summary.saveHealth")
                }
            }
        }
    }
    @ViewBuilder
    private var muscleSummary: some View {
        if data.kind == .strength, !data.volume.isEmpty || !data.volumeByPerformer.isEmpty {
            LiveWorkoutVolumeSummary(
                state: LiveWorkoutVolumeState(current: data.volume),
                expanded: $summaryVolumeExpanded,
                presentation: .active,
                accessibilityPrefix: "summary",
                performers: summaryVolumePerformers,
                performerStates: summaryVolumeStates)
        }
        summaryMuscleCoverage
    }
    @ViewBuilder
    private var hrSummary: some View {
        if data.kind == .cardio, !data.hr.isEmpty { hrChart }
        if data.kind == .strength, !data.hr.isEmpty { hrChart }
        if let coverage = data.hrCoveragePresentation { hrCoverageRow(coverage) }
        if let intensity = data.cardioIntensity {
            if data.kind == .strength {
                DisclosureGroup(isExpanded: $intensityExpanded) {
                    cardioIntensitySection(intensity, showsHeader: false)
                        .padding(.top, 8)
                } label: {
                    Text("Intensity").cadenceFont(.bodySemibold)
                }
                .tint(CadenceTheme.link)
                .accessibilityIdentifier("summary.intensity")
            } else {
                cardioIntensitySection(intensity)
            }
        }
        if data.kind == .strength, let repairSession { HeartRateRepairSection(session: repairSession) }
    }
    @ViewBuilder
    private var detailSections: some View {
        if data.kind == .strength, !data.exercises.isEmpty { strengthSection }
        if data.kind == .strength, data.warmupSec > 0 || data.cooldownSec > 0 { warmCoolSection }
        if let interval = data.interval { intervalSection(interval) }
        if data.route.count > 1 { routeMap }
    }
    @ViewBuilder
    private var exportSection: some View {
        if data.kind == .strength, let repairSession { GarminFITExportButton(session: repairSession) }
    }
    // MARK: Header
    private var header: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: data.symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .accessibilityIdentifier("summary.icon")
                    .accessibilityHidden(true)
                Text(data.isLogged ? String(localized: "Logged") : String(localized: "Workout"))
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                if data.isLogged { LoggedTag() }
                Spacer(minLength: 0)
            }
            Text(data.title)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("summary.title")
            Text(data.date.formatted(date: .abbreviated, time: .shortened))
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    // MARK: Metrics
    private var metricsGrid: some View {
        let metrics = summaryMetrics
        return ViewThatFits(in: .horizontal) {
            // Equal columns when every value fits on two lines in the
            // available width; otherwise the single-column fallback wraps.
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Array(metrics.enumerated()), id: \.offset) { _, item in
                    metric(item.title, item.value, id: item.id)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(spacing: 12) {
                ForEach(Array(metrics.enumerated()), id: \.offset) { _, item in
                    metric(item.title, item.value, id: item.id)
                }
            }
        }
    }
    private func hrCoverageRow(_ coverage: HeartRateCoveragePresentation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent("Heart-rate coverage") { Text(coverage.text).multilineTextAlignment(.trailing) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(String(localized: "Heart-rate coverage")). \(coverage.accessibilityLabel)"))
                .accessibilityIdentifier("summary.hrCoverage")
            #if DEBUG
            if let line = data.hrCoverage?.diagnosticsLine {
                DisclosureGroup("Developer diagnostics") {
                    Text(line).font(CadenceType.caption.monospaced()).textSelection(.enabled)
                        .accessibilityIdentifier("summary.hrCoverage.diagnostics")
                }
                .cadenceFont(.caption)
            }
            #endif
        }
    }
    private func cardioIntensitySection(_ summary: CardioMinuteSummary,
                                        showsHeader: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsHeader {
                Text("Intensity").cadenceFont(.bodySemibold)
            }
            summaryRow(String(localized: "Actual exercise"), String(localized: "\(wholeMinutes(summary.actualDuration)) min"))
            summaryRow(String(localized: "Below moderate"), String(localized: "\(wholeMinutes(summary.belowModerateDuration)) min · 0 credited"))
            summaryRow(String(localized: "Moderate"), String(localized: "\(wholeMinutes(summary.moderateDuration)) min · \(wholeMinutes(summary.moderateDuration)) credited"))
            summaryRow(String(localized: "Vigorous"), String(localized: "\(wholeMinutes(summary.vigorousDuration)) min · \(wholeMinutes(summary.vigorousDuration * 2)) credited"))
            if summary.unclassifiedDuration > 0 {
                summaryRow(String(localized: "Unclassified"), String(localized: "\(wholeMinutes(summary.unclassifiedDuration)) min"))
            }
            summaryRow(String(localized: "Guideline credit"), String(localized: "\(wholeMinutes(summary.moderateEquivalentMinutes * 60)) min"))
            if let metMinutes = data.standardMETMinutes {
                summaryRow(String(localized: "Standard MET-minutes"), "\(Int(metMinutes.rounded()))")
            }
            if !summary.zoneDurations.isEmpty {
                Text("Training zones").cadenceFont(.captionSemibold).padding(.top, 4)
                ForEach(summary.zoneDurations.keys.sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) {
                    summaryRow($0.displayName, String(localized: "\(wholeMinutes(summary.zoneDurations[$0] ?? 0)) min"))
                }
            }
            if data.kind == .strength {
                Text("Resistance training also raises heart rate. Minutes at moderate or vigorous heart rate during this workout count toward your weekly cardio minutes.").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                CoachSourcesLink(citationIds: CardioIntensityPolicy.strengthCardioCitationIDs,
                                 identifier: "progress.card.citation")
            } else if data.kind == .cardio {
                CoachSourcesLink(citationIds: CardioIntensityPolicy.citationIDs,
                                 contexts: CardioIntensitySourceContexts.contexts,
                                 identifier: "summary.cardio.intensity.science")
            }
            Text("Heart-rate reserve classifies each sampled interval; guideline credit is separate from actual minutes.")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("summary.cardio.intensity")
    }
    private func beginEditingCardioMinutes() {
        // History can finish Health/Watch HR repair after this value snapshot was
        // created. Prefer the live session summary when available so Edit starts
        // with the totals the user is currently reviewing, not stale zeroes.
        let currentSummary = repairSession?.intensitySummary ?? data.cardioIntensity
        let existing = ManualCardioMinutesSaver.existingMinutes(from: currentSummary)
        moderateInput = existing?.moderate ?? 0
        vigorousInput = existing?.vigorous ?? 0
        editingMinutes = true
    }
    private var minutesEditor: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Moderate: \(moderateInput) min", value: $moderateInput, in: 0...600)
                        .accessibilityIdentifier("summary.cardio.moderateStepper")
                    Stepper("Vigorous: \(vigorousInput) min", value: $vigorousInput, in: 0...600)
                        .accessibilityIdentifier("summary.cardio.vigorousStepper")
                } footer: {
                    Text("Use this when the heart-rate connection failed. These minutes replace the automatic ones for this workout and count toward your weekly cardio minutes (vigorous counts double).")
                }
            }
            .navigationTitle("Cardio minutes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { editingMinutes = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") {
                        do {
                            try onEditCardioMinutes?(moderateInput, vigorousInput)
                            editingMinutes = false
                        } catch {
                            minutesSaveFailed = true
                        }
                    }
                    .accessibilityIdentifier("summary.cardio.saveMinutes")
                }
            }
        }
        .presentationDetents([.medium])
        .alert("Couldn't save cardio minutes", isPresented: $minutesSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your previous minutes were kept. Try saving again.")
        }
    }
    private func summaryRow(_ title: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(title).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                Spacer(minLength: 4)
                Text(value).cadenceFont(.bodySemibold).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                Text(value).cadenceFont(.bodySemibold).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    private func wholeMinutes(_ seconds: TimeInterval) -> String {
        String(Int((seconds / 60).rounded()))
    }
    private func metric(_ title: String, _ value: String, id: String) -> some View {
        VStack(spacing: 4) {
            Text(title).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value).cadenceFont(.title).monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight)
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.raisedSurface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
    }
}
/// A small "Logged" chip distinguishing a manually-logged workout from a
/// live-recorded one (feedback batch 6). Live workouts show no tag.
struct LoggedTag: View {
    var body: some View {
        Label("Logged", systemImage: "square.and.pencil")
            .cadenceFont(.captionSemibold)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(.tint.opacity(0.15), in: Capsule())
            .foregroundStyle(CadenceTheme.accentText)
            .accessibilityIdentifier("workout.loggedTag")
    }
}
