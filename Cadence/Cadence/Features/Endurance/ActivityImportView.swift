import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CadenceCore
import CadenceWorkoutFeatures

/// Brings in a Strava or Garmin history, or single activity files.
struct ActivityImportView: View {
    var incoming: [URL] = []
    var showsClose = false
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @State private var model = ActivityImportModel.shared
    @State private var isPicking = false
    @State private var undoPresented = false
    @State private var handledIncoming = false
    @State private var waiting: [URL] = []

    private static let types = [UTType.zip, .gzip] + ["fit", "gpx", "tcx"].compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        List {
            statusSection
            if !waiting.isEmpty {
                Section {
                    ForEach(waiting, id: \.self) { Text(verbatim: $0.lastPathComponent) }
                    Button("Import") { begin(waiting) }.accessibilityIdentifier("activityImport.confirm")
                }
            }
            Section {
                Button { isPicking = true } label: { Label("Choose files", systemImage: "folder") }
                    .disabled(model.isWorking)
                    .accessibilityIdentifier("activityImport.choose")
            } footer: {
                Text("Takes a Strava or Garmin export as a zip, or single FIT, GPX and TCX files. Everything is read on this iPhone and nothing is uploaded. A workout you already have is not added twice; if yours has no map and the file does, the map is added to it.")
            }
            Section("Your Strava history") {
                step(1, "On strava.com, open Settings, then My Account. Under Download or Delete Your Account, choose Get Started.")
                step(2, "Choose Request Download. Leave the delete option alone.")
                step(3, "Strava emails you a link. Download the zip to Files and choose it here, still zipped.")
            }
            Section("Your Garmin history") {
                step(1, "Sign in at garmin.com/account/datamanagement, then choose Export Your Data and Request Data Export.")
                step(2, "Garmin emails you a link, often within two days but sometimes up to 30. Download the zip and choose it here, still zipped.")
            }
            if model.last != nil, !model.isWorking {
                Section {
                    Button("Undo last import", role: .destructive) { undoPresented = true }
                        .accessibilityIdentifier("activityImport.undo")
                }
            }
        }
        .cadenceFont(.body)
        .navigationTitle("Import activities")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsClose { ToolbarItem(placement: .cancellationAction) { CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() } } }
        }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: Self.types, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { begin(urls) }
        }
        .confirmationDialog("Undo the last import?", isPresented: $undoPresented, titleVisibility: .visible) {
            Button("Remove \(model.last?.addedIDs.count ?? 0) activities", role: .destructive) { model.undo(context.container) }
        } message: {
            Text("Only activities that import added are removed. Maps it added to workouts you already had stay.")
        }
        .onAppear {
            guard !handledIncoming else { return }
            handledIncoming = true
            waiting = incoming
        }
        .accessibilityIdentifier("activityImport")
    }

    private func begin(_ urls: [URL]) {
        waiting = []
        Task {
            let profile = await cardioIntensityProfile(model: app, settings: settings)
            model.start(urls, container: context.container, profile: profile)
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        switch model.phase {
        case .idle:
            EmptyView()
        case .reading:
            Section {
                HStack(spacing: 10) { ProgressView(); Text("Opening the file…") }
            }
        case .importing(let done, let total):
            Section {
                ProgressView(value: Double(done), total: Double(max(1, total))) {
                    Text("\(done) of \(total) activities")
                }
                Button("Stop") { model.stop() }.accessibilityIdentifier("activityImport.stop")
            } footer: {
                Text("Keep Cladiron open. If you stop, what is already in stays, and importing again picks up the rest.")
            }
        case .finished(let result):
            Section("Import finished") {
                Label("\(result.addedIDs.count) activities added", systemImage: "checkmark.circle")
                    .accessibilityIdentifier("activityImport.added")
                if result.completed > 0 { Text("\(result.completed) you already had gained a map or heart rate") }
                if result.alreadyHere > 0 { Text("\(result.alreadyHere) were already here") }
                if result.skippedOther > 0 { Text("\(result.skippedOther) weight, yoga or other sessions were left out") }
                if !result.unreadable.isEmpty {
                    DisclosureGroup("\(result.unreadable.count) files could not be read") {
                        ForEach(Array(result.unreadable.prefix(50).enumerated()), id: \.offset) { Text(verbatim: $1).cadenceFont(.caption) }
                    }
                }
            }
        case .undone(let count):
            Section { Text("\(count) activities removed") }
        case .failed(let problem):
            Section { message(problem).foregroundStyle(CadenceTheme.destructive).accessibilityIdentifier("activityImport.failed") }
        }
    }

    private func message(_ problem: ActivityImportModel.Problem) -> Text {
        switch problem {
        case .unknownFile: return Text("That is not a zip, FIT, GPX or TCX file, so nothing was added.")
        case .noActivities: return Text("There are no runs, rides or swims in that file, so nothing was added.")
        case .damaged: return Text("That file is damaged or incomplete. Download it again and retry.")
        case .notSaved: return Text("Your history could not be saved. Check the free space on your iPhone and try again.")
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: "\(number)").cadenceFont(.bodySemibold).foregroundStyle(CadenceTheme.accentText)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}
