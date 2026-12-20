import Foundation
import Testing

/// Completion guards for the iPhone v3 MainActor/fidelity evidence. Runtime
/// visual and device measurements remain BLOCKED on the Linux agent; these
/// guards keep the audited ledger/CSV honest and the single-projection path
/// wired without claiming a runtime pass.
struct IphoneV3CompletionGuardTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func todayBuildsOneProjectionPerRevisionAndPassesItToCardStripAndWhy() throws {
        let presentation = try source("Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift")
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(presentation.contains("struct HomeCoachTodayProjection"))
        #expect(presentation.contains("func homeCoachTodayProjection("))
        #expect(presentation.contains("let history = homeWeeklyCoachHistory("))
        #expect(presentation.contains("selectedPlanID: homeCoachSelectedPlanID"))
        #expect(content.contains("history: HomeWeeklyCoachHistory"))
        #expect(!content.contains("let history = homeWeeklyCoachHistory()"))
        #expect(scroll.contains("let projection = displayedCoachProjection"))
        #expect(scroll.contains(".task(id: homeCoachProjectionRefreshKey)"))
        #expect(scroll.contains("dashboardTopContent(presentation: presentation,"))
        #expect(scroll.contains("history: projection.history"))
    }

    @Test func mainActorAuditCsvCoversAllRowsWithoutClaimingDeviceMeasurements() throws {
        let csv = try source("docs/implementation/mainactor-audit.csv")
        let lines = csv.split(separator: "\n")
        #expect(lines.count == 218, "expected header + 214 audit rows + 3 added v3 surfaces")
        let data = lines.dropFirst()
        #expect(data.contains(where: { $0.hasPrefix("C001,") }))
        #expect(data.contains(where: { $0.hasPrefix("C121,") }))
        #expect(data.contains(where: { $0.hasPrefix("P01,") }))
        #expect(data.contains(where: { $0.hasPrefix("P93,") }))
        #expect(data.contains(where: { $0.hasPrefix("X001,") }))
        #expect(data.contains(where: { $0.hasPrefix("X002,") }))
        #expect(data.contains(where: { $0.hasPrefix("X003,") }))
        for row in data {
            #expect(row.contains(",BLOCKED,"), "every runtime row is honestly BLOCKED: \(row.prefix(20))")
            #expect(row.contains("Pending physical-device retest"), "every row has retest ownership")
        }
    }

    @Test func implementationLedgerAndVisualEvidenceExistAndStayHonest() throws {
        let ledger = try source("docs/implementation/iphone-v3-status.md")
        #expect(ledger.contains("A1 Leading thumbnail component"))
        #expect(ledger.contains("B5 Card edge cases"))
        #expect(ledger.contains("D8 Required acceptance fixtures"))
        #expect(ledger.contains("E5 Profiling protocol & budgets"))
        #expect(ledger.contains("F4 Completion evidence"))
        #expect(ledger.contains("W1 Watch Settings row"))
        #expect(ledger.contains("BLOCKED"))
        #expect(ledger.contains("P88") && ledger.contains("P93"))
        let evidence = try source("docs/implementation/visual-fidelity-evidence.md")
        #expect(evidence.contains("BLOCKED"))
        #expect(evidence.contains("P88"))
        #expect(evidence.contains("P93"))
        #expect(evidence.contains("390"))
        #expect(evidence.contains("320"))
        #expect(evidence.contains("430"))
        #expect(evidence.contains("zh-Hans"))
        #expect(evidence.contains("RTL"))
    }
    @Test func sessionRefreshDiscardsStaleDetachedResultsBeforeApplying() throws {
        let refresh = try source("Cadence/Cadence/Features/Train/SessionView+Refresh.swift")
        #expect(refresh.contains("let background = await Task.detached(priority: .userInitiated)"))
        #expect(refresh.contains("let bg = ModelContext(container)"))
        #expect(refresh.contains("guard !Task.isCancelled, signature == refreshSignature else { return }"))
        let guardRange = try #require(refresh.range(of: "guard !Task.isCancelled, signature == refreshSignature"))
        let applyRange = try #require(refresh.range(of: "cache.apply(signature: signature, state: state)"))
        #expect(guardRange.lowerBound < applyRange.lowerBound)
        #expect(refresh.contains("refreshLiveVolume()"))
    }
}
