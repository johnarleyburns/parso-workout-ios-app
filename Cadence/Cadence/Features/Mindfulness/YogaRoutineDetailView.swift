import SwiftUI
import CadenceCore

/// Built-in fydb++ routine: photo, pose sequence, evidence, and provenance.
/// The routine is read-only; Cladiron never writes back to the catalog.
struct YogaRoutineDetailView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog

    @Environment(\.locale) private var locale
    @State private var startRoutine = false

    private var routine: YogaRoutine? { catalog.routine(plan.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let first = plan.steps.first {
                    YogaPhotoView(media: first.pose.media, height: 260)
                    if let media = first.pose.media {
                        Text(verbatim: media.attribution)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                header
                startButton
                stepsSection
                if let routine {
                    provenanceSection(routine)
                    evidenceSection(routine)
                }
            }
            .padding()
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $startRoutine) {
            YogaRoutinePlayerView(plan: plan)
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
        .accessibilityIdentifier("mindfulness.startRoutine")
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
                    if step.pose.media != nil {
                        Image(systemName: "photo")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder
    private func provenanceSection(_ routine: YogaRoutine) -> some View {
        let provenance = routine.provenance
        VStack(alignment: .leading, spacing: 8) {
            Text("Provenance")
                .font(.headline)
            if !provenance.source.isEmpty {
                LabeledContent("Source", value: provenance.source)
            }
            if !provenance.license.isEmpty {
                LabeledContent("License", value: provenance.license)
            }
            if !provenance.changes.isEmpty {
                Text(provenance.changes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(provenance.isExactPublishedSequence
                 ? String(localized: "Exact published sequence")
                 : String(localized: "Adapted sequence"))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func evidenceSection(_ routine: YogaRoutine) -> some View {
        if !routine.science.isEmpty || !routine.safety.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if !routine.science.isEmpty {
                    Text("The Science")
                        .font(.headline)
                    ForEach(routine.science) { reference in
                        evidenceRow(reference)
                    }
                }
                if !routine.safety.isEmpty {
                    Text("Safety")
                        .font(.headline)
                        .padding(.top, 4)
                    ForEach(routine.safety) { reference in
                        evidenceRow(reference)
                    }
                }
                if !routine.evidenceNote.isEmpty {
                    Text(routine.evidenceNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func evidenceRow(_ reference: YogaEvidenceReference) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let url = URL(string: reference.url), !reference.url.isEmpty {
                Link(reference.title, destination: url)
                    .font(.caption.weight(.semibold))
            } else {
                Text(reference.title)
                    .font(.caption.weight(.semibold))
            }
            Text(verbatim: [reference.authors, String(reference.year), reference.journal]
                .filter { !$0.isEmpty }
                .joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
