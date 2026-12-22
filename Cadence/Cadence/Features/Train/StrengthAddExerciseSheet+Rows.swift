import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension StrengthAddExerciseSheet {
    func addRow(_ entry: ExerciseCatalogEntry) -> some View {
        HStack(spacing: 12) {
            ExerciseThumbnail(
                imageName: entry.imageName,
                exerciseID: entry.id,
                customPhotoCount: entry.customPhotoCount,
                compact: true,
                slotID: "strength.add.search",
                accessibilityIdentifierSuffix: entry.id.uuidString)
            Text(verbatim: entry.name.localizedExerciseName)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            Image(systemName: "plus")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.strength).accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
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
