import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Offers a run or ride the app could not finish because it was stopped.
struct InterruptedCardioAlert: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        content.alert("Unfinished workout found", isPresented: Binding(
            get: { model.interruptedCardio != nil },
            set: { _ in })) {
            Button("Save") { Task { await model.saveInterruptedCardio() } }
            Button("Discard", role: .destructive) { model.discardInterruptedCardio() }
        } message: {
            if let entry = model.interruptedCardio {
                Text("Cladiron stopped during your \(entry.type.displayName) before it was saved. It recorded \(recorded(entry)). Save it to your history?")
            }
        }
    }

    private func recorded(_ entry: CardioJournalEntry) -> String {
        let summary = entry.summary
        let time = Format.duration(summary.movingSeconds)
        guard let meters = summary.distanceMeters, meters > 0 else { return time }
        return "\(Format.distance(meters)), \(time)"
    }
}
