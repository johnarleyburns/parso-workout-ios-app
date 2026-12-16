import SwiftUI
import CadenceCore

/// P002: one Progress shell. TrainingProgressView owns the navigation stack,
/// question picker and analytics data owner; tablet/compact layout is chosen
/// inside ProgressAnalyticsView with DashboardLayoutPolicy so the selected
/// analysis is mounted exactly once and its scroll/task state survives resize.
struct AdaptiveProgressRoot: View {
    var body: some View {
        TrainingProgressView()
    }
}

struct AdaptiveSettingsRoot: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if sizeClass == .regular {
            NavigationSplitView {
                List {
                    Label("Settings", systemImage: "gearshape")
                        .cadenceFont(.bodySemibold)
                    Label("Workout", systemImage: "figure.strengthtraining.traditional")
                    Label("Health & Sensors", systemImage: "heart.text.square")
                    Label("Watch Sync", systemImage: "applewatch")
                    Label("Data & Privacy", systemImage: "lock.shield")
                }
                .navigationTitle("Settings")
            } detail: {
                SettingsView()
            }
        } else {
            SettingsView()
        }
    }
}

/// P003: SessionView owns the adaptive phone/tablet split and keeps its
/// active/inspected exercise state in one mounted instance. The shell keeps a
/// single stable NavigationStack slot at every width so resizing cannot
/// recreate the session or reset its active exercise.
struct AdaptiveSessionRoot: View {
    @Bindable var session: WorkoutSession

    var body: some View {
        NavigationStack {
            SessionView(session: session)
        }
    }
}
