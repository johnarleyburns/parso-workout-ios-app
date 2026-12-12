import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    // MARK: Unplanned list footer

    @ViewBuilder
    var addExerciseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    pickerPresented = true
                } label: {
                    Text("Add exercise")
                        .font(CadenceType.bodySemibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("session.addExercise")
                .accessibilityHint("Choose another movement for this workout.")

                Button {
                    suggestExercise()
                } label: {
                    Label("Suggest", systemImage: "wand.and.stars")
                        .font(CadenceType.bodySemibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("session.coachExercise")
                .accessibilityLabel("Suggest an exercise")
                .accessibilityHint("Asks the coach for a movement that fits this workout.")
            }

            if !recentExerciseNames.isEmpty {
                Text("Recent")
                    .font(CadenceType.bodySemibold)
                    .accessibilityAddTraits(.isHeader)
                Menu {
                    ForEach(recentExerciseNames, id: \.self) { name in
                        Button(name.localizedExerciseName) {
                            addRecentExercise(named: name)
                        }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(.secondary)
                        Text("Add recent: \(recentExerciseNames.first?.localizedExerciseName ?? "")")
                            .font(CadenceType.bodyMedium)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.down")
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: 48)
                    .padding(.horizontal, 12)
                    .background(.background.secondary,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("session.recentExercise.picker")
                .accessibilityHint("Adds the selected recent exercise")
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    func addRecentExercise(named name: String) {
        guard let exercise = try? WorkoutRepository.findOrCreateExercise(named: name, in: context) else {
            return
        }
        handleExercisePickerSelection(exercise)
        expandedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
    }
}
