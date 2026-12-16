import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Previous: last five completed strength workouts, each an immutable template.
struct WatchPreviousListView: View {
    @Environment(\.modelContext) private var context
    @State private var workouts: [WatchPreviousWorkout] = []
    @State private var loaded = false

    var body: some View {
        List {
            if loaded && workouts.isEmpty {
                Text(WatchPreviousWorkout.emptyMessage)
                    .font(WatchType.body)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchStrength.previous.empty")
            }
            ForEach(workouts) { workout in
                NavigationLink {
                    WatchPreviousDetailView(workout: workout)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.title)
                            .font(WatchType.bodySemibold)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(workout.completedAt.formatted(.relative(presentation: .named)))
                            .foregroundStyle(WatchTone.secondary)
                        Text(workout.summary)
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(workout.preview)
                            .foregroundStyle(WatchTone.secondary)
                            .lineLimit(2)
                    }
                    .font(WatchType.caption)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("watchStrength.previous.\(workout.id.uuidString)")
            }
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Previous")
        .onAppear {
            workouts = WatchLiftSources.load(from: context)
            loaded = true
        }
    }
}

struct WatchPreviousDetailView: View {
    let workout: WatchPreviousWorkout
    @State private var reuseWorkout = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(workout.completedAt, format: .dateTime.month().day().year())
                    .foregroundStyle(WatchTone.secondary)
                Text(workout.summary)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(workout.structureLines, id: \.self) { line in
                    Text(line)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                }
                Button {
                    reuseWorkout = true
                } label: {
                    Label("Start", systemImage: "play.fill")
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchStrength.previous.reuse")
            }
            .font(WatchType.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(workout.title)
        .navigationDestination(isPresented: $reuseWorkout) {
            WatchStrengthPreview(launch: workout.launch)
        }
    }
}
