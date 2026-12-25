import SwiftUI

/// Goal duration and target zone choices shown on the cardio setup screen.
struct WatchCardioGoalOptions: View {
    @Binding var goalDurationSeconds: Int?
    @Binding var goalZone: Int?

    private let goalDurationChoices = [15, 30, 45, 60]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Goal")
                .watchCaptionSemibold()
            Text("Duration")
                .foregroundStyle(WatchTone.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                goalButton(Text("None"),
                           selected: goalDurationSeconds == nil,
                           identifier: "watch.cardio.goal.duration.none") {
                    goalDurationSeconds = nil
                }
                ForEach(goalDurationChoices, id: \.self) { minutes in
                    goalButton(Text("\(minutes) min"),
                               selected: goalDurationSeconds == minutes * 60,
                               identifier: "watch.cardio.goal.duration.\(minutes)") {
                        goalDurationSeconds = minutes * 60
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
        Button(action: action) {
            text
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 36)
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
