import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Field test of 2026-12-24: Watch heart rate, phone Home and Watch faces.
struct FieldTest20261224Tests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func phone(_ path: String) throws -> String { try source("Cadence/Cadence/\(path)") }
    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }
    private func chunk(_ text: String, from: String, to: String) throws -> String {
        let start = try #require(text.range(of: from))
        let end = try #require(text.range(of: to, range: start.upperBound..<text.endIndex))
        return String(text[start.lowerBound..<end.lowerBound])
    }

    // MARK: Watch heart rate

    @Test func mirroredReadingsCountBeforeAnyWorkoutExists() {
        let reserved = UUID(), request = UUID(), epoch = UUID()
        let packet = WatchHRMirrorPacket(
            phoneWorkoutSessionID: reserved, watchRequestID: request, captureEpoch: epoch,
            sampleEnd: now.timeIntervalSince1970, bpm: 88)
        // Connect screen and warm-up: only the reserved identity is known.
        let live = WatchHRMirrorRouting.liveSessionID(requested: reserved, workout: nil)
        #expect(WatchHRMirrorRouting.decide(packet, activeSessionID: live, activeRequestID: request,
                                            routeCaptureEpoch: epoch, now: now) == .accept)
        #expect(WatchHRMirrorRouting.decide(packet, activeSessionID: nil, activeRequestID: request,
                                            routeCaptureEpoch: epoch, now: now) == .rejectedRoute)
        #expect(WatchHRMirrorRouting.liveSessionID(requested: nil, workout: epoch) == epoch)
    }

    @Test func thePhoneRoutesBothBackgroundPathsByTheReservedIdentity() throws {
        let model = try phone("App/AppModel.swift")
        #expect(model.components(separatedBy: "activeSessionID: liveWatchHRSessionID").count - 1 == 2)
        #expect(!model.contains("activeSessionID: currentPhoneWorkoutSessionID"))
    }

    @MainActor
    @Test func connectStartsRepairsOrWaitsForTheKnownState() {
        let relay = WatchHRRelay()
        func action(after seconds: TimeInterval) -> WatchHRRelay.ConnectAction {
            relay.connectAction(requestedType: "strength", currentType: "strength",
                                now: now.addingTimeInterval(seconds))
        }
        #expect(action(after: 0) == .start)
        let id = UUID()
        relay.begin(requestID: id, now: now)
        #expect(action(after: 1) == .wait)
        #expect(action(after: 20) == .repair)
        #expect(relay.receive(bpm: 90, requestID: id, now: now.addingTimeInterval(21)))
        #expect(action(after: 25) == .wait)
        #expect(action(after: 60) == .repair, "live but quiet")
        relay.timeout()
        #expect(action(after: 90) == .repair)
        relay.resumeConnecting(now: now.addingTimeInterval(90))
        #expect(relay.isConnecting)
        #expect(relay.activeRequestID == id)
        relay.fail("x")
        #expect(action(after: 120) == .start)
    }

    @Test func aRepeatedStartIsNewerSoTheWatchDoesNotIgnoreIt() {
        let first = WatchHRCommand(action: .start, requestID: UUID(), workoutType: "strength", issuedAt: 1,
                                   phoneWorkoutSessionID: UUID(), captureEpoch: UUID())
        let again = first.reissued(at: 2)
        #expect(again.issuedAt == 2)
        #expect(again.requestID == first.requestID)
        #expect(again.phoneWorkoutSessionID == first.phoneWorkoutSessionID)
        #expect(again.captureEpoch == first.captureEpoch)
        #expect(again.workoutType == first.workoutType)
    }

    @Test func theWatchKeepsAndRestoresTheRouteThatWorksWithTheScreenDimmed() throws {
        let polling = try watch("WatchWorkoutManager+HeartRatePolling.swift")
        let send = try chunk(polling, from: "private func sendHeartRateToPhone()", to: "relaySchedule.recordSend")
        #expect(send.contains("sendHeartRateToMirroredPhone("))
        #expect(!send.contains("session.isReachable else { return }"))
        #expect(polling.contains("restartMirroringIfDue()"))
        #expect(try watch("WatchWorkoutManagerHealthKit.swift").contains("didDisconnectFromRemoteDeviceWithError"))
    }

    @Test func oneConnectButtonWithTheKnownStatusBelow() throws {
        let card = try phone("Features/Shared/PreWorkoutHRLeaves.swift")
        let button = try #require(card.range(of: "Button(\"Connect\")"))
        let status = try #require(card.range(of: "model.watchHRKnownStatus(now: freshnessTick)"))
        #expect(button.lowerBound < status.lowerBound)
        for path in ["Features/Shared/PreWorkoutHRLeaves.swift", "Features/Shared/PreWorkoutHRView.swift",
                     "Features/Train/SessionInfoSheets.swift", "Features/Train/SessionView+Rendering.swift",
                     "App/AppModel.swift", "Localizable.xcstrings"] {
            let text = try phone(path)
            #expect(!text.contains("Reconnect Apple Watch HR"), "\(path)")
            #expect(!text.contains("Check for Live HR"), "\(path)")
        }
    }

    @Test func strengthShowsHeartRateLeftOfTheProgressBar() throws {
        let bar = try chunk(phone("Features/Train/StrengthSetFlowViews.swift"),
                            from: "struct StrengthFocusTopBar", to: "private struct StrengthStepperBlock")
        let heart = try #require(bar.range(of: "StrengthTopBarHeartRate("))
        let progress = try #require(bar.range(of: "strength.progress"))
        #expect(heart.lowerBound < progress.lowerBound)
        #expect(!bar.contains("Color.clear"))
        #expect(try phone("Features/Train/SessionView+StrengthFocusLayout.swift")
            .contains("onHeartRate: { showHRConnect = true }"))
    }

    // MARK: Phone Home

    @Test func theScheduleCardOnlyOpensItsScreen() throws {
        let file = try phone("Features/Home/HomeTodayScheduleCard.swift")
        let card = try chunk(file, from: "struct HomeTodayScheduleCard", to: "private func runChosenAction")
        for gone in ["home.scheduleToday.start", "\"Reschedule\"", "\"Skip\"", "minHeight"] {
            #expect(!card.contains(gone), "\(gone)")
        }
        let title = try #require(card.range(of: "Text(item.title)"))
        let icon = try #require(card.range(of: "HomeTodayScheduleIcon("))
        let chevron = try #require(card.range(of: "chevron.right"))
        #expect(title.lowerBound < icon.lowerBound)
        #expect(icon.lowerBound < chevron.lowerBound)
        #expect(card.contains("onDismiss: runChosenAction"))

        let sheet = try #require(file.range(of: "struct HomeTodayScheduleDetailSheet"))
        let screen = String(file[sheet.lowerBound...])
        for wanted in ["Start this Workout", "\"Reschedule\"", "\"Skip\"", "navigationTitle(\"Your Schedule Today\")"] {
            #expect(screen.contains(wanted), "\(wanted)")
        }
    }

    @Test func scheduledExerciseNamesAreEmptyForUnreadableContent() {
        #expect(HomeTodaySchedulePresenter.exerciseNames(payload: Data("x".utf8), version: 1).isEmpty)
    }

    @Test func homeMarginsKeepCardsClearOfTheScrollBar() throws {
        let scroll = try phone("Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains(".padding(.horizontal, -CGFloat(layout.pagePadding))"))
        #expect(scroll.contains(".padding(.horizontal, CGFloat(layout.pagePadding) + CadenceTheme.rowTextGap)"))
        #expect(try phone("Features/Home/HomeView+WeatherDate.swift")
            .contains(".padding(.horizontal, CadenceTheme.cardInset)"))
        #expect(try phone("Features/Home/HomeWorkoutStartControls.swift")
            .contains(".padding(.leading, CadenceTheme.cardInset)"))
    }

    // MARK: Watch lists and buttons

    @Test func watchExerciseRowsHaveAChevronAndNoPhoto() throws {
        let preview = try chunk(watch("WatchStrengthPreview.swift"),
                                from: "private func exerciseRow(", to: "private func setCount(")
        let add = try chunk(watch("WatchAddExercisePicker+Results.swift"),
                            from: "private func exerciseButton(", to: "func previewScreen(")
        let browse = try chunk(watch("WatchExerciseBrowseView.swift"),
                               from: "private func browseList(", to: ".accessibilityIdentifier(")
        for row in [preview, add, browse] {
            #expect(!row.contains("Thumbnail"))
            #expect(row.contains("chevron.right"))
        }
        #expect(try watch("WatchSetExtraRows.swift").contains("chevron.right"))
    }

    @Test func watchDismissIsBelowTheRepScheme() throws {
        let content = try chunk(watch("WatchStrengthHomeView.swift"), from: "private var content", to: ".overlay(")
        let scheme = try #require(content.range(of: "repSchemeSection"))
        let dismiss = try #require(content.range(of: "WatchBackButton(action: onDismiss)"))
        #expect(scheme.lowerBound < dismiss.lowerBound)
    }

    @Test func watchPartnersEndsWithAGreenDone() throws {
        let body = try chunk(watch("WatchPartnersView.swift"), from: "var body", to: ".listStyle(.plain)")
        let add = try #require(body.range(of: "Section(\"Add partner\")"))
        let done = try #require(body.range(of: "Text(\"Done\")"))
        #expect(add.lowerBound < done.lowerBound)
        #expect(body[done.lowerBound...].contains("WatchPillStyle(kind: .primary)"))
        #expect(!body[done.lowerBound...].contains("chevron"))
    }

    // MARK: Watch top-level faces

    @Test func everyWatchTitleSitsOnTheClockBaseline() throws {
        // Measured on the 46 mm screen: 248 pt tall, clock baseline at 31 pt.
        #expect(WatchTickerPresentation.clockBaseline(screenHeight: 248) == 31)
        let chrome = try watch("WatchPageChrome.swift")
        let screen = try chunk(chrome, from: "struct WatchStatusRowScreen", to: "private struct WatchScreenTitleTopModifier")
        #expect(screen.contains("height: WatchTopRowLayout.titleRowHeight"))
        #expect(screen.contains("WatchTopRowLayout.clockRowInset(proxy.safeAreaInsets.top)"))
        #expect(screen.contains(".offset(y: -drop)"))
    }

    @Test func watchWorkoutsFaceIsCalledHistory() throws {
        #expect(try watch("WatchMyWorkoutsView.swift").contains(".watchScreenTitle(\"History\", showsBack: false)"))
        #expect(try watch("WatchRootViewSupport.swift").contains("case 4: return \"History\""))
    }

    @Test func weekHasAYogaRingFromThePhoneAndUnsentWatchSessions() throws {
        let summary = WatchSync.WeekSummary(sets: 1, setsMinimum: 1, setsTarget: 2, cardioMinutes: 3,
                                            yogaMinutes: 40, yogaTargetMinutes: 120, updatedAt: now)
        let sent = try #require(WatchSync.WeekSummary.from(context: WatchSync.WeekSummary.contextDict(summary)))
        #expect(sent == summary)
        let overlay = WatchWeekLocalOverlay(id: UUID(), weekKey: "w", kind: .yoga, yogaMinutes: 20, completedAt: now)
        let rings = WatchWeekRings.rings(baseline: sent, overlays: [overlay], currentWeekKey: "w")
        #expect(rings.map(\.kind) == [.strength, .cardio, .yoga])
        #expect(rings[2].value == 60)
        #expect(rings[2].progress == 0.5)
        #expect(rings[1].value == 3, "yoga never counts as cardio")
        let lastWeek = WatchWeekRings.rings(baseline: sent, overlays: [overlay], currentWeekKey: "x")
        #expect(lastWeek[2].value == 40)
    }

    @Test func overlaysSavedBeforeYogaStillDecode() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","weekKey":"w","kind":"cardio","sets":0,"moderateEquivalentMinutes":5,"completedAt":0}"#
        let overlay = try JSONDecoder().decode(WatchWeekLocalOverlay.self, from: Data(old.utf8))
        #expect(overlay.yogaMinutes == nil)
        #expect(overlay.moderateEquivalentMinutes == 5)
    }

    @Test func yogaIsPublishedAndTrackedOnBothDevices() throws {
        #expect(try phone("Features/Home/HomeView.swift").contains("yogaMinutes: weeklyIntent?.yogaMinutes ?? 0"))
        #expect(try phone("App/AppModel.swift").contains("current.yogaMinutes == summary.yogaMinutes"))
        #expect(try watch("WatchYogaRoutinePlayerView.swift").contains("recordYogaCompletionOverlay("))
        #expect(try watch("WatchWorkoutManagerSync.swift")
            .contains("WatchMindfulnessSync.shared.acknowledge(id); acknowledgeWeekOverlay(id: id)"))
        let week = try watch("WatchWeekView.swift")
        #expect(week.contains("ring(rings[2]"))
        #expect(week.contains("legendRow(rings[2]"))
        #expect(week.contains(".padding(.top, 10)"))
    }
}
