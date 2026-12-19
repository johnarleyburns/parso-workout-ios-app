import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// MARK: - Shared types for the inline set editor

struct SetDraft {
    var weightString: String
    var unit: MeasurementUnitPreference
    var reps: Int
    var rpe: Int?
    var bodyweight: Bool
    var performerID: UUID?
    var repsWereEdited = false
    /// Explicit bar mass (canonical kg) from Plate math for this pending set.
    var barWeightKg: Double? = nil
}

struct InlineEditorConfig: Equatable {
    var id = UUID()
    var isEditing: Bool
    var weight: String
    var reps: Int
    var rpe: Int?
    var bodyweight: Bool
    var nonWeighted: Bool
    var performerID: UUID?
    var roster: [RosterEntry]
    var hasPartners: Bool
    var unit: MeasurementUnitPreference
    var priorWeightHint: Double?
    /// What each roster member's next set on this exercise should be. Changing
    /// "Who did this set?" re-targets the editor to that person's own plan (or
    /// their usual load and reps) instead of leaving the previous performer's
    /// numbers in place (field test 2026-08-19 #2).
    var performerDefaults: [PerformerDefault] = []
    var weightSourceText: String? = nil
    var exerciseName: String = ""
    var setNumberText: String = ""
    /// Position in the exercise's working-set ladder, shown as the `m/n`
    /// gauge on the exercise-name row (same reading as the Watch set card).
    var setNumber: Int = 0
    var setTotal: Int = 0
    var recordedText: String?
    /// Owner history snapshot from the workout card, used when the per-performer
    /// default is missing (e.g. the Me Person row has not loaded yet).
    var lastTimeText: String? = nil
    var effortMode: WatchEffortMode = .rpe
    /// True only for resolved barbell accounting; Plate math is hidden for all
    /// other equipment modes.
    var isBarbell: Bool = false
    var barWeightKg: Double? = nil

    static func == (lhs: InlineEditorConfig, rhs: InlineEditorConfig) -> Bool {
        lhs.id == rhs.id
    }

    /// One performer's resolved next set. `weight` is already formatted in the
    /// display unit; `weightKg` is the canonical value behind it.
    struct PerformerDefault: Equatable, Identifiable {
        var id: String { performerID?.uuidString ?? "owner" }
        var performerID: UUID?
        var reps: Int
        var weightKg: Double?
        var weight: String
        var weightSourceText: String? = nil
        /// Prior-session sets on this movement for THIS performer, already
        /// formatted (`185 lb × 5, 190 lb × 6`); nil when they have never done it
        /// (field test 2026-08-20 issue 3).
        var lastTimeText: String? = nil
        /// "Last set … · RPE n" for THIS performer's most recent working set this
        /// session; nil on their first set of the movement (field test 2026-08-20
        /// issue 3).
        var lastSetThisSession: String? = nil
    }
}

struct RosterEntry: Equatable, Identifiable {
    var id: UUID? { personID }
    var personID: UUID?
    var name: String
    var isMe: Bool
}

/// A just-logged set that can be removed from the five-second undo toast.
struct QuickLogUndo: Identifiable, Equatable {
    let id = UUID()
    let setID: UUID
    let label: String
}

/// The set editor's entire presentation payload. The sheet content is built
/// from this item, never from separate `inlineExercise` state, so the first
/// presentation can never render an empty/`Color.clear` sheet.
struct SetEditorPresentation: Identifiable {
    let id: UUID
    let exercise: Exercise
    let editingSetID: UUID?
    let config: InlineEditorConfig
}

// MARK: - Column widths (shared)

enum SetCol {
    static let num: CGFloat = 20
    static let who: CGFloat = 44
    static let reps: CGFloat = 56
    static let rpe: CGFloat = 42
    static let check: CGFloat = 44
    static let gap: CGFloat = 5
    /// Shared geometry (keeps new views from adding literal frame widths to the
    /// accessibility ratchet).
    static let setNumber: CGFloat = 14
    static let disclosure: CGFloat = 14
    static let tap: CGFloat = 44
    static let chip: CGFloat = 24
    static let badge: CGFloat = 22
}


/// Leaves the live workout header visible above the Add Set editor. The old
/// near-full-height detent left a large empty gap under Reps; this fits the
/// editor stack and leaves the normal section margin above Log.
struct SetEditorSheetDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        CGFloat(SetEditorSheetMetrics.preferredHeight(maxDetent: context.maxDetentValue))
    }
}

/// Partner sessions add the "Who did this set?" label and Change button above
/// the number fields; pull the sheet up enough that Reps never hides under Log.
struct SetEditorPartnerSheetDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        CGFloat(SetEditorSheetMetrics.preferredHeight(
            maxDetent: context.maxDetentValue,
            extra: SetEditorSheetMetrics.partnerExtraHeight))
    }
}
