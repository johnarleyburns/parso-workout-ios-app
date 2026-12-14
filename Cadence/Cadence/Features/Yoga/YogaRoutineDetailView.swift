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
    @State private var startRoutine = false
    @State private var showInfo = false
    @State private var expansion = YogaAsanaExpansion()
    @State private var poseInfoStep: YogaRoutinePlan.Step?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let media = plan.media ?? plan.steps.first?.pose.media {
                    YogaPhotoView(media: media, height: CGFloat(LayoutMetrics.artworkHeroHeight))
                }
                header
                if !scheduleOnly {
                    startButton
                }
                scheduleSection
                stepsSection
            }
            .padding()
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
                }
                .accessibilityLabel(Text("Info"))
                .accessibilityIdentifier("yoga.info")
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
        VStack(alignment: .leading, spacing: 8) {
            Text(plan.title)
                .font(CadenceType.title)
            if !plan.summary.isEmpty {
                Text(plan.summary)
                    .font(CadenceType.body)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                Label("\(max(1, plan.plannedDurationSeconds / 60)) min", systemImage: "clock")
                Label("\(plan.poseCount) poses", systemImage: "figure.yoga")
                Label(YogaLevelLabel.localized(plan.level), systemImage: "chart.bar")
            }
            .font(CadenceType.captionSemibold)
            .foregroundStyle(.secondary)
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
                initialDate: scheduleOnly ? initialScheduleDate : nil,
                forcedOn: scheduleOnly,
                onSaved: scheduleOnly ? { onScheduled?() } : nil)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.secondary,
                            in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var startButton: some View {
        Button {
            startRoutine = true
        } label: {
            Label("Start routine", systemImage: "play.fill")
                .font(CadenceType.bodySemibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(CadencePrimaryButtonStyle())
        .accessibilityIdentifier("yoga.startRoutine")
    }

    private var allExpanded: Bool {
        expansion.isAllExpanded(plan.steps.map(\.id))
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            YogaPosesSectionHeader(allExpanded: allExpanded, onToggleAll: toggleAll)
            ForEach(plan.steps) { step in
                YogaAsanaRow(step: step,
                             text: step.pose.text(for: locale.identifier),
                             isExpanded: expansion.isExpanded(step.id),
                             onToggle: { toggle(step) },
                             onInfo: { poseInfoStep = step })
            }
        }
    }

    private func toggle(_ step: YogaRoutinePlan.Step) {
        withAnimation(.easeInOut(duration: 0.18)) {
            expansion.toggle(step.id)
        }
    }

    private func toggleAll() {
        withAnimation(.easeInOut(duration: 0.18)) {
            if allExpanded {
                expansion.collapseAll()
            } else {
                expansion.expandAll(plan.steps.map(\.id))
            }
        }
    }
}
