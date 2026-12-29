import CadenceCore
import CadenceWorkoutFeatures
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Brings in a strength history from Strong, Hevy, FitNotes or Fitbod, on the Import page.
struct WorkoutLogImportSection: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @State private var model = WorkoutLogImportModel.shared
    @State private var isPicking = false
    @State private var undoPresented = false

    var body: some View {
        Section {
            Button { isPicking = true } label: { Label("Choose a CSV file", systemImage: "folder") }
                .disabled(model.isWorking)
                .accessibilityIdentifier("workoutLogImport.choose")
            status
            if model.last != nil, !model.isWorking {
                Button("Undo last import", role: .destructive) { undoPresented = true }
                    .accessibilityIdentifier("workoutLogImport.undo")
            }
        } header: {
            Text(verbatim: "Strong, Hevy, FitNotes, Fitbod")
        } footer: {
            Text("In the other app’s settings, export your workouts as a CSV file and save it to Files. It is read on this iPhone and nothing is uploaded. A workout you already have is not added twice.")
        }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            if case .success(let url) = result { model.open(url, unit: settings.unit) }
        }
        .confirmationDialog("Undo the last import?", isPresented: $undoPresented, titleVisibility: .visible) {
            Button("Remove \((model.last?.sessionIDs.count ?? 0) + (model.last?.cardio.addedIDs.count ?? 0)) workouts", role: .destructive) {
                model.undo(context.container)
            }
        } message: {
            Text("Only workouts that import added are removed.")
        }

        if model.phase == .ready, let file = model.file { preview(file) }
    }

    @ViewBuilder
    private var status: some View {
        switch model.phase {
        case .idle, .ready:
            EmptyView()
        case .reading:
            HStack(spacing: 10) { ProgressView(); Text("Opening the file…") }
        case .importing(let done, let total):
            ProgressView(value: Double(done), total: Double(max(1, total))) { Text("\(done) of \(total) workouts") }
            Button("Stop") { model.stop() }.accessibilityIdentifier("workoutLogImport.stop")
            Text("Keep Cladiron open. If you stop, what is already in stays, and importing again picks up the rest.")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        case .finished(let result):
            Label("\(result.sessionIDs.count + result.cardio.addedIDs.count) workouts added", systemImage: "checkmark.circle")
                .accessibilityIdentifier("workoutLogImport.added")
            if result.alreadyHere > 0 { Text("\(result.alreadyHere) were already here") }
            if !result.newExercises.isEmpty {
                names("\(result.newExercises.count) exercises added to your own", result.newExercises)
            }
        case .undone(let count):
            Text("\(count) workouts removed")
        case .failed(let problem):
            message(problem).foregroundStyle(CadenceTheme.destructive).accessibilityIdentifier("workoutLogImport.failed")
        }
    }

    @ViewBuilder
    private func preview(_ file: WorkoutLogFile) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(file.workouts.count) workouts").cadenceFont(.bodySemibold)
                Text("\(file.setCount) sets").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                if let first = file.workouts.first?.start, let last = file.workouts.last?.start {
                    Text(verbatim: "\(first.formatted(date: .abbreviated, time: .omitted)) – \(last.formatted(date: .abbreviated, time: .omitted))")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("workoutLogImport.preview")
            if file.declaredUnit == nil {
                Picker("Weights in this file", selection: Binding(get: { model.unit }, set: { model.read(unit: $0) })) {
                    ForEach(MeasurementUnitPreference.allCases) { Text(verbatim: $0.abbreviation).tag($0) }
                }
                .accessibilityIdentifier("workoutLogImport.unit")
            }
            if file.hasPairedWeights {
                Toggle(isOn: $model.doublesPairs) {
                    Text("Dumbbell weights are for one dumbbell")
                    Text("Cladiron counts a pair together, so these weights are doubled.")
                }
                .accessibilityIdentifier("workoutLogImport.pairs")
            }
            if !file.unknownExercises.isEmpty {
                names("\(file.unknownExercises.count) exercises are new to Cladiron", file.unknownExercises)
            }
            if file.timedSets > 0 {
                Text("\(file.timedSets) sets with a time but no reps are left out")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            CadencePrimaryButton(title: "Import") { model.start(context.container) }
                .accessibilityIdentifier("workoutLogImport.confirm")
        } header: {
            Text(verbatim: file.source.rawValue)
        }
    }

    private func names(_ title: LocalizedStringKey, _ names: [String]) -> some View {
        DisclosureGroup(title) {
            ForEach(names, id: \.self) { Text(verbatim: $0).cadenceFont(.caption) }
        }
    }

    private func message(_ problem: WorkoutLogImportModel.Problem) -> Text {
        switch problem {
        case .unknownFile: Text("That is not an export from Strong, Hevy, FitNotes or Fitbod, so nothing was added.")
        case .noWorkouts: Text("There are no workouts in that file, so nothing was added.")
        case .unreadable: Text("That file could not be opened. Save it to Files and choose it again.")
        case .notSaved: Text("Your history could not be saved. Check the free space on your iPhone and try again.")
        }
    }
}
