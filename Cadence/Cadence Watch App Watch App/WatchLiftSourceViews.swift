import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 082 — recent completed lifts in descending date
/// order, each an immutable template.
struct WatchPreviousListView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var workouts: [WatchPreviousWorkout] = []
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if loaded && workouts.isEmpty {
                    Text(WatchPreviousWorkout.emptyMessage)
                        .watchBody()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchStrength.previous.empty")
                }
                ForEach(workouts) { workout in
                    NavigationLink {
                        WatchPreviousDetailView(workout: workout)
                    } label: {
                        WatchTitleSubtitleCard(
                            title: workout.title,
                            subtitle: String(localized: "\(dateText(workout.completedAt)) · \(workout.workingSetCount) \(String(localized: "sets"))"))
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchStrength.previous.\(workout.id.uuidString)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchStrength.previous.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Previous")
        .onAppear {
            workouts = WatchLiftSources.load(from: context)
            loaded = true
        }
    }

    private func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}

/// Cladiron Watch v4 screen 083 — previous lift prescription with Use workout.
struct WatchPreviousDetailView: View {
    let workout: WatchPreviousWorkout
    @Environment(\.dismiss) private var dismiss
    @State private var reuseWorkout = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(
                    title: workout.title,
                    subtitle: String(localized: "\(workout.workingSetCount) \(String(localized: "sets"))"))
                ForEach(workout.structureLines, id: \.self) { line in
                    let parts = line.components(separatedBy: " · ")
                    WatchTitleSubtitleCard(
                        title: parts.first ?? line,
                        subtitle: parts.count > 1 ? parts.dropFirst().joined(separator: " · ") : "")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchStrength.previousDetail.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                WatchHaptics.tap()
                reuseWorkout = true
            } label: {
                Text("Use workout")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .accessibilityIdentifier("watchStrength.previous.reuse")
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(WatchTone.canvas)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Previous lift")
        .navigationDestination(isPresented: $reuseWorkout) {
            WatchStrengthPreview(launch: workout.launch)
        }
    }
}
