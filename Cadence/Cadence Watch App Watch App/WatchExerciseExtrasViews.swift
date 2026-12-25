import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Owner setup note and cue kept out of the live set card and shown in the
/// exercise detail (Cladiron Watch v4 screen 065).
enum WatchExerciseNoteStore {
    private static func noteKey(_ name: String) -> String {
        "watch.exercise.note.\(name.lowercased())"
    }

    private static func cueKey(_ name: String) -> String {
        "watch.exercise.cue.\(name.lowercased())"
    }

    static func note(for name: String) -> String {
        UserDefaults.standard.string(forKey: noteKey(name)) ?? ""
    }

    static func cue(for name: String) -> String {
        UserDefaults.standard.string(forKey: cueKey(name)) ?? ""
    }

    static func save(note: String, cue: String, for name: String) {
        UserDefaults.standard.set(note, forKey: noteKey(name))
        UserDefaults.standard.set(cue, forKey: cueKey(name))
    }
}

/// Cladiron Watch v4 screen 065 — pinned setup note for the owner.
struct WatchExerciseNoteView: View {
    let exerciseName: String
    var suggestedCue: String = ""
    @Environment(\.dismiss) private var dismiss

    @State private var note: String
    @State private var cue: String
    @State private var editing = false

    init(exerciseName: String, suggestedCue: String = "") {
        self.exerciseName = exerciseName
        self.suggestedCue = suggestedCue
        let storedCue = WatchExerciseNoteStore.cue(for: exerciseName)
        _note = State(initialValue: WatchExerciseNoteStore.note(for: exerciseName))
        _cue = State(initialValue: storedCue.isEmpty ? suggestedCue : storedCue)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                WatchTitleSubtitleCard(
                    title: String(localized: "Pinned note"),
                    subtitle: note.isEmpty ? String(localized: "No setup note yet") : note)
                    .accessibilityIdentifier("watchExercise.note.pinned")
                WatchTitleSubtitleCard(
                    title: String(localized: "Pause briefly"),
                    subtitle: cue.isEmpty ? String(localized: "No cue yet") : cue)
                    .accessibilityIdentifier("watchExercise.note.cue")
                if editing {
                    TextField("Pinned note", text: $note, prompt: Text("Pinned note"))
                        .watchBodySemibold()
                        .padding(.horizontal, 10)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(WatchTone.surface))
                        .accessibilityIdentifier("watchExercise.note.field")
                    TextField("Pause cue", text: $cue, prompt: Text("Pause cue"))
                        .watchBodySemibold()
                        .padding(.horizontal, 10)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(WatchTone.surface))
                        .accessibilityIdentifier("watchExercise.note.cueField")
                    Button {
                        WatchHaptics.tap()
                        WatchExerciseNoteStore.save(note: note, cue: cue, for: exerciseName)
                        editing = false
                    } label: {
                        Text("Save note")
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watchExercise.note.save")
                } else {
                    Button {
                        WatchHaptics.tap()
                        editing = true
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "Edit note"), showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchExercise.note.edit")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchExercise.note.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Pinned note")
    }
}

struct WatchExerciseTopWeightRow: Identifiable, Sendable, Equatable {
    let id: UUID
    let date: Date
    let weightKg: Double
}

/// Cladiron Watch v4 screen 066 — top weight for the last three recorded
/// sessions of the selected exercise and person.
struct WatchExerciseProgressView: View {
    let exerciseName: String
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var watchSettings
    @State private var rows: [WatchExerciseTopWeightRow] = []
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if loaded && rows.isEmpty {
                    Text("No recorded working sets yet.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(rows) { row in
                    WatchTitleSubtitleCard(
                        title: row.date.formatted(.dateTime.month(.abbreviated).day()),
                        subtitle: Format.weight(row.weightKg, unit: watchSettings.unit))
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchExercise.progress.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Top weight")
        .accessibilityIdentifier("watchExercise.progress")
        .task(id: exerciseName) { await load() }
    }

    private func load() async {
        let container = context.container
        let name = exerciseName
        let value = await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            descriptor.fetchLimit = 1
            guard let exercise = (try? bg.fetch(descriptor))?.first else {
                return [WatchExerciseTopWeightRow]()
            }
            let sets = (exercise.sets ?? []).filter {
                $0.isOwnerSet && !$0.isWarmup && $0.reps > 0
            }
            var best: [UUID: (date: Date, weight: Double)] = [:]
            for set in sets {
                guard let session = set.session else { continue }
                let weight = set.effectiveLoadKg
                if let existing = best[session.id] {
                    if weight > existing.weight { best[session.id] = (session.date, weight) }
                } else {
                    best[session.id] = (session.date, weight)
                }
            }
            return Array(best.map { WatchExerciseTopWeightRow(id: $0.key, date: $0.value.date, weightKg: $0.value.weight) }
                .sorted { $0.date > $1.date }
                .prefix(3))
        }.value
        guard !Task.isCancelled else { return }
        rows = Array(value)
        loaded = true
    }
}
