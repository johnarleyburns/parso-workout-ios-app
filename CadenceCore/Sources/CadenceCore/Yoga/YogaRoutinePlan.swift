import Foundation

/// A routine expanded from fydb++ into pose steps with localized display copy.
public struct YogaRoutinePlan: Sendable, Identifiable {
    public struct Step: Sendable, Identifiable, Hashable {
        public let id: Int
        public let pose: YogaPose
        public let holdSeconds: Int
        public let side: String
        public let cue: String
        public let section: String

        public init(
            id: Int,
            pose: YogaPose,
            holdSeconds: Int,
            side: String,
            cue: String,
            section: String
        ) {
            self.id = id
            self.pose = pose
            self.holdSeconds = holdSeconds
            self.side = side
            self.cue = cue
            self.section = section
        }
    }

    public let id: String
    public let title: String
    public let summary: String
    public let level: String
    public let steps: [Step]
    public let plannedDurationSeconds: Int
    /// Routine-specific cover photo when the catalog provides one.
    public let media: YogaMedia?

    public init(routine: YogaRoutine, catalog: YogaCatalog, locale: String?) {
        self.id = routine.id
        self.title = routine.title(for: locale)
        self.summary = routine.summary(for: locale)
        self.level = routine.level
        self.media = routine.media
        var steps: [Step] = []
        steps.reserveCapacity(routine.steps.count)
        for (index, step) in routine.steps.enumerated() {
            guard let pose = catalog.pose(step.poseID) else { continue }
            steps.append(
                Step(
                    id: index,
                    pose: pose,
                    holdSeconds: max(1, step.holdSeconds),
                    side: step.side,
                    cue: step.cue,
                    section: step.section
                )
            )
        }
        self.steps = steps
        self.plannedDurationSeconds = steps.reduce(0) { $0 + $1.holdSeconds }
    }

    /// A user-authored routine built from poses the catalog already carries.
    /// Pose lookup and missing-pose filtering happen before this initializer,
    /// so the runner only ever sees poses it can display.
    public init(id: String, title: String, summary: String, level: String,
                steps: [Step], media: YogaMedia? = nil) {
        self.id = id
        self.title = title
        self.summary = summary
        self.level = level
        self.steps = steps
        self.plannedDurationSeconds = steps.reduce(0) { $0 + $1.holdSeconds }
        self.media = media
    }

    public var poseCount: Int {
        Set(steps.map(\.pose.id)).count
    }

    /// Whole-minute display duration rounded up from the calculated hold total.
    public var durationMinutes: Int {
        max(1, Int((Double(plannedDurationSeconds) / 60).rounded(.up)))
    }

    /// Cover for a routine. Built-in routines use their own practitioner
    /// photo; custom routines fall back to their first pose photo.
    public var coverMedia: YogaMedia? {
        media ?? steps.first?.pose.media
    }
}

/// Wall-clock step runner for one yoga routine. Pure value type so the phone
/// and Watch share exactly the same countdown, pause, skip, and back behavior.
public struct YogaRoutineRunner: Sendable {
    public let plan: YogaRoutinePlan
    public private(set) var stepIndex: Int
    public private(set) var remainingSeconds: Int
    public private(set) var isPaused: Bool
    public private(set) var completedSteps: Int

    public init(plan: YogaRoutinePlan) {
        self.plan = plan
        self.stepIndex = 0
        self.remainingSeconds = plan.steps.first?.holdSeconds ?? 0
        self.isPaused = false
        self.completedSteps = 0
    }

    public var currentStep: YogaRoutinePlan.Step? {
        guard plan.steps.indices.contains(stepIndex) else { return nil }
        return plan.steps[stepIndex]
    }

    public var nextStep: YogaRoutinePlan.Step? {
        let next = stepIndex + 1
        guard plan.steps.indices.contains(next) else { return nil }
        return plan.steps[next]
    }

    public var isFinished: Bool {
        stepIndex >= plan.steps.count
    }

    public var progress: Double {
        guard plan.plannedDurationSeconds > 0 else { return 0 }
        let elapsed = plan.plannedDurationSeconds - remainingTotalSeconds
        return min(1, max(0, Double(elapsed) / Double(plan.plannedDurationSeconds)))
    }

    public var remainingTotalSeconds: Int {
        let current = isFinished ? 0 : max(0, remainingSeconds)
        let rest = plan.steps.dropFirst(stepIndex + 1).reduce(0) { $0 + $1.holdSeconds }
        return current + rest
    }

