import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
struct LiveWorkoutVolumeState: Equatable, Sendable {
    var current: [MuscleGroup: Double] = [:]
    var weekly: [MuscleGroup: Double] = [:]
    var planned: [MuscleGroup: Double] = [:]
    var groups: [MuscleGroup] {
        MuscleGroup.canonicalOrder.filter {
            (current[$0] ?? 0) > 0 || (weekly[$0] ?? 0) > 0 || (planned[$0] ?? 0) > 0
        }
    }
}
/// Stable identity used by every volume surface when a workout has more than
/// one person. The owner is deliberately represented as a real choice so the
/// same picker can be used for owner and partner volume.
struct VolumeSummaryPerformer: Identifiable, Hashable, Sendable {
    static let ownerKey = "owner"
    let id: String
    let name: String
    let personID: UUID?
    let isOwner: Bool
    static let owner = VolumeSummaryPerformer(id: ownerKey, name: "Me",
                                              personID: nil, isOwner: true)
    init(id: String, name: String, personID: UUID? = nil, isOwner: Bool = false) {
        self.id = id
        self.name = name
        self.personID = personID
        self.isOwner = isOwner
    }
}
struct LiveWorkoutVolumeSet: Sendable {
    let date: Date
    let isWarmup: Bool
    let isOwner: Bool
    let performerKey: String
    let credits: [MuscleGroup: Double]
}
enum LiveWorkoutVolumeCalculator {
    static func sets(from workout: WorkoutSession) -> [LiveWorkoutVolumeSet] {
        var credits = CreditCache()
        return sets(from: workout, credits: &credits)
    }
    /// Credits depend only on the exercise, so one refresh resolves each
    /// exercise once instead of once per logged set.
    struct CreditCache {
        private var byExerciseID: [UUID: [MuscleGroup: Double]] = [:]
        private var byTemplateName: [String: [MuscleGroup: Double]] = [:]
        mutating func credits(for exercise: Exercise?) -> [MuscleGroup: Double] {
            if let exercise {
                if let cached = byExerciseID[exercise.id] { return cached }
                let value = exercise.volumeCredits
                byExerciseID[exercise.id] = value
                return value
            }
            if let cached = byTemplateName[""] { return cached }
            let value = ExerciseLibrary.template(matching: "")?.volumeCredits ?? [:]
            byTemplateName[""] = value
            return value
        }
    }
    static func sets(from workout: WorkoutSession, credits: inout CreditCache) -> [LiveWorkoutVolumeSet] {
        workout.orderedSets.map { set in
            LiveWorkoutVolumeSet(date: set.completedAt,
                                 isWarmup: set.isWarmup,
                                 isOwner: set.isOwnerSet,
                                 performerKey: set.isOwnerSet
                                    ? VolumeSummaryPerformer.ownerKey
                                    : set.performedBy?.id.uuidString ?? "unknown-partner",
                                 credits: credits.credits(for: set.exercise))
        }
    }
    static func totals(_ sets: [LiveWorkoutVolumeSet], since start: Date? = nil,
                       performerKey: String = VolumeSummaryPerformer.ownerKey)
    -> [MuscleGroup: Double] {
        sets.reduce(into: [:]) { result, set in
            guard !set.isWarmup, set.performerKey == performerKey,
                  start.map({ set.date >= $0 }) ?? true else { return }
            for (group, credit) in set.credits where credit > 0 {
                result[group, default: 0] += credit
            }
        }
    }
    static func plannedTotals(_ prescriptions: [PlannedExercisePrescription],
                              creditsByName: [String: [MuscleGroup: Double]]) -> [MuscleGroup: Double] {
        prescriptions.reduce(into: [:]) { result, prescription in
            guard let credits = creditsByName[prescription.exerciseName.lowercased()] else { return }
            let count = prescription.sets.filter { !$0.isWarmup }.count
            guard count > 0 else { return }
            for (group, credit) in credits where credit > 0 {
                result[group, default: 0] += Double(count) * credit
            }
        }
    }
    static func weekStart(now: Date = Date()) -> Date {
        WeeklyStats.weekStart(now: now)
    }
}

enum WorkoutVolumeSummaryPresentation: Equatable {
    case active
    case planned
}

struct LiveWorkoutVolumeSummary: View {
    let state: LiveWorkoutVolumeState
    @Binding var expanded: Bool
    var presentation: WorkoutVolumeSummaryPresentation = .active
    var accessibilityPrefix: String = "session"
    var performers: [VolumeSummaryPerformer] = []
    var performerStates: [String: LiveWorkoutVolumeState] = [:]
    var plannedExerciseCount: Int = 0
    var plannedSetCount: Int = 0
    @State private var selectedPerformerKey: String?
    @State var coverageMode: StrengthCoverageMode = .trained

