import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 022–024: today's saved sets, in-place edit, and
/// the named undo confirmation.
struct WatchTodaySetsView: View {
    let model: WatchStrengthFlowModel
    @Environment(\.dismiss) private var dismiss
    @State private var editing: WatchSessionSetRow?
    @State private var undoing: WatchSessionSetRow?
    @State private var showingLastWorkout = false
    @State private var selectedPerformer: String? = nil
    @State private var showingFilter = false

    private var performers: [String] {
        model.performerOptions.map(\.name)
    }

    private struct SetGroup: Identifiable {
        let name: String
        let rows: [WatchSessionSetRow]
        var id: String { name }
    }

    private static func groupedRows(_ rows: [WatchSessionSetRow]) -> [SetGroup] {
        var order: [String] = []
        var byName: [String: [WatchSessionSetRow]] = [:]
        for row in rows {
            if byName[row.exerciseName] == nil { order.append(row.exerciseName) }
            byName[row.exerciseName, default: []].append(row)
        }
        return order.map { SetGroup(name: $0, rows: byName[$0] ?? []) }
    }

    var body: some View {
        let allRows = model.sessionSetRows()
        let rows = selectedPerformer.map { performer in
            allRows.filter { $0.performerName == performer }
        } ?? allRows
        let groups = Self.groupedRows(rows)
        let isShared = performers.count > 1
        return List {
            if rows.isEmpty {
                emptyState
            }
            ForEach(groups) { group in
                Section {
                    ForEach(group.rows) { row in
                        Button {
                            WatchHaptics.tap()
                            editing = row
                        } label: {
                            setRow(row, showsPerformer: isShared)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4))
                        .accessibilityIdentifier("watchTodaySets.row.\(row.id.uuidString)")
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                undoing = row
                            } label: {
                                Label("Undo set", systemImage: "arrow.uturn.backward")
                            }
                        }
                    }
                } header: {
                    if isShared {
                        Button {
                            WatchHaptics.tap()
                            showingFilter = true
                        } label: {
                            sharedHeaderCard(exercise: group.name)
                        }
                        .buttonStyle(.plain)
                        .textCase(nil)
                        .accessibilityIdentifier("watchTodaySets.filter")
                    } else {
                        headerCard(group.name, first: group.rows.first)
                            .textCase(nil)
                    }
                }
            }
            WatchBackButton { dismiss() }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchTodaySets.dismiss")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .watchScreenTitle("Today's sets", showsBack: false)
        .navigationDestination(item: $editing) { row in
            WatchEditSavedSetView(model: model, row: row)
        }
        .sheet(item: $undoing) { row in
            NavigationStack {
                WatchUndoSetView(model: model, row: row) {
                    undoing = nil
                }
            }
        }
        .sheet(isPresented: $showingFilter) {
            NavigationStack {
                WatchSetsFilterView(selection: $selectedPerformer, performers: performers)
            }
        }
        .accessibilityIdentifier("watchTodaySets")
    }

    private var emptyState: some View {
        Group {
            WatchTitleSubtitleCard(
                title: (model.currentExerciseName ?? model.exerciseList.first?.exercise.name ?? String(localized: "Workout"))
                    .localizedExerciseName,
                subtitle: String(localized: "No sets logged"))
            Button {
                WatchHaptics.tap()
                if let exercise = model.exerciseList.first?.exercise {
                    model.startLogSet(for: exercise)
                }
                dismiss()
            } label: {
                Text("Enter first set")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchTodaySets.enterFirstSet")
            NavigationLink {
                WatchPreviousListView()
            } label: {
                WatchTitleSubtitleCard(title: "Last workout", showsChevron: true)
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchTodaySets.lastWorkout")
        }
    }

    private func headerCard(_ name: String, first: WatchSessionSetRow?) -> some View {
        WatchTitleSubtitleCard(
            title: name.localizedExerciseName,
            subtitle: "\(first?.performerName ?? String(localized: "Me")) · \(model.unit.abbreviation)",
            fill: WatchTone.surface)
    }

    private func sharedHeaderCard(exercise: String) -> some View {
        WatchTitleSubtitleCard(
            title: selectedPerformer ?? String(localized: "Everyone"),
            subtitle: exercise.localizedExerciseName,
            fill: WatchTone.accentSoft,
            showsChevron: true,
            titleColor: WatchTone.accent,
            subtitleColor: WatchTone.primary)
    }

    private func setRow(_ row: WatchSessionSetRow, showsPerformer: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if showsPerformer {
                Text("\(row.performerName) · \(row.isWarmup ? "W" : "\(row.number)")")
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                Text("\(row.weightText) × \(row.reps)")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
            } else {
                HStack(spacing: 6) {
                    Text(row.isWarmup ? "W" : "\(row.number)")
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.primary)
                    Text("\(row.weightText) × \(row.reps)")
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.primary)
                    Spacer(minLength: 0)
                }
                if let rpe = row.rpe {
                    Text("RPE \(Int(rpe.rounded()))")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }
}

/// Cladiron Watch v4 screen 023 — Edit set 2.
struct WatchEditSavedSetView: View {
    let model: WatchStrengthFlowModel
    let row: WatchSessionSetRow
    @Environment(\.dismiss) private var dismiss
    @State private var focus: WatchSetCardField = .reps
    @State private var weightDisplay: Double
    @State private var reps: Double
    @State private var showingUndo = false

    init(model: WatchStrengthFlowModel, row: WatchSessionSetRow) {
        self.model = model
        self.row = row
        _weightDisplay = State(initialValue: WorkoutMath.display(row.weightKg, in: model.unit))
        _reps = State(initialValue: Double(max(1, row.reps)))
    }

    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(row.exerciseName.localizedExerciseName)
                    .watchBodyBold()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                WatchSetFieldsLayout(spacing: 4) {
                    WatchMetricField(
                        value: Format.weightValue(WorkoutMath.canonical(weightDisplay, from: model.unit),
                                                  unit: model.unit, decimals: 1),
                        unit: model.unit.abbreviation,
                        isFocused: focus == .weight,
                        accessibilityName: Text("Weight"),
                        hint: Text("Select weight, then turn the Digital Crown"),
                        onFocus: { focus = .weight })
                    WatchMetricField(
                        value: "\(Int(reps))",
                        unit: String(localized: "reps"),
                        isFocused: focus == .reps,
                        accessibilityName: Text("Reps"),
                        hint: Text("Select reps, then turn the Digital Crown"),
                        onFocus: { focus = .reps })
                }
                Button("Save changes") { save() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watchEditSet.save")
                Button("Undo set") {
                    WatchHaptics.tap()
                    showingUndo = true
                }
                .buttonStyle(WatchPillStyle(kind: .destructive))
                .accessibilityIdentifier("watchEditSet.undo")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchEditSet.dismiss")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .focusable()
        .digitalCrownRotation(focus == .weight ? $weightDisplay : $reps,
                              from: focus == .weight ? increment.range.lowerBound : 1,
                              through: focus == .weight ? increment.range.upperBound : 100,
                              by: focus == .weight
                                  ? WatchSetCardMetricLayout.crownStep(weightFocused: true, nonWeighted: false)
                                  : 1,
                              sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .watchScreenTitle("Edit set \(row.isWarmup ? "W" : "\(row.number)")", showsBack: false)
        .sheet(isPresented: $showingUndo) {
            NavigationStack {
                WatchUndoSetView(model: model, row: row) {
                    showingUndo = false
                    dismiss()
                }
            }
        }
    }

    private func save() {
        let weightKg = WorkoutMath.canonical(weightDisplay, from: model.unit)
        if let payload = model.updateSet(id: row.id, weightKg: weightKg, reps: Int(reps)) {
            WatchSyncSender.send(payload)
            AccessibilityNotification.Announcement("Set updated").post()
        }
        dismiss()
    }
}

/// Cladiron Watch v4 screen 024 — Undo log confirmation.
struct WatchUndoSetView: View {
    let model: WatchStrengthFlowModel
    let row: WatchSessionSetRow
    let onFinish: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(
                    title: "\(row.performerName) · Set \(row.isWarmup ? "W" : "\(row.number)")",
                    subtitle: "\(row.weightText) \(model.unit.abbreviation) × \(row.reps)")
                Button {
                    WatchHaptics.tap()
                    dismiss()
                    onFinish()
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Keep set",
                        fill: WatchTone.accentSoft,
                        showsCheck: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchUndoSet.keep")
                Button(role: .destructive) {
                    WatchHaptics.tap()
                    let payload = row.id == model.lastLoggedSetID
                        ? model.undoLastLoggedSet()
                        : model.deleteSet(id: row.id)
                    if let payload { WatchSyncSender.send(payload) }
                    dismiss()
                    onFinish()
                } label: {
                    Text("Undo set")
                        .watchBodyBold()
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(WatchTone.surface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchUndoSet.confirm")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchUndoSet.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .watchScreenTitle("Undo log", showsBack: false)
    }
}
