import Foundation
import SwiftData
import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Runs one import at a time, away from the main thread, and remembers the last
/// one so it can be undone later.
@MainActor @Observable
final class ActivityImportModel {
    enum Phase: Equatable {
        case idle
        case reading
        case importing(done: Int, total: Int)
        case finished(ActivityImportResult)
        case failed(Problem)
        case undone(Int)
    }
    enum Problem: Error { case unknownFile, noActivities, damaged, notSaved }

    static let shared = ActivityImportModel()
    private static let key = "activityImport.last"

    private(set) var phase: Phase = .idle
    private(set) var last: ActivityImportResult?
    @ObservationIgnored private var task: Task<Void, Never>?

    var isWorking: Bool {
        switch phase {
        case .reading, .importing: return true
        default: return false
        }
    }

    private init() {
        last = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ActivityImportResult.self, from: $0) }
    }

    func start(_ urls: [URL], container: ModelContainer, profile: CardioIntensityProfile?) {
        guard !isWorking, !urls.isEmpty else { return }
        phase = .reading
        let (updates, continuation) = AsyncStream.makeStream(of: Phase.self, bufferingPolicy: .bufferingNewest(1))
        let work = Task.detached(priority: .userInitiated) { () -> Phase in
            let end = Self.run(urls, container: container, profile: profile) { continuation.yield($0) }
            continuation.yield(end)
            continuation.finish()
            return end
        }
        task = Task {
            await withTaskCancellationHandler {
                for await update in updates { self.phase = update }
            } onCancel: { work.cancel() }
            // Stopping keeps what was saved so far, so its result is still wanted.
            if case .finished(let result) = await work.value { self.remember(result) }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        }
    }

    func stop() { task?.cancel() }

    func undo(_ container: ModelContainer) {
        guard !isWorking, let last else { return }
        do {
            phase = .undone(try ActivityImportSession.undo(last, in: ModelContext(container)))
            self.last = nil
            UserDefaults.standard.removeObject(forKey: Self.key)
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        } catch {
            phase = .failed(.notSaved)
        }
    }

    private func remember(_ result: ActivityImportResult) {
        phase = .finished(result)
        guard !result.addedIDs.isEmpty else { return }
        last = result
        UserDefaults.standard.set(try? JSONEncoder().encode(result), forKey: Self.key)
    }

    private nonisolated static func run(_ urls: [URL], container: ModelContainer, profile: CardioIntensityProfile?,
                                        report: (Phase) -> Void) -> Phase {
        var plans: [ActivityImportPlan] = [], problem = Problem.noActivities, unread: [String] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                // Mapped, so a large archive is not loaded whole.
                plans.append(try ActivityImportPlan(data: Data(contentsOf: url, options: .mappedIfSafe),
                                                    filename: url.lastPathComponent))
            } catch {
                switch error as? ActivityImportPlan.Failure {
                case .unknownFile: problem = .unknownFile
                case .noActivities: problem = .noActivities
                case nil: problem = .damaged
                }
                unread.append(url.lastPathComponent)
            }
        }
        guard !plans.isEmpty else { return .failed(problem) }
        let total = plans.reduce(0) { $0 + $1.items.count }
        do {
            let session = try ActivityImportSession(context: ModelContext(container), profile: profile)
            unread.forEach(session.fail)
            var done = 0
            reading: for plan in plans {
                session.skip(other: plan.skippedOther)
                for item in plan.items {
                    if Task.isCancelled { break reading }
                    try autoreleasepool {
                        let found: [ExportCardio]
                        do { found = try plan.activities(in: item) } catch { return session.fail(item.name) }
                        for activity in found { try session.add(activity) }
                    }
                    done += 1
                    report(.importing(done: done, total: total))
                }
            }
            return .finished(try session.finish())
        } catch {
            return .failed(.notSaved)
        }
    }
}

/// Files another app hands to Cladiron.
@MainActor @Observable
final class ActivityFileInbox {
    var isPresented = false
    private(set) var urls: [URL] = []

    func open(_ url: URL) {
        urls = [url]
        isPresented = true
    }
    func take() -> [URL] {
        defer { urls = [] }
        return urls
    }
}

extension View {
    func activityFileImport(_ inbox: ActivityFileInbox) -> some View {
        sheet(isPresented: Binding(get: { inbox.isPresented }, set: { inbox.isPresented = $0 })) {
            NavigationStack { ActivityImportView(incoming: inbox.take(), showsClose: true) }
        }
    }
}
