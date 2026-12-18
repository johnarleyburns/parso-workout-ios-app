import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    // MARK: Unplanned list footer

    private var addExerciseButton: some View {
        Button {
            pickerPresented = true
        } label: {
            Text("Add exercise")
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(CadenceSecondaryButtonStyle())
        .accessibilityIdentifier("session.addExercise")
        .accessibilityHint("Choose another movement for this workout.")
    }

    private var suggestExerciseButton: some View {
        Button {
            suggestExercise()
        } label: {
            Label("Suggest", systemImage: "wand.and.stars")
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(CadenceSecondaryButtonStyle())
        .accessibilityIdentifier("session.coachExercise")
        .accessibilityLabel("Suggest an exercise")
        .accessibilityHint("Asks the coach for a movement that fits this workout.")
    }

    @ViewBuilder
    var addExerciseSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CadenceTheme.cardSpacing) {
                    addExerciseButton
                    suggestExerciseButton
                }
                VStack(spacing: CadenceTheme.cardContentGap) {
                    addExerciseButton
                    suggestExerciseButton
                }
            }

            if !recentExerciseNames.isEmpty {
                Text("Recent")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Menu {
                    ForEach(recentExerciseNames, id: \.self) { name in
                        Button(name.localizedExerciseName) {
                            addRecentExercise(named: name)
                        }
                    }
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: CadenceTheme.rowIconColumn)
                        Text("Add recent: \(recentExerciseNames.first?.localizedExerciseName ?? "")")
                            .cadenceFont(.bodyMedium)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .background(CadenceTheme.raisedSurface,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .cadenceStableMenu()
                .accessibilityIdentifier("session.recentExercise.picker")
                .accessibilityHint("Adds the selected recent exercise")
            }
        }
    }

    func addRecentExercise(named name: String) {
        guard let exercise = try? WorkoutRepository.findOrCreateExercise(named: name, in: context) else {
            return
        }
        handleExercisePickerSelection(exercise)
        inspectedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
    }
}
