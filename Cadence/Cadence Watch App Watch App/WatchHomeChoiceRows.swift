import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchRootView {
    /// Newest first, de-duplicated, matching the phone's recent-cardio menu.
    /// Stop after filling the three visible slots so a long history isn't
    /// filtered/mapped on every Home body evaluation.
    var recentCardioTypes: [WorkoutType] {
        var seen = Set<WorkoutType>()
        var recent: [WorkoutType] = []
        for workout in cardioWorkouts where workout.deletedAt == nil {
            guard let type = WorkoutType(cardioType: workout.typeValue), type != .other,
                  seen.insert(type).inserted else { continue }
            recent.append(type)
            if recent.count == HomeRecentCardioChoices.visibleLimit { break }
        }
        return recent
    }

    /// Strength, Cardio, up to three recent cardio types, then All Cardio.
    /// The full modality catalog stays behind the All Cardio row instead of
    /// making the Watch home list scroll through every sport.
    @ViewBuilder
    func homeWorkoutChoiceRows(selection: Binding<WatchHomeWorkoutSelection>,
                               recentCardio: [WorkoutType]) -> some View {
        ForEach(HomeStartList.rows(recentCardio: recentCardio)) { row in
            switch row {
            case .choice(let option):
                choiceRow(option, selection: selection)
            case .more:
                Button {
                    WatchHaptics.tap()
                    showingAllCardio = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "ellipsis.circle")
                            .font(WatchType.body)
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Color.secondary.opacity(0.14), in: Circle())
                        Text("All Cardio")
                            .font(WatchType.bodySemibold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(WatchType.captionSemibold)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .padding(.horizontal, 5)
                    .contentShape(Rectangle())
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
                .accessibilityIdentifier("watch.workoutChoice.moreCardio")
                .accessibilityHint("Shows every cardio workout")
            }
        }
    }

    private func choiceRow(_ option: HomeWorkoutStartChoice,
                           selection: Binding<WatchHomeWorkoutSelection>) -> some View {
        let tint = tint(for: option)
        return Button {
            WatchHaptics.tap()
            selection.wrappedValue.selectAndStart(option)
            selection.wrappedValue.persist()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: option.symbol)
                    .font(WatchType.body)
                    .foregroundStyle(tint)
                    .frame(width: 22, height: 22)
                    .background(tint.opacity(0.16), in: Circle())
                Text(LocalizedStringKey(option.title))
                    .font(WatchType.bodySemibold)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(.secondary)
            }
            .frame(minHeight: 44, alignment: .leading)
            .padding(.horizontal, 5)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 12).fill(tint.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
        .accessibilityIdentifier("watch.workoutChoice.\(option.id)")
        .accessibilityHint("Starts or opens \(option.title)")
    }

    private func tint(for option: HomeWorkoutStartChoice) -> Color {
        switch option {
        case .strength, .cardio(.weights): return WatchTone.accent
        case .quickCardio: return WatchTone.cardio
        case .suggestedCardio: return WatchTone.gold
        case .cardio(.hiit), .cardio(.boxing): return WatchTone.heart
        case .cardio(.swim): return .teal
        case .cardio(.rowing): return WatchTone.cardio
        case .cardio(.cycle), .cardio(.elliptical), .cardio(.stairClimber): return .indigo
        case .cardio(.run), .cardio(.walk): return .orange
        case .cardio(.other): return .pink
        }
    }
}

struct WatchAllCardioPicker: View {
    let onStart: (HomeWorkoutStartChoice) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(HomeStartList.moreChoices(), id: \.id) { option in
                Button {
                    onStart(option)
                    dismiss()
                } label: {
                    Label(LocalizedStringKey(option.title), systemImage: option.symbol)
                        .font(WatchType.body)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.allCardio.\(option.id)")
            }
            .navigationTitle("All Cardio")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("watch.allCardio")
    }
}
