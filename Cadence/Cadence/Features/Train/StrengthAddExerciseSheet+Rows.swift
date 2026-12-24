import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension StrengthAddExerciseSheet {
    /// The whole card opens the exercise details.
    func bestFitCard(_ suggestion: SuggestedWorkoutExercise) -> some View {
        Button {
            openPreview(for: suggestion)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BEST FIT")
                        .cadenceFont(.sectionLabel)
                        .foregroundStyle(CadenceTheme.strength)
                    Text(verbatim: suggestion.name.localizedExerciseName)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: reasonLine(for: suggestion))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(CadenceTheme.cardInset)
            .background(CadenceTheme.strength.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius, style: .continuous)
                    .strokeBorder(CadenceTheme.strength.opacity(0.35), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("strength.add.bestFit")
    }

    func addRow(_ entry: ExerciseCatalogEntry) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: entry.name.localizedExerciseName)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
        .accessibilityIdentifier("strength.add.search.\(entry.id.uuidString)")
    }

    func reasonLine(for exercise: SuggestedWorkoutExercise) -> String {
        let top = exercise.contributions.max {
            $0.plannedSetContribution < $1.plannedSetContribution
        }
        let muscle = top?.muscleID
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ") ?? ""
        if !muscle.isEmpty {
            return String(localized: "\(muscle) is behind")
        }
        return String(localized: "\(exercise.plannedSets) sets · \(exercise.repRange.lowerBound)–\(exercise.repRange.upperBound) reps")
    }
}
