import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension StrengthAddExerciseSheet {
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
