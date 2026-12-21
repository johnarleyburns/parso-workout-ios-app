import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension StrengthPlanRow {
    var displayStatusText: String {
        switch status {
        case .done:
            return String(localized: "Done")
        case .current(let set, let total):
            return String(localized: "Set \(set) of \(total)")
        case .planned(let total):
            return String(localized: "\(total) sets")
        }
    }
}

extension SessionView {
    func strengthPlanRows() -> [StrengthPlanRow] {
        StrengthPlanChecklistPresenter.rows(
            contexts: cache.state.contexts,
            activeExerciseID: nextUpTarget?.ctx.exerciseID ?? strengthFocusExercise()?.id)
    }

    func strengthPlanStatusText(_ status: StrengthPlanRow.Status) -> String {
        StrengthPlanRow(id: UUID(), name: "", status: status).displayStatusText
    }

    func strengthPlanExercisesByID() -> [UUID: Exercise] {
        var result: [UUID: Exercise] = [:]
        for context in cache.state.contexts {
            if let exercise = exerciseForID(context.exerciseID) {
                result[context.exerciseID] = exercise
            }
        }
        for exercise in session.exercisesInOrder where result[exercise.id] == nil {
            result[exercise.id] = exercise
        }
        return result
    }

    func moveStrengthExercise(id: UUID, by offset: Int) {
        let ids = cache.state.contexts.map(\.exerciseID)
        guard let index = ids.firstIndex(of: id),
              ids.indices.contains(index + offset) else { return }
        var reordered = ids
        reordered.swapAt(index, index + offset)
        let rank = Dictionary(uniqueKeysWithValues: reordered.enumerated().map {
            ($0.element, $0.offset)
        })
        var rankByName: [String: Int] = [:]
        for (exerciseID, value) in rank {
            if let exercise = exerciseForID(exerciseID) {
                rankByName[exercise.name.lowercased()] = value
            }
        }
        var names = session.plannedExerciseNames
        names.sort {
            (rankByName[$0.lowercased()] ?? Int.max) < (rankByName[$1.lowercased()] ?? Int.max)
        }
        let prescriptions = session.plannedPrescriptions
        if !prescriptions.isEmpty {
            let sorted = prescriptions.sorted {
                (rankByName[$0.exerciseName.lowercased()] ?? Int.max)
                    < (rankByName[$1.exerciseName.lowercased()] ?? Int.max)
            }
            session.setPlannedPrescriptionsPreservingExerciseNames(sorted)
        }
        session.plannedExerciseNames = names
        let sortedSets = session.orderedSets.sorted { lhs, rhs in
            let left = lhs.exercise.flatMap { rank[$0.id] } ?? Int.max
            let right = rhs.exercise.flatMap { rank[$0.id] } ?? Int.max
            if left != right { return left < right }
            return lhs.order < rhs.order
        }
        let stamp = Date()
        for (order, entry) in sortedSets.enumerated() {
            entry.order = order
            entry.updatedAt = stamp
        }
        session.updatedAt = stamp
        try? context.save()
        recordActivity()
        refreshLiveVolume()
    }

    func openStrengthSetsFromPlan(_ exerciseID: UUID) {
        strengthPlanPresented = false
        refreshStrengthSheetsAfterTransition {
            strengthSetsExerciseID = exerciseID
        }
    }

    func backToStrengthPlanFromSets() {
        strengthSetsExerciseID = nil
        refreshStrengthSheetsAfterTransition {
            strengthPlanPresented = true
        }
    }

    func continueFromStrengthSets(_ exerciseID: UUID) {
        strengthSetsExerciseID = nil
        strengthPlanPresented = false
        strengthFocusExerciseID = exerciseID
        strengthFocusEditingSetID = nil
        strengthExtraSetExerciseID = nil
        strengthFocusDraft = nil
        refreshStrengthFocusDraftSoon()
    }

    func editStrengthSet(exerciseID: UUID, setID: UUID) {
        strengthSetsExerciseID = nil
        strengthPlanPresented = false
        strengthPlanEditing = false
        strengthFocusExerciseID = exerciseID
        strengthFocusEditingSetID = setID
        strengthExtraSetExerciseID = nil
        strengthFocusDraft = nil
        refreshStrengthFocusDraftSoon()
    }

    func startStrengthAddSet(exerciseID: UUID) {
        strengthSetsExerciseID = nil
        strengthPlanPresented = false
        strengthPlanEditing = false
        strengthFocusExerciseID = exerciseID
        strengthFocusEditingSetID = nil
        strengthExtraSetExerciseID = exerciseID
        strengthFocusDraft = nil
        refreshStrengthFocusDraftSoon()
    }

    func requestStrengthRemove(exerciseID: UUID) {
        if let exercise = exerciseForID(exerciseID) {
            strengthRemoveTarget = exercise
        }
    }

    func confirmStrengthRemove(_ exercise: Exercise) {
        _ = try? WorkoutRepository.removeExercise(exercise, from: session, in: context)
        recordActivity()
        if strengthFocusExerciseID == exercise.id {
            strengthFocusExerciseID = nil
        }
        if strengthFocusEditingSetID != nil {
            strengthFocusEditingSetID = nil
        }
        strengthRemoveTarget = nil
        strengthSetsExerciseID = nil
        strengthPlanEditing = false
        strengthFocusDraft = nil
        refreshStrengthFocusDraftSoon()
    }

    func refreshStrengthFocusDraftSoon() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            syncStrengthFocusDraft()
        }
    }

    func refreshStrengthSheetsAfterTransition(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled else { return }
            action()
        }
    }
}
