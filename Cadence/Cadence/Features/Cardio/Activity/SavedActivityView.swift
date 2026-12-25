import SwiftData
import SwiftUI
import CadenceCore

/// Opens the activity page for a workout that was just saved.
struct SavedActivityView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var matches: [CardioWorkout]

    init(id: UUID?) {
        let wanted = id ?? UUID()
        _matches = Query(filter: #Predicate<CardioWorkout> { $0.id == wanted })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let workout = matches.first {
                    CardioDetailView(workout: workout)
                } else {
                    ContentUnavailableView("Activity not found", systemImage: "figure.run")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}
