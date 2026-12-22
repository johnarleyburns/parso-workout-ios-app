import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Built-in fydb++ routine. The hero photo and each asana stay visual; only
/// provenance, licensing, evidence, and image credits live behind Info.
struct YogaRoutineDetailView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog
    /// Present when finishing should return to a parent flow; nil lets the
    /// player pop itself back to this detail page (Find).
    var onFinish: (() -> Void)? = nil
    var onEdit: (() -> Void)? = nil
    var scheduleOnly: Bool = false
    var initialScheduleDate: Date = Date()
    var onScheduled: (() -> Void)? = nil

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startRoutine = false
    @State private var showInfo = false
    @State private var expansion = YogaAsanaExpansion()
    @State private var poseInfoStep: YogaRoutinePlan.Step?

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if !scheduleOnly {
                        startButton(identifier: "yoga.startRoutine.top")
                    }
                    if let media = plan.media ?? plan.steps.first?.pose.media {
                        YogaPhotoView(media: media,
                                      height: min(CGFloat(LayoutMetrics.artworkHeroHeight), 280))
                    }
                    header
                    scheduleSection
                    stepsSection
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let onEdit {
                    CadenceToolbarIconButton(systemImage: "pencil", label: "Edit") { onEdit() }
                        .accessibilityIdentifier("yoga.editRoutine")
                }
                Button {
                    showInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .frame(minWidth: CadenceTheme.hitTarget,
                               minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Info"))
                .accessibilityIdentifier("yoga.info")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !scheduleOnly {
                CadenceBottomBar {
                    startButton(identifier: "yoga.startRoutine")
                }
            }
        }
        .sheet(isPresented: $showInfo) {
            YogaRoutineInfoView(plan: plan, catalog: catalog)
        }
        .sheet(item: $poseInfoStep) { step in
            YogaPoseInfoView(step: step, plan: plan, catalog: catalog, locale: locale)
        }
        .navigationDestination(isPresented: $startRoutine) {
            YogaRoutinePlayerView(plan: plan, catalog: catalog, onFinish: onFinish)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            if !plan.summary.isEmpty {
                Text(plan.summary)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CadenceFlowLayout(spacing: 12) {
                Label("\(plan.durationMinutes) min", systemImage: "clock")
                Label("\(plan.poseCount) poses", systemImage: "figure.yoga")
                Label(YogaLevelLabel.localized(plan.level), systemImage: "chart.bar")
            }
            .cadenceFont(.captionSemibold)
            .foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    @ViewBuilder
    private var scheduleSection: some View {
        if let data = try? ScheduledWorkoutStore.encode(yogaPlan: plan) {
            ScheduleWorkoutSection(
                title: plan.title,
                payloadData: data,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                defaultDurationMinutes: ScheduledWorkoutDefaults.yogaMinutes(
                    plannedDurationSeconds: plan.plannedDurationSeconds),
                hasDurationEstimate: plan.plannedDurationSeconds > 0,
                initialDate: scheduleOnly ? initialScheduleDate : nil,
                forcedOn: scheduleOnly,
                onSaved: scheduleOnly ? { onScheduled?() } : nil)
        }
    }

    private func startButton(identifier: String) -> some View {
        Button {
            startRoutine = true
        } label: {
            Label("Start routine", systemImage: "play.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(CadencePrimaryButtonStyle())
        .accessibilityIdentifier(identifier)
    }

    private var allExpanded: Bool {
        expansion.isAllExpanded(plan.steps.map(\.id))
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            YogaPosesSectionHeader(allExpanded: allExpanded, onToggleAll: toggleAll)
            ForEach(plan.steps) { step in
                YogaAsanaRow(step: step,
                             text: step.pose.text(for: locale.identifier),
                             isExpanded: expansion.isExpanded(step.id),
                             onToggle: { toggle(step) },
                             onInfo: { poseInfoStep = step })
                    .cadenceCard(inset: 12)
            }
        }
    }

    private func toggle(_ step: YogaRoutinePlan.Step) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
            expansion.toggle(step.id)
        }
    }

    private func toggleAll() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
            if allExpanded {
                expansion.collapseAll()
            } else {
                expansion.expandAll(plan.steps.map(\.id))
            }
        }
    }
}
