import SwiftData
import SwiftUI
import CadenceCore

/// Opens the activity page for a workout that was just saved.
struct SavedActivityView: View {
    @Environment(\.dismiss) private var dismiss
    let id: UUID?

    var body: some View {
        NavigationStack {
            SavedActivityPage(id: id ?? UUID())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() } }
            }
        }
    }
}

/// The same page inside an existing navigation stack.
struct SavedActivityPage: View {
    @Query private var matches: [CardioWorkout]

    init(id: UUID) {
        _matches = Query(filter: #Predicate<CardioWorkout> { $0.id == id })
    }

    var body: some View {
        if let workout = matches.first {
            CardioDetailView(workout: workout)
        } else {
            ContentUnavailableView("Activity not found", systemImage: "figure.run")
        }
    }
}
