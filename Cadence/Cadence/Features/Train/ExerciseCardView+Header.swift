import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExerciseCardView {
    var headerRow: some View {
        HStack(alignment: .center, spacing: 4) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(context.name.localizedExerciseName)
                        .font(.headline)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if isCurrent {
                        Image(systemName: "arrow.right.circle.fill")
                            .foregroundStyle(.green)
                            .font(.caption)
                    }
                }
                if !isExpanded {
                    Text(SessionRenderModel.collapsedLine(context: context, unit: unit))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("exercise.collapsedSummary.\(context.name)")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)

            // A toolbar-style `Menu` was re-presented on every timer tick
            // (the field report's once-a-second flash). A stable button +
            // dialog keeps the menu state independent of the live workout.
            Button {
                showingOptions = true
            } label: {
                Image(systemName: "ellipsis").font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercise.menu.\(context.name)")
            .accessibilityLabel("Exercise options")
            .confirmationDialog("Exercise options", isPresented: $showingOptions,
                                titleVisibility: .visible) {
                if exercise != nil {
                    Button { onInfo() } label: {
                        Label("Exercise details", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("exercise.info.\(context.name)")
                }
                Button { onChangeExercise() } label: {
                    Label("Change exercise", systemImage: "arrow.triangle.2.circlepath")
                }
                .accessibilityIdentifier("exercise.changeExercise.\(context.name)")
                Button(role: .destructive) { onRemoveExercise() } label: {
                    Label("Remove exercise", systemImage: "trash")
                }
                .accessibilityIdentifier("exercise.removeExercise.\(context.name)")
                Button("Cancel", role: .cancel) {}
            }

            // Expand/collapse is deliberately the last control on the row.
            Button(action: onToggleExpansion) {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(isExpanded ? "exercise.expanded" : "exercise.collapsed")
            .accessibilityValue(context.exerciseID.uuidString)
            .accessibilityLabel("\(context.name), \(compactSummary), \(isExpanded ? "expanded" : "collapsed")")
            .accessibilityAddTraits(.isButton)
        }
    }
}
