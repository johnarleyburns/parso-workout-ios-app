#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Hosts the in-app catalogue screen and tells the simulator capture script
/// when it is mounted. The script acknowledges after its screenshot so the
/// next screen only starts once the current frame has been captured.
struct WatchScreenshotCatalogView: View {
    let screen: WatchScreenshotScreen
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @State private var fixtures = WatchScreenshotFixtures()
    @State private var readyScreen: WatchScreenshotScreen?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if readyScreen == screen {
                WatchScreenshotCatalogContent(screen: screen, fixtures: fixtures)
                    .id(screen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: screen) {
            await prepareFixture()
        }
    }

    @MainActor
    private func prepareFixture() async {
        guard readyScreen != screen else { return }
        await fixtures.prepare(screen: screen, context: context, settings: settings)
        readyScreen = screen
        try? await Task.sleep(for: .milliseconds(250))
        guard readyScreen == screen, !Task.isCancelled else { return }
        WatchScreenshotSupport.publishCatalogState("READY:\(screen.rawValue)")
    }
}

struct WatchScreenshotCatalogContent: View {
    let screen: WatchScreenshotScreen
    let fixtures: WatchScreenshotFixtures
    @Environment(AppSettings.self) var settings
    @Environment(WatchWorkoutManager.self) var manager

    @State var previewReps: [Int] = [8, 8, 8]
    @State var previewRestSeconds: Int = 60
    @State var customName: String = "Cable Fly"
    @State var customAttribution = WatchCustomExerciseMuscleAttribution(
        primary: [.chest], secondary: [.triceps])
    @State var cardioLocation: WorkoutConfigurationSpec.Location = .outdoor
    @State var cardioLapLength: Double = 25

    var body: some View {
        Group {
            routeHome()
            routeYoga()
            routeStrengthSetup()
            routeStrengthWorkout()
            routeHistory()
            routeCardio()
            routeV4()
        }
    }
}
#endif
