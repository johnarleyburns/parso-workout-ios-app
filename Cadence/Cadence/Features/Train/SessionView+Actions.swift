import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        if active.strengthSession?.id == session.id {
            ToolbarItem(placement: .topBarLeading) {
                Button { active.minimize() } label: { Image(systemName: "chevron.down") }
                    .accessibilityIdentifier("session.minimize")
                    .accessibilityLabel("Minimize workout")
            }
        } else {
            // Historical workouts can be opened in the root full-screen cover
            // from Summary. That presentation has no navigation Back button,
            // so always provide an explicit escape hatch for non-live editing.
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .accessibilityIdentifier("session.close")
                    .accessibilityLabel("Close workout")
            }
        }
        if active.strengthSession?.id == session.id {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    togglePause()
                } label: {
                    Image(systemName: active.isPaused ? "play.fill" : "pause.fill")
                }
                .transaction { $0.animation = nil }
                .accessibilityIdentifier("workout.pause")
                .accessibilityLabel(Text(verbatim: active.isPaused ? String(localized: "Resume") : String(localized: "Pause")))
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                workoutMenuPresented = true
            } label: {
                Image(systemName: "ellipsis")
            }
            .transaction { $0.animation = nil }
            .accessibilityIdentifier("session.menu")
            .accessibilityLabel("Workout options")
        }
    }

    func performWorkoutMenuAction() {
        guard let action = pendingWorkoutMenuAction else { return }
        pendingWorkoutMenuAction = nil
        switch action {
        case .volumeSummary:
            volumeSummaryPresented = true
        case .partners:
            managePartnersPresented = true
        case .equipment:
            equipmentRestrictionsPresented = true
        case .settings:
            workoutSettings = settings.lastStrengthSettings
            workoutSettingsPresented = true
        case .hrInfo:
            showHRInfo = true
        case .coolDown:
            startCooldownAfterDialog()
        case .saveHealth:
            Task { await saveToHealth() }
        case .finish:
            showFinishConfirm = true
        case .delete:
            showDeleteConfirm = true
        }
    }

    /// The planned index is built from one catalog fetch during refresh. If the
    /// user beats that refresh, resolve it once off the button's synchronous
    /// path and only then present the editor.
    func openPlannedEditor(named name: String) {
        if let ex = plannedExerciseIndex[name] {
            openInlineEditor(for: ex)
            return
        }
        Task { @MainActor in
            plannedExerciseIndex = indexedPlannedExercises()
            if let ex = plannedExerciseIndex[name] {
                openInlineEditor(for: ex)
            }
        }
    }

    /// Leading image opens exercise details; fall back to the existing planned
    /// editor only while the catalog index has not resolved yet.
    func openPlannedExerciseDetails(named name: String) {
        if let ex = plannedExerciseIndex[name] {
            detailExercise = ex
        } else {
            plannedExerciseIndex = indexedPlannedExercises()
            if let ex = plannedExerciseIndex[name] {
                detailExercise = ex
            } else {
                openPlannedEditor(named: name)
            }
        }
    }

    @ViewBuilder
    func plannedCard(_ name: String) -> some View {
        let catalogEntry = plannedExerciseIndex[name]
        let bundledImageName = catalogEntry?.imageName
            ?? ExerciseLibrary.byName[name.lowercased()]?.imageName
        VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.cardRowSpacing)) {
            HStack(spacing: 4) {
                ExerciseThumbnail(
                    imageName: bundledImageName,
                    exerciseID: catalogEntry?.id,
                    customPhotoCount: catalogEntry?.customPhotoData.count ?? 0,
                    slotID: "planned.\(name)",
                    onOpenDetails: { openPlannedExerciseDetails(named: name) },
                    accessibilityIdentifierSuffix: name)
                    .padding(.trailing, 6)
                Text(name).cadenceFont(.bodySemibold)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("exerciseCard.\(name)")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)

                Menu {
                    if let ex = plannedExerciseIndex[name] {
                        Button {
                            detailExercise = ex
                        } label: {
                            Label("Exercise details", systemImage: "info.circle")
                        }
                        .accessibilityIdentifier("exercise.info.\(name)")
                    }
                    Button { swapTarget = .planned(name: name) } label: {
                        Label("Swap", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Button(role: .destructive) {
                        try? WorkoutRepository.removePlannedExercise(named: name, from: session, in: context)
                        recordActivity()
                    } label: {
                        Label("Remove", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis").cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary).frame(width: 44, height: 44)
                }
                .cadenceStableMenu()
                .accessibilityIdentifier("planned.menu.\(name)")
                .accessibilityLabel("Planned exercise options")

                Button { togglePlannedExpansion(name) } label: {
                    Image(systemName: expandedPlannedNames.contains(name)
                          ? "chevron.up" : "chevron.down")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name), \(expandedPlannedNames.contains(name) ? "expanded" : "collapsed")")
                .accessibilityIdentifier("planned.expand.\(name)")
            }

            if expandedPlannedNames.contains(name) {
                VStack(alignment: .leading, spacing: 4) {
                    if let plan = plannedPlanText(for: name) {
                        Text("Plan: \(plan)")
                            .accessibilityIdentifier("planned.plan.\(name)")
                    }
                    if let lastTime = plannedLastTimeText(for: name) {
                        Text("Last time: \(lastTime)")
                            .accessibilityIdentifier("planned.lastTime.\(name)")
                    }
                }
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cadenceCard()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    func performerChip(_ p: Person?) -> some View {
        let label = (p?.isMe ?? true) ? "M" : String((p?.name ?? "?").prefix(1)).uppercased()
        let color = PartnerPalette.color(for: p, roster: roster)
        return Text(label)
            .cadenceFont(.captionSemibold).foregroundStyle(.white)
            .frame(width: SetCol.chip, height: SetCol.chip)
            .background(color, in: Circle())
            .accessibilityIdentifier("set.performer.\((p?.isMe ?? true) ? "Me" : (p?.name ?? "?"))")
    }
    func recordActivity(meaningful: Bool = true) {
        guard active.strengthSession?.id == session.id else { return }
        active.recordActivityAutoResume()
        // Callers of recordActivity are genuine user actions (set/structure edits).
        if meaningful {
            active.recordMeaningfulActivity(.setMutation)
            try? context.save()
        }
    }
    func togglePause() {
        if active.isPaused {
            active.resume()
            timers.resume(now: Date())
        } else {
            timers.pause(now: Date())
            active.pause(origin: .manual)
        }
    }
    func endWorkout() {
        // The coordinator may already have ended this session at its inactivity deadline.
        if session.endReasonRaw == StrengthEndReason.inactivity.rawValue { return }
        WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        let recorderForEnd = active.heartRateRecorder
        recorderForEnd?.flush()
        model.stopWatchWorkout()
        if settings.autoSaveHealth, session.healthKitWorkoutUUID == nil, !session.orderedSets.isEmpty {
            Task { await saveToHealth() }
        }
        active.endStrength()
        timers.stop(now: Date())
        if let scheduledID = session.scheduledWorkoutID,
           let scheduled = try? context.fetch(FetchDescriptor<ScheduledWorkout>(
               predicate: #Predicate { $0.id == scheduledID })).first {
            _ = try? ScheduledWorkoutStore.markCompleted(
                recordID: scheduled.id,
                in: context,
                sessionID: session.id,
                occurrenceDate: session.date,
                occurrenceDayKey: session.scheduledOccurrenceDayKey)
        }
        try? context.save()
        // Final flush of the session-owned recorder; summary uses the persisted series.
        let recorder = recorderForEnd
        Task {
            if let recorder, !recorder.snapshot.isEmpty {
                let profile = await cardioIntensityProfile(model: model, settings: settings)
                active.finalizeHeartRate(profile: profile, sessionID: recorder.sessionID)
                AccessibilityNotification.Announcement(active.heartRatePendingSessionID == nil ? String(localized: "Cardio measurements saved.") : String(localized: "Waiting for cardio measurements. Retry from the summary.")).post()
            }
            active.finishedSummary = FinishedSummary(
                data: .from(session: session,
                            hrSamples: session.hrSamplePoints,
                            rule: settings.prRule,
                            formula: settings.formula),
                session: session)
        }
    }

    /// Phone-BLE strap readings enter the same recorder at observation time.
    /// Watch readings are captured by `AppModel` at the transport event.
    func sampleHR() {
        guard model.hrm.source == .bluetooth, let bpm = model.hrm.currentBPM, bpm > 0 else { return }
        active.heartRateRecorder?.record(HeartRateObservation(source: .phoneBLE, observedAt: Date(), bpm: bpm))
    }

    func saveToHealth() async {
        let sets = session.orderedSets
        guard let first = sets.first?.completedAt else { return }
        let last = sets.last?.completedAt ?? first
        // Full session bounds, so the measurement window is not truncated to the first/last set.
        let start = min(first, session.date)
        let end = max(last, session.endedAt ?? last, first.addingTimeInterval(60))
        let minutes = end.timeIntervalSince(start) / 60
        let kcal = max(30, round(CardioMath.strengthCaloriesPerMinute * minutes))
        let hrSamples = session.hrSamplePoints
        let bpmValues = hrSamples.map(\.bpm)
        let summary = StrengthWorkoutSummary(
            id: session.id, start: start, end: end,
            activeEnergyKcal: kcal, hrSamples: hrSamples,
            avgHR: bpmValues.isEmpty ? nil : bpmValues.reduce(0, +) / Double(bpmValues.count),
            maxHR: bpmValues.max(),
            metadata: CladironHealthBackup.strengthMetadata(for: session),
            updatedAt: session.updatedAt,
            effortScore: WorkoutEffort.strengthScore(
                workingSetRPEs: sets.filter { !$0.isWarmup }.compactMap(\.rpe)))
        let report = await model.healthBackup.enqueueAndDrain(.strength(summary))
        if let hkID = report.savedObjectIDs[session.id] {
            session.healthKitWorkoutUUID = hkID
            try? context.save()
            withAnimation { healthSaved = true }
        } else {
            withAnimation { healthSaved = false }
        }
    }
    func finishManualLog() { cleanupEmptyLog(); Haptics.selection(); onDone?() }

    func cleanupEmptyLog() {
        guard isManualLog, session.orderedSets.isEmpty else { return }
        if let scheduledID = session.scheduledWorkoutID {
            _ = try? ScheduledWorkoutStore.markAbandoned(
                recordID: scheduledID,
                in: context,
                sessionID: session.id,
                occurrenceDate: session.date,
                occurrenceDayKey: session.scheduledOccurrenceDayKey)
        }
        context.delete(session); try? context.save()
    }

    func swapPlannedExercise(oldName: String, newName: String) {
        guard oldName != newName else { return }
        var names = session.plannedExerciseNames
        if let idx = names.firstIndex(of: oldName) { names[idx] = newName }
        session.plannedExerciseNames = names
        _ = try? WorkoutRepository.findOrCreateExercise(named: newName, in: context)
        try? context.save()
        recordActivity()
    }
    func togglePartnerScope(_ p: Person) {
        var ids = explicitRosterIDs()
        if let idx = ids.firstIndex(of: p.id.uuidString) { ids.remove(at: idx) }
        else { ids.append(p.id.uuidString) }
        session.activePartnerIDs = normalizedRosterIDs(ids)
        try? context.save()
    }

    func addAndScopePartner() {
        let name = newPartnerName.trimmingCharacters(in: .whitespaces)
        defer { newPartnerName = "" }
        guard !name.isEmpty,
              let p = try? WorkoutRepository.findOrCreatePerson(named: name, in: context) else { return }
        reloadSessionPeople()
        var ids = explicitRosterIDs()
        if !ids.contains(p.id.uuidString) { ids.append(p.id.uuidString); session.activePartnerIDs = normalizedRosterIDs(ids); try? context.save() }
    }
    /// Loads the small partner roster into plain view state instead of
    /// observing every Person with `@Query`: a SwiftData save during a live
    /// workout (for example the HR flush) must not re-evaluate SessionView.
    func reloadSessionPeople() {
        allPeople = (try? context.fetch(FetchDescriptor<Person>(
            sortBy: [SortDescriptor(\.name)]))) ?? []
    }
    func nextPerson(for exercise: Exercise) -> Person? {
        guard hasPartners else { return nil }
        let ctx = cache.state.contexts.first { $0.exerciseID == exercise.id }
        let rosterOrder: [UUID?] = rosterEntries.map { $0.isMe ? nil : $0.personID }
        let exerciseSets = session.orderedSets
            .filter { $0.exercise?.id == exercise.id && !$0.isWarmup }
        let lastSet = exerciseSets.last
        let lastID = lastSet.map { $0.isOwnerSet ? nil : $0.performedBy?.id } ?? nil
        let id = SetAlternation.nextPerformerID(pendingSets: ctx?.pendingSets ?? [],
                                                rosterOrder: rosterOrder,
                                                lastLoggedPerformerID: lastID,
                                                hasLoggedWorkingSet: lastSet != nil)
        return id.flatMap { people(for: $0) } ?? allPeople.first { $0.isMe }
    }
    func explicitRosterIDs() -> [String] {
        let current = session.activePartnerIDs
        guard hasPartners else { return current }
        let ids = roster.map { $0.id.uuidString }
        return ids.isEmpty ? current : ids
    }
    func normalizedRosterIDs(_ ids: [String]) -> [String] {
        let valid = Set(allPeople.map { $0.id.uuidString })
        var seen = Set<String>()
        let cleaned = ids.filter { valid.contains($0) && seen.insert($0).inserted }
        let partnerIDs = Set(allPeople.filter { !$0.isMe && !$0.isArchived }.map { $0.id.uuidString })
        return cleaned.contains(where: { partnerIDs.contains($0) }) ? cleaned : []
    }

    func moveRosterMember(from index: Int, by offset: Int) {
        var ids = explicitRosterIDs()
        let target = index + offset
        guard ids.indices.contains(index), ids.indices.contains(target) else { return }
        ids.swapAt(index, target)
        session.activePartnerIDs = normalizedRosterIDs(ids)
        try? context.save()
    }

}