    public mutating func tick() {
        guard !isPaused, !isFinished else { return }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
        } else {
            advance()
        }
    }

    /// Reconcile a wall-clock gap (background, wrist-down, or a delayed tick).
    /// Paused and finished runners never consume elapsed time.
    public mutating func tick(by seconds: Int) {
        guard !isPaused, !isFinished, seconds > 0 else { return }
        var remaining = seconds
        while remaining > 0 && !isFinished {
            if remainingSeconds > remaining {
                remainingSeconds -= remaining
                remaining = 0
            } else {
                remaining -= remainingSeconds
                advance()
            }
        }
    }

    public mutating func advance() {
        guard !isFinished else { return }
        completedSteps += 1
        stepIndex += 1
        remainingSeconds = currentStep?.holdSeconds ?? 0
    }

    public mutating func goBack() {
        guard stepIndex > 0 else { return }
        stepIndex -= 1
        remainingSeconds = currentStep?.holdSeconds ?? 0
        completedSteps = max(0, completedSteps - 1)
    }

    /// Jumps directly to a pose in the routine (List poses selection).
    public mutating func jump(to index: Int) {
        guard plan.steps.indices.contains(index) else { return }
        stepIndex = index
        remainingSeconds = plan.steps[index].holdSeconds
    }

    public mutating func togglePause() {
        isPaused.toggle()
    }

    public mutating func pause() {
        isPaused = true
    }

    public mutating func resume() {
        isPaused = false
    }

    public mutating func addTime(_ seconds: Int) {
        guard !isFinished, seconds != 0 else { return }
        remainingSeconds = max(1, remainingSeconds + seconds)
    }
}

public enum YogaRoutinePlanBuilder {
    public static func plans(
        catalog: YogaCatalog,
        locale: String?
    ) -> [YogaRoutinePlan] {
        catalog.routines.flatMap { routine -> [YogaRoutinePlan] in
            let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: locale)
            guard routine.id == "hot-26" else { return [plan] }
            return [plan] + hot26Variants(from: plan)
        }
    }

    /// Hot 26 Single runs every distinct pose once; Hot 26 Fast runs that same
    /// single sequence at half the per-pose hold. Durations recalculate from
    /// the resulting steps in `YogaRoutinePlan`.
    static func hot26Variants(from base: YogaRoutinePlan) -> [YogaRoutinePlan] {
        var seen = Set<String>()
        var singleSteps: [YogaRoutinePlan.Step] = []
        for step in base.steps where seen.insert(step.pose.id).inserted {
            singleSteps.append(YogaRoutinePlan.Step(
                id: singleSteps.count,
                pose: step.pose,
                holdSeconds: step.holdSeconds,
                side: step.side,
                cue: step.cue,
                section: step.section))
        }
        let fastSteps = singleSteps.map { step in
            YogaRoutinePlan.Step(
                id: step.id,
                pose: step.pose,
                holdSeconds: max(1, step.holdSeconds / 2),
                side: step.side,
                cue: step.cue,
                section: step.section)
        }
        // Give each variant its own authentic Hot 26 posture photo instead of
        // repeating the base routine's cover. Prefer the opening breath and a
        // distinct standing posture, with a catalog-order fallback.
        let baseMediaID = base.media?.mediaID
        let singleMedia = singleSteps.first(where: { $0.pose.id == "standing-deep-breathing" })?.pose.media
            ?? singleSteps.first(where: { $0.pose.media?.mediaID != baseMediaID })?.pose.media
        let fastMedia = singleSteps.first(where: { $0.pose.id == "standing-separate-leg-head-to-knee" })?.pose.media
            ?? singleSteps.first(where: { step in
                guard let media = step.pose.media else { return false }
                return media.mediaID != baseMediaID && media.mediaID != singleMedia?.mediaID
            })?.pose.media
        let single = YogaRoutinePlan(
            id: "\(base.id)-single",
            title: "\(base.title) Single",
            summary: "Each pose once.",
            level: base.level,
            steps: singleSteps,
            media: singleMedia)
        let fast = YogaRoutinePlan(
            id: "\(base.id)-fast",
            title: "\(base.title) Fast",
            summary: "Each pose once at half time.",
            level: base.level,
            steps: fastSteps,
            media: fastMedia)
        return [single, fast]
    }
}
