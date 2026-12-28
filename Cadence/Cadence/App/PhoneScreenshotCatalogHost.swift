#if DEBUG
import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Replaces RootTabView only for Debug screenshot-catalogue launches. It owns
/// the same environment objects RootTabView provides so every hosted view and
/// sheet behaves like the production presentation root.
@MainActor
struct PhoneScreenshotCatalogHost: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(ActiveWorkoutModel.self) private var active
    @Environment(ContributionCoordinator.self) private var contributions
    @State private var selection: RootTabView.Tab = .home
    @State private var warmupCover = WarmupCoverController()
    @State private var weekSurface = WeekSurfacePresenter()
    @State private var catalogScreen: PhoneScreenshotScreen? = PhoneScreenshotSupport.interfaceScreen
    @State private var readyScreen: PhoneScreenshotScreen?
    @State private var catalogStarted = false
    @State private var storePictureReady = false
    @State private var fixtures = PhoneScreenshotFixtures()

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if let picture = PhoneStorePicture.requested {
                if storePictureReady {
                    PhoneStorePictureContent(picture: picture, fixtures: fixtures)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else if let screen = catalogScreen, readyScreen == screen {
                PhoneScreenshotCatalogContent(screen: screen, fixtures: fixtures)
                    .id(screen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(warmupCover)
        .environment(weekSurface)
        .environment(\.rootTabSelection, $selection)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            guard !catalogStarted else { return }
            catalogStarted = true
            // Unstructured task: a SwiftUI .task can be cancelled by a
            // transient view update while a heavy workout screen is mounting,
            // which stranded the catalogue at PREPARING. The catalogue owns
            // its own lifetime until it publishes READY/ACK transitions.
            Task { @MainActor in await runCatalogIfNeeded() }
        }
    }

    @MainActor
    private func prepareScreen(_ screen: PhoneScreenshotScreen) async {
        await fixtures.prepare(screen: screen, context: context, settings: settings,
                               active: active, model: model, contributions: contributions)
        readyScreen = screen
        let extra = fixtures.extraSettleMilliseconds(for: screen)
        try? await Task.sleep(for: .milliseconds(350 + extra))
        guard !Task.isCancelled else { return }
        PhoneScreenshotSupport.publishCatalogState("READY:\(screen.rawValue)")
    }

    @MainActor
    private func runCatalogIfNeeded() async {
        ScreenshotSupport.seedIfRequested(container: context.container)
        // Its titles are English; the store pictures are shown in every language.
        if PhoneStorePicture.requested == nil {
            fixtures.seedCatalogFixturesIfRequested(in: context)
        }
        if let picture = PhoneStorePicture.requested {
            await PhoneStoreSamples.prepare(picture, context: context, settings: settings,
                                            active: active, fixtures: fixtures)
            storePictureReady = true
        } else if PhoneScreenshotSupport.isCatalogAutoLaunch {
            for screen in PhoneScreenshotScreen.allCases {
                guard !Task.isCancelled else { return }
                let raw = screen.rawValue
                PhoneScreenshotSupport.publishCatalogState("PREPARING:\(raw)")
                catalogScreen = screen
                readyScreen = nil
                await prepareScreen(screen)
                // The capture script holds READY while `simctl io screenshot`
                // runs; heavy real views can take minutes to rasterize on CI,
                // so wait well past a single screenshot before giving up.
                let deadline = Date().addingTimeInterval(600)
                var acknowledged = false
                while Date() < deadline {
                    guard !Task.isCancelled else { return }
                    if PhoneScreenshotSupport.readCatalogState() == "ACK:\(raw)" {
                        acknowledged = true
                        break
                    }
                    try? await Task.sleep(for: .milliseconds(150))
                }
                guard acknowledged else {
                    PhoneScreenshotSupport.publishCatalogState("ERROR:ACK_TIMEOUT:\(raw)")
                    return
                }
                try? await Task.sleep(for: .milliseconds(150))
            }
            PhoneScreenshotSupport.publishCatalogState("DONE")
        } else if let screen = PhoneScreenshotSupport.interfaceScreen {
            catalogScreen = screen
            readyScreen = nil
            await prepareScreen(screen)
        }
    }
}
#endif
