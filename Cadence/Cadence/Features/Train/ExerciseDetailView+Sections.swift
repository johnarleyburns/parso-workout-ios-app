import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceExerciseImages

extension ExerciseDetailView {
    var muscles: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Muscle roles").font(CadenceType.bodySemibold)
            roleRow(String(localized: "Trains directly"), exercise.directMuscles)
            roleRow(String(localized: "Trains indirectly"), exercise.indirectMuscles)
            if !exercise.stabilizerMuscles.isEmpty { roleRow(String(localized: "Stabilises"), exercise.stabilizerMuscles) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A compact visual summary of the same volume roles used by the weekly
    /// ledger: primary muscles receive a full green bar, and indirect muscles
    /// receive a half yellow bar. This intentionally contains no set counts;
    /// set counts belong to a workout, not to an exercise definition.
    var volumeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Volume").font(CadenceType.bodySemibold)
            ForEach(volumeMuscles, id: \.group) { muscle in
                HStack(spacing: 10) {
                    Text(muscle.group.displayName)
                        .font(CadenceType.body)
                        .frame(width: 116, alignment: .leading)
                    ProgressView(value: muscle.primary ? 1 : 0.5)
                        .tint(muscle.primary ? .green : .yellow)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(muscle.primary ? "Primary" : "Indirect")
            }
        }
        .cadenceCard()
        .accessibilityIdentifier("exercise.volumeSummary")
    }

    var volumeMuscles: [(group: MuscleGroup, primary: Bool)] {
        let direct = Set(exercise.directMuscles)
        let indirect = Set(exercise.indirectMuscles)
        return MuscleGroup.canonicalOrder.compactMap { group in
            if direct.contains(group) { return (group, true) }
            if indirect.contains(group) { return (group, false) }
            return nil
        }
    }

    var volumeEligibilityNotice: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill").foregroundStyle(.orange)
            Text("This movement is classified as non-volume-eligible, so its sets do not add to weekly muscle-volume totals. It can still be useful for power, conditioning, or skill work.")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .cadenceCard()
        .accessibilityIdentifier("exercise.volumeEligibilityNotice")
    }

    var evidence: some View {
        VStack(alignment: .leading, spacing: 8) {
            if exercise.annotationConfidenceValue == nil {
                Text("Muscle roles for this movement are Cladiron’s own mapping — no published movement analysis is attached.")
                    .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("Direct sets count once toward weekly volume, indirect sets count half, and stabilisers count zero.")
                        .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
                    CitationLink(citation: CitationRegistry.pellandDoseResponse2026, compact: true)
                }
                if exercise.annotationConfidenceValue == .medium {
                    Text("Attribution confidence: medium.").font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
                ForEach(ExerciseEvidence.evidence(forPatternIDs: exercise.movementPatternIDs)) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.displayName).font(CadenceType.bodySemibold)
                        Text(item.summary).font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
                        CoachSourcesLink(citationIds: item.citationIDs, identifier: "exercise.evidence.\(item.id)")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func roleRow(_ label: String, _ groups: [MuscleGroup]) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(CadenceType.bodySemibold).frame(width: 130, alignment: .leading)
            Text(groups.map(\.displayName).joined(separator: ", ")).foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    var instructions: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Instructions")
            ForEach(Array(exercise.localizedInstructions.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(i + 1).")
                        .font(CadenceType.body.monospacedDigit())
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(width: 24, alignment: .trailing)
                    Text(step)
                        .font(CadenceType.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("exercise.instructions")
    }

    var attribution: some View {
        CadenceFlowLayout(spacing: 4) {
            Text("Exercise data:")
                .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
            Link("free-exercise-db (source data and imagery)", destination: ExerciseLibrary.exerciseRepoURL)
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.accentText)
            Text("/").font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
            Link("free-exercise-db++ (annotations)", destination: ExerciseLibrary.exerciseAnnotationRepoURL)
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.accentText)
        }
    }

    // MARK: Helpers

    func tag(_ text: String) -> some View {
        Text(text)
            .font(CadenceType.captionMedium)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(.tint.opacity(0.15), in: Capsule())
            .foregroundStyle(CadenceTheme.accentText)
    }
}
