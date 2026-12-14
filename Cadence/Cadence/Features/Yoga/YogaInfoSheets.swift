import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Routine-level reference material: provenance, evidence, safety, and the
/// image credits. The practice surfaces keep their photos; attribution lives
/// at the bottom of this sheet.
struct YogaRoutineInfoView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog

    @Environment(\.dismiss) private var dismiss

    private var routine: YogaRoutine? { catalog.routine(plan.id) }

    var body: some View {
        VStack(spacing: 0) {
            CadenceSheetHeader(title: "Info", subtitle: plan.title, onClose: { dismiss() })
                .padding(.horizontal, CGFloat(LayoutMetrics.pagePadding))
                .padding(.top, CGFloat(LayoutMetrics.pagePadding))
                .padding(.bottom, CGFloat(LayoutMetrics.sectionHeaderSpacing))
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.sectionSpacing)) {
                    if let media = plan.media ?? plan.steps.first?.pose.media {
                        YogaPhotoView(media: media, height: CGFloat(LayoutMetrics.artworkInfoHeight))
                    }
                    if let routine {
                        provenanceSection(routine)
                        evidenceSection(routine)
                    }
                    YogaImageAttributionSection(
                        media: (plan.media.map { [$0] } ?? [])
                            + plan.steps.compactMap(\.pose.media))
                }
                .padding(CGFloat(LayoutMetrics.pagePadding))
            }
        }
        .background(CadenceTheme.groupedSurface)
        .cadenceSheetChrome()
    }

    private func provenanceSection(_ routine: YogaRoutine) -> some View {
        let provenance = routine.provenance
        return VStack(alignment: .leading, spacing: 8) {
            CadenceSectionHeader("Provenance")
            if !provenance.source.isEmpty {
                LabeledContent("Source", value: provenance.source)
            }
            if !provenance.license.isEmpty {
                LabeledContent("License", value: provenance.license)
            }
            if !provenance.changes.isEmpty {
                Text(provenance.changes)
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
            Text(provenance.isExactPublishedSequence
                 ? String(localized: "Exact published sequence")
                 : String(localized: "Adapted sequence"))
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func evidenceSection(_ routine: YogaRoutine) -> some View {
        if !routine.science.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                CadenceSectionHeader("The Science")
                ForEach(routine.science) { reference in
                    YogaEvidenceRow(reference: reference)
                }
            }
        }
        if !routine.safety.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                CadenceSectionHeader("Safety")
                ForEach(routine.safety) { reference in
                    YogaEvidenceRow(reference: reference)
                }
            }
        }
        if !routine.evidenceNote.isEmpty {
            Text(routine.evidenceNote)
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Pose-level reference material for a routine or a standalone Find pose.
/// Practice surfaces stay focused on the timer and asana name; descriptive
/// text lives here behind the info button.
struct YogaPoseInfoView: View {
    let pose: YogaPose
    let cue: String
    let routine: YogaRoutine?
    let locale: Locale

    @Environment(\.dismiss) private var dismiss

    init(step: YogaRoutinePlan.Step, plan: YogaRoutinePlan,
         catalog: YogaCatalog, locale: Locale) {
        self.pose = step.pose
        self.cue = step.cue
        self.routine = catalog.routine(plan.id)
        self.locale = locale
    }

    init(pose: YogaPose, locale: Locale) {
        self.pose = pose
        self.cue = ""
        self.routine = nil
        self.locale = locale
    }

    private var text: YogaPoseText { pose.text(for: locale.identifier) }

    var body: some View {
        VStack(spacing: 0) {
            CadenceSheetHeader(title: "Info", subtitle: text.name, onClose: { dismiss() })
                .padding(.horizontal, CGFloat(LayoutMetrics.pagePadding))
                .padding(.top, CGFloat(LayoutMetrics.pagePadding))
                .padding(.bottom, CGFloat(LayoutMetrics.sectionHeaderSpacing))
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.sectionSpacing)) {
                    if let media = pose.media {
                        YogaPhotoView(media: media, height: CGFloat(LayoutMetrics.artworkInfoHeight))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(text.name)
                            .font(CadenceType.title)
                        if !pose.sanskritName.isEmpty {
                            Text(pose.sanskritName)
                                .font(CadenceType.body)
                                .italic()
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !text.instructions.isEmpty {
                        Text(text.instructions)
                            .font(CadenceType.body)
                    }
                    if !cue.isEmpty {
                        Text(cue)
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !text.breathCue.isEmpty {
                        Label(text.breathCue, systemImage: "wind")
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                    }
                    bulletSection("Alignment cues", values: text.cues)
                    bulletSection("Modifications", values: text.modifications)
                    bulletSection("Avoid if", values: text.avoidIf)
                    if let routine {
                        Disclosures(routine: routine)
                    }
                    YogaImageAttributionSection(
                        media: pose.media.map { [$0] } ?? [])
                }
                .padding(CGFloat(LayoutMetrics.pagePadding))
            }
        }
        .background(CadenceTheme.groupedSurface)
        .cadenceSheetChrome()
    }

    @ViewBuilder
    private func bulletSection(_ title: LocalizedStringKey, values: [String]) -> some View {
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                CadenceSectionHeader(title)
                ForEach(values, id: \.self) { value in
                    Text(verbatim: "• \(value)")
                        .font(CadenceType.body)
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
                    CadenceSectionHeader("The Science")
                        .padding(.top, 4)
                    ForEach(routine.science) { reference in
                        YogaEvidenceRow(reference: reference)
                    }
                }
                if !routine.safety.isEmpty {
                    CadenceSectionHeader("Safety")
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
                    .font(CadenceType.captionSemibold)
            } else {
                Text(reference.title)
                    .font(CadenceType.captionSemibold)
            }
            Text(verbatim: [reference.authors, String(reference.year), reference.journal]
                .filter { !$0.isEmpty }
                .joined(separator: " · "))
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
        }
    }
}


/// Photo credits for every image shown on the parent practice surface. Public
/// domain / CC BY-SA requires visible attribution, but it belongs at the very
/// bottom of the reference sheet rather than under each photo.
private struct YogaImageAttributionSection: View {
    let media: [YogaMedia]

    private var attributions: [String] {
        var seen = Set<String>()
        return media.compactMap { item in
            let value = item.attribution.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, seen.insert(value).inserted else { return nil }
            return value
        }
    }

    var body: some View {
        if !attributions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                CadenceSectionHeader("Image attribution")
                ForEach(attributions, id: \.self) { attribution in
                    Text(verbatim: attribution)
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 12)
        }
    }
}
