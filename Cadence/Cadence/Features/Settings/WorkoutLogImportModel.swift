import CadenceCore
import Foundation
import SwiftData

/// Reads and saves a history from another strength app away from the main thread,
/// and remembers the last import so it can be undone later.
@MainActor @Observable
final class WorkoutLogImportModel {
    enum Phase: Equatable {
        case idle, reading, ready
        case importing(done: Int, total: Int)
        case finished(WorkoutLogImportResult)
        case undone(Int)
        case failed(Problem)
    }
    enum Problem: Error { case unknownFile, noWorkouts, unreadable, notSaved }

    static let shared = WorkoutLogImportModel()
    private static let key = "workoutLogImport.last"

    private(set) var phase: Phase = .idle
    private(set) var file: WorkoutLogFile?
    private(set) var last: WorkoutLogImportResult?
    /// Used only when the file does not name its weight unit.
    private(set) var unit = MeasurementUnitPreference.kilograms
    var doublesPairs = true
    @ObservationIgnored private var data: Data?
    @ObservationIgnored private var task: Task<Void, Never>?

    var isWorking: Bool {
        switch phase {
        case .reading, .importing: true
        default: false
        }
    }

    private init() {
        last = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(WorkoutLogImportResult.self, from: $0) }
    }

    func open(_ url: URL, unit: MeasurementUnitPreference) {
        guard !isWorking else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        doublesPairs = true
        data = try? Data(contentsOf: url)
        read(unit: unit)
    }

    /// Weights are converted while reading, so another unit means reading again.
    func read(unit: MeasurementUnitPreference) {
        self.unit = unit
        file = nil
        guard let data else { phase = .failed(.unreadable); return }
        phase = .reading
        task = Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                Result { try WorkoutLogFile(data: data, unit: unit) }
            }.value
            switch outcome {
            case .success(let file): self.file = file; phase = .ready
            case .failure(WorkoutLogFile.Failure.noWorkouts): phase = .failed(.noWorkouts)
            case .failure: phase = .failed(.unknownFile)
            }
        }
    }

    func start(_ container: ModelContainer) {
        guard !isWorking, let file else { return }
        let doublesPairs = doublesPairs, total = file.workouts.count
        phase = .importing(done: 0, total: total)
        let (updates, continuation) = AsyncStream.makeStream(of: Int.self, bufferingPolicy: .bufferingNewest(1))
        let work = Task.detached(priority: .userInitiated) { () -> WorkoutLogImportResult? in
            defer { continuation.finish() }
            guard let session = try? WorkoutLogImportSession(context: ModelContext(container), doublesPairs: doublesPairs) else { return nil }
            for (index, workout) in file.workouts.enumerated() {
                if Task.isCancelled { break }
                guard (try? session.add(workout)) != nil else { return nil }
                continuation.yield(index + 1)
            }
            return try? session.finish()
        }
        task = Task {
            await withTaskCancellationHandler {
                for await done in updates { phase = .importing(done: done, total: total) }
            } onCancel: { work.cancel() }
            // Stopping keeps what was saved so far, so its result is still wanted.
            if let result = await work.value { remember(result) } else { phase = .failed(.notSaved) }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        }
    }

    func stop() { task?.cancel() }

    func undo(_ container: ModelContainer) {
        guard !isWorking, let last else { return }
        do {
            phase = .undone(try WorkoutLogImportSession.undo(last, in: ModelContext(container)))
            self.last = nil
            UserDefaults.standard.removeObject(forKey: Self.key)
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        } catch {
            phase = .failed(.notSaved)
        }
    }

    private func remember(_ result: WorkoutLogImportResult) {
        file = nil
        data = nil
        phase = .finished(result)
        guard result.addedAnything else { return }
        last = result
        UserDefaults.standard.set(try? JSONEncoder().encode(result), forKey: Self.key)
    }
}
