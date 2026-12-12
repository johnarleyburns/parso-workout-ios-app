import SwiftUI
import CadenceCore

/// Built-in fydb++ routine. The main page stays focused on the sequence and
/// starting; photo, provenance, license, and evidence live behind Info.
struct YogaRoutineDetailView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @State private var startRoutine = false
    @State private var showInfo = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                startButton
                stepsSection
            }
            .padding()
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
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
        .navigationDestination(isPresented: $startRoutine) {
            YogaRoutinePlayerView(plan: plan, catalog: catalog, onFinish: onFinish)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(plan.title)
                .font(.title2.bold())
            if !plan.summary.isEmpty {
                Text(plan.summary)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                Label("\(plan.plannedDurationSeconds / 60) min", systemImage: "clock")
                Label("\(plan.poseCount) poses", systemImage: "figure.yoga")
                Label(YogaLevelLabel.localized(plan.level), systemImage: "chart.bar")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
    }

    private var startButton: some View {
        Button {
            startRoutine = true
        } label: {
            Label("Start routine", systemImage: "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("yoga.startRoutine")
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Poses")
                .font(.headline)
            ForEach(plan.steps) { step in
                HStack(alignment: .top, spacing: 12) {
                    Text(verbatim: "\(step.id + 1)")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.pose.text(for: locale.identifier).name)
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 6) {
                            if !step.pose.sanskritName.isEmpty {
                                Text(step.pose.sanskritName)
                                    .italic()
                            }
                            if step.side != "none", !step.side.isEmpty {
                                Text(step.side.capitalized)
                            }
                            Text("\(step.holdSeconds) sec")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2)
            }
        }
    }
}