    var displayedState: LiveWorkoutVolumeState {
        guard let selectedPerformerKey,
              let selected = performerStates[selectedPerformerKey] else { return state }
        return selected
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack {
                CadenceSectionHeader("Volume Summary")
                Spacer(minLength: 4)
                if presentation != .planned {
                    Picker("Muscle coverage mode", selection: $coverageMode) {
                        Text("Trained").tag(StrengthCoverageMode.trained)
                        Text("Planned").tag(StrengthCoverageMode.planned)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 160)
                    .accessibilityIdentifier("\(accessibilityPrefix).volume.mode")
                }
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) { expanded.toggle() }
                } label: {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(expanded
                                         ? "\(accessibilityPrefix).volume.showLess"
                                         : "\(accessibilityPrefix).volume.showMore")
                .accessibilityLabel(expanded ? "Hide volume details" : "Show volume details")
            }
            if presentation == .planned {
                Text("Planned \(plannedExerciseCount) exercises totalling \(plannedSetCount) sets")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("\(accessibilityPrefix).volume.plannedSummary")
            } else if !displayedState.groups.isEmpty {
                totalsComparison
            }
            if expanded {
                if performers.count > 1 {
                    CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                        ForEach(performers) { performer in
                            CadenceFilterPill(
                                title: performer.name,
                                isSelected: selectedPerformerKey == performer.id,
                                systemImage: selectedPerformerKey == performer.id
                                    ? "largecircle.fill.circle" : "circle") {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    selectedPerformerKey = performer.id
                                }
                            }
                            .accessibilityIdentifier("\(accessibilityPrefix).volume.performer.\(performer.id)")
                        }
                    }
                    .accessibilityIdentifier("\(accessibilityPrefix).volume.performers")
                }
                if displayedState.groups.isEmpty {
                    Text(presentation == .planned
                         ? "Add a volume-eligible strength exercise to see planned muscle-group volume here."
                         : "Save a working set to see muscle-group volume here.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                } else {
                    ForEach(groupsForDisplay, id: \.self) { group in
                        row(group)
                            .overlay(alignment: .leading) { coverageMarker(for: group) }
                    }
                }
            }
        }
        .cadenceCard()
        .accessibilityIdentifier("\(accessibilityPrefix).volumeSummary")
        .onAppear {
            if selectedPerformerKey == nil {
                selectedPerformerKey = performers.first?.id
            }
        }
        .onChange(of: performers) { _, next in
            if let selectedPerformerKey,
               next.contains(where: { $0.id == selectedPerformerKey }) { return }
            selectedPerformerKey = next.first?.id
        }
    }

    private var actualTotal: Double {
        displayedState.current.values.reduce(0, +)
    }

    private var plannedTotal: Double {
        displayedState.planned.values.reduce(0, +)
    }

    private var totalsComparison: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CadenceTheme.cardContentGap) {
                totalCell(title: String(localized: "This workout"), value: actualTotal,
                          id: "\(accessibilityPrefix).volume.actualTotal")
                totalCell(title: String(localized: "Planned"), value: plannedTotal,
                          id: "\(accessibilityPrefix).volume.plannedTotal")
            }
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                totalCell(title: String(localized: "This workout"), value: actualTotal,
                          id: "\(accessibilityPrefix).volume.actualTotal")
                totalCell(title: String(localized: "Planned"), value: plannedTotal,
                          id: "\(accessibilityPrefix).volume.plannedTotal")
            }
        }
    }

    private func totalCell(title: String, value: Double, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text("\(format(value)) \(String(localized: "sets"))")
                .cadenceFont(.bodySemiboldMonospaced)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(CadenceTheme.raisedSurface,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Show only groups that have volume in this workout/plan. Sort the actual
    /// workout contribution first, then use a stable alphabetical tie-breaker;
    /// weekly background volume must not pull an otherwise empty group into view.
    private var groupsForDisplay: [MuscleGroup] {
        let values: (MuscleGroup) -> Double = { group in
            presentation == .planned ? (displayedState.planned[group] ?? 0) : (displayedState.current[group] ?? 0)
        }
        return MuscleGroup.canonicalOrder
            .filter { values($0) > 0 }
            .sorted {
                let left = values($0), right = values($1)
                if left != right { return left > right }
                return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
            }
    }

    private func row(_ group: MuscleGroup) -> some View {
        let current = displayedState.current[group] ?? 0
        let weekly = displayedState.weekly[group] ?? 0
        let planned = displayedState.planned[group] ?? 0
        let workout = presentation == .planned ? planned : current
        let scale = max(4, workout, weekly, planned)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: CadenceTheme.cardContentGap) {
                Text(group.displayName).cadenceFont(.captionMedium)
                Spacer()
                Text(presentation == .planned
                     ? "\(format(planned)) \(String(localized: "sets"))"
                     : "\(format(current)) / \(format(planned)) \(String(localized: "sets"))")
                    .cadenceFont(.captionSemiboldMonospaced)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("\(accessibilityPrefix).volume.\(group.rawValue).comparison")
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(CadenceTheme.separator.opacity(0.4))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(CadenceTheme.accentText.opacity(0.35))
                        .frame(width: proxy.size.width * min(1, weekly / scale))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(CadenceTheme.accent)
                        .frame(width: proxy.size.width * min(1, workout / scale))
                    Rectangle()
                        .fill(CadenceTheme.textSecondary.opacity(0.55))
                        .frame(width: 1)
                        .offset(x: proxy.size.width * min(1, 4 / scale))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("\(accessibilityPrefix).volume.\(group.rawValue)")
        .accessibilityLabel("\(group.displayName), \(format(current)) \(String(localized: "sets")) / \(format(planned)) \(String(localized: "sets"))")
        .accessibilityValue("\(format(current)) sets")
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}

extension SessionView {
    func refreshLiveVolume() {
        guard active.strengthSession?.id == session.id else { return }
        liveVolumeGeneration &+= 1
        let generation = liveVolumeGeneration
        liveVolumeTask?.cancel()
        var credits = LiveWorkoutVolumeCalculator.CreditCache()
        let currentSets = LiveWorkoutVolumeCalculator.sets(from: session, credits: &credits)
        let weekStart = LiveWorkoutVolumeCalculator.weekStart()
        let windowStart = Calendar.current.date(byAdding: .day, value: -1, to: weekStart) ?? weekStart
        let container = context.container
        let creditsByName = plannedCreditsByName()
        let volumePerformers = volumeSummaryPerformers(currentSets: currentSets)
        let plannedByPerformer = Dictionary(uniqueKeysWithValues: volumePerformers.map { performer in
            (performer.id, session.plannedPrescriptions(forPerformerID: performer.personID))
        })
        liveVolumeTask = Task.detached(priority: .userInitiated) {
            let weeklyContext = ModelContext(container)
            let weeklySessions = ((try? WorkoutRepository.sessions(since: windowStart,
                                                                   in: weeklyContext)) ?? [])
                .filter { $0.countsAsStrengthHistory }
            var weeklyCredits = LiveWorkoutVolumeCalculator.CreditCache()
            let weeklySets = weeklySessions.flatMap {
                LiveWorkoutVolumeCalculator.sets(from: $0, credits: &weeklyCredits)
            }
            var states: [String: LiveWorkoutVolumeState] = [:]
            for performer in volumePerformers {
                let current = LiveWorkoutVolumeCalculator.totals(
                    currentSets, performerKey: performer.id)
                let weekly = LiveWorkoutVolumeCalculator.totals(
                    weeklySets, since: weekStart, performerKey: performer.id)
                let planned = LiveWorkoutVolumeCalculator.plannedTotals(
                    plannedByPerformer[performer.id] ?? [],
                    creditsByName: creditsByName)
                states[performer.id] = LiveWorkoutVolumeState(current: current,
                                                               weekly: weekly,
                                                               planned: planned)
            }
            let next = states[VolumeSummaryPerformer.ownerKey] ?? LiveWorkoutVolumeState()
            let weekCount = weeklySessions.count
            guard !Task.isCancelled else { return }
            await MainActor.run { [next, states, volumePerformers, weekCount] in
                guard liveVolumeGeneration == generation else { return }
                if liveVolumeState != next { liveVolumeState = next }
                if liveVolumePerformerStates != states { liveVolumePerformerStates = states }
                if liveVolumePerformers != volumePerformers { liveVolumePerformers = volumePerformers }
                if weeklyWorkoutCount != weekCount { weeklyWorkoutCount = weekCount }
            }
        }
    }

    private func volumeSummaryPerformers(currentSets: [LiveWorkoutVolumeSet])
    -> [VolumeSummaryPerformer] {
        var result: [VolumeSummaryPerformer] = [.owner]
        for entry in rosterEntries where !entry.isMe {
            guard let id = entry.personID else { continue }
            result.append(VolumeSummaryPerformer(id: id.uuidString,
                                                 name: entry.name,
                                                 personID: id))
        }
        let known = Set(result.map(\.id))
        let unknownKeys = Set(currentSets.map(\.performerKey))
            .subtracting(known)
            .subtracting([VolumeSummaryPerformer.ownerKey])
        for key in unknownKeys.sorted() {
            result.append(VolumeSummaryPerformer(id: key, name: String(localized: "Partner")))
        }
        return result
    }

    func plannedCreditsByName() -> [String: [MuscleGroup: Double]] {
        var result: [String: [MuscleGroup: Double]] = [:]
        for exercise in session.exercisesInOrder {
            result[exercise.name.lowercased()] = exercise.volumeCredits
        }
        for prescription in session.plannedPrescriptions {
            if result[prescription.exerciseName.lowercased()] == nil {
                result[prescription.exerciseName.lowercased()] =
                    ExerciseLibrary.template(matching: prescription.exerciseName)?.volumeCredits ?? [:]
            }
        }
        return result
    }
}
