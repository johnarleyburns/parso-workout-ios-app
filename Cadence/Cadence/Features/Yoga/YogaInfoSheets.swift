import SwiftUI
import CadenceCore

/// Routine-level reference material: photo, attribution, provenance, evidence,
/// and safety. Kept off the routine page so the practice path stays uncluttered.
struct YogaRoutineInfoView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog

    @Environment(\.dismiss) private var dismiss

    private var routine: YogaRoutine? { catalog.routine(plan.id) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let media = plan.steps.first?.pose.media {
                        YogaPhotoView(media: media, height: 240)
                        Text(verbatim: media.attribution)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let routine {
                        provenanceSection(routine)
                        evidenceSection(routine)
                    }
                }
                .padding()
            }
            .navigationTitle("Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func provenanceSection(_ routine: YogaRoutine) -> some View {
        let provenance = routine.provenance
        return VStack(alignment: .leading, spacing: 8) {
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
        if !routine.science.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("The Science")
                    .font(.headline)
                ForEach(routine.science) { reference in
                    YogaEvidenceRow(reference: reference)
                }
            }
        }
        if !routine.safety.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Safety")
                    .font(.headline)
                ForEach(routine.safety) { reference in
                    YogaEvidenceRow(reference: reference)
                }
            }
        }
        if !routine.evidenceNote.isEmpty {
            Text(routine.evidenceNote)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Pose-level reference material for the active routine. The main practice
/// screen stays focused on the timer and asana name.
struct YogaPoseInfoView: View {
    let step: YogaRoutinePlan.Step
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog
    let locale: Locale

    @Environment(\.dismiss) private var dismiss

    private var text: YogaPoseText { step.pose.text(for: locale.identifier) }
    private var routine: YogaRoutine? { catalog.routine(plan.id) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let media = step.pose.media {
                        YogaPhotoView(media: media, height: 220)
                        Text(verbatim: media.attribution)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(text.name)
                            .font(.title2.bold())
                        if !step.pose.sanskritName.isEmpty {
                            Text(step.pose.sanskritName)
                                .font(.subheadline)
                                .italic()
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !text.instructions.isEmpty {
                        Text(text.instructions)
                            .font(.body)
                    }
                    if !step.cue.isEmpty {
                        Text(step.cue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !text.breathCue.isEmpty {
                        Label(text.breathCue, systemImage: "wind")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    bulletSection("Alignment cues", values: text.cues)
                    bulletSection("Modifications", values: text.modifications)
                    bulletSection("Avoid if", values: text.avoidIf)
                    if let routine {
                        Disclosures(routine: routine)
                    }
                }
                .padding()
            }
            .navigationTitle("Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func bulletSection(_ title: LocalizedStringKey, values: [String]) -> some View {
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                ForEach(values, id: \.self) { value in
                    Text(verbatim: "• \(value)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private struct Disclosures: View {
        let routine: YogaRoutine

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                if !routine.provenance.source.isEmpty {
                    LabeledContent("Source", value: routine.provenance.source)
                }
                if !routine.provenance.license.isEmpty {
                    LabeledContent("License", value: routine.provenance.license)
                }
                if !routine.science.isEmpty {
                    Text("The Science")
                        .font(.headline)
                        .padding(.top, 4)
                    ForEach(routine.science) { reference in
                        YogaEvidenceRow(reference: reference)
                    }
                }
                if !routine.safety.isEmpty {
                    Text("Safety")
                        .font(.headline)
                        .padding(.top, 4)
                    ForEach(routine.safety) { reference in
                        YogaEvidenceRow(reference: reference)
                    }
                }
            }
        }
    }
}

private struct YogaEvidenceRow: View {
    let reference: YogaEvidenceReference

    var body: some View {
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
