import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Goal and target zone, on the start page itself. The goal is a time or a
/// distance; choosing one clears the other.
struct WatchCardioGoalOptions: View {
    /// Empty when nothing would measure the distance.
    let distances: [CardioGoalPreset]
    @Binding var goalDurationSeconds: Int?
    @Binding var goalDistanceMeters: Double?
    @Binding var goalZone: Int?
    @State private var showsDistance = false

    private let goalDurationChoices = [15, 30, 45, 60]

    private var picksDistance: Bool { showsDistance && !distances.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Goal")
                .watchCaptionSemibold()
            if !distances.isEmpty {
                HStack(spacing: 4) {
                    goalButton(Text("Time"), selected: !picksDistance,
                               identifier: "watch.cardio.goal.kind.time") { showsDistance = false }
                    goalButton(Text("Distance"), selected: picksDistance,
                               identifier: "watch.cardio.goal.kind.distance") { showsDistance = true }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                goalButton(Text("None"),
                           selected: goalDurationSeconds == nil && goalDistanceMeters == nil,
                           identifier: "watch.cardio.goal.none") {
                    (goalDurationSeconds, goalDistanceMeters) = (nil, nil)
                }
                if picksDistance {
                    ForEach(distances) { preset in
                        goalButton(Text(verbatim: preset.title),
                                   selected: goalDistanceMeters == preset.meters,
                                   identifier: "watch.cardio.goal.distance.\(Int(preset.meters))") {
                            (goalDurationSeconds, goalDistanceMeters) = (nil, preset.meters)
                        }
                    }
                } else {
                    ForEach(goalDurationChoices, id: \.self) { minutes in
                        goalButton(Text("\(minutes) min"),
                                   selected: goalDurationSeconds == minutes * 60,
                                   identifier: "watch.cardio.goal.duration.\(minutes)") {
                            (goalDurationSeconds, goalDistanceMeters) = (minutes * 60, nil)
                        }
                    }
                }
            }
            Text("Zone")
                .foregroundStyle(WatchTone.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                goalButton(Text("None"),
                           selected: goalZone == nil,
                           identifier: "watch.cardio.goal.zone.none") {
                    goalZone = nil
                }
                ForEach(1...5, id: \.self) { zone in
                    goalButton(Text("Zone \(zone)"),
                               selected: goalZone == zone,
                               identifier: "watch.cardio.goal.zone.\(zone)") {
                        goalZone = zone
                    }
                }
            }
        }
        .watchCaptionSemibold()
    }

    private func goalButton(_ text: Text, selected: Bool,
                            identifier: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            text
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? WatchTone.accentSoft : WatchTone.surface,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? WatchTone.accent : Color.clear, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
