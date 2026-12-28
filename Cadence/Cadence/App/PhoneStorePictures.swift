#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The App Store pictures: real screens with sample data, one launch each
/// (`-CadenceStorePicture <name>`). Captions are added afterwards by
/// scripts/compose-store-pictures.py. Never compiled into a release.
enum PhoneStorePicture: String, CaseIterable {
    case home, workout, science, run, muscles, race, yoga, privacy

    static var requested: PhoneStorePicture? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-CadenceStorePicture"),
              arguments.indices.contains(index + 1) else { return nil }
        return PhoneStorePicture(rawValue: arguments[index + 1])
    }

    /// Mild weather for the conditions row; the simulator has no WeatherKit access.
    static var sampleWeather: WorkoutWeatherSnapshot? {
        guard requested == .home else { return nil }
        return WorkoutWeatherSnapshot(condition: .partlyCloudy, temperatureCelsius: 19,
                                      precipitationChance: 0, updatedAt: Date())
    }
}

@MainActor
struct PhoneStorePictureContent: View {
    let picture: PhoneStorePicture
    let fixtures: PhoneScreenshotFixtures
    @Environment(\.modelContext) private var context

    @ViewBuilder
    var body: some View {
        switch picture {
        case .home:
            HomeView()
        case .workout:
            if let session = PhoneStoreSamples.liveSession(in: context) {
                NavigationStack { SessionView(session: session) }
            }
        case .science:
            NavigationStack { CoachMethodologyView() }
        case .run:
            if let run = PhoneStoreSamples.run(in: context) {
                NavigationStack { CardioDetailView(workout: run) }
            }
        case .muscles:
            NavigationStack {
                ProgMusclesDetailView(
                    rows: PhoneStoreSamples.muscleRows, setsPerMuscleGoal: 12,
                    muscleHistory: fixtures.muscleHistory.map { [$0] } ?? [],
                    unit: PhoneStoreSamples.weightUnit,
                    onFindBackExercise: {}, onSelectSection: { _ in })
            }
        case .race:
            NavigationStack { RacePlanView(entries: PhoneStoreSamples.raceEntries()) }
        case .yoga:
            if let plan = fixtures.yogaPlan, let catalog = fixtures.yogaCatalog {
                NavigationStack { YogaRoutinePlayerView(plan: plan, catalog: catalog) }
            }
        case .privacy:
            NavigationStack { AboutView() }
        }
    }
}

@MainActor
enum PhoneStoreSamples {
    private static let device = "store-picture"

    static var weightUnit: MeasurementUnitPreference {
        Locale.current.measurementSystem == .us ? .pounds : .kilograms
    }

    /// Weights people really load: 185 lb in the US, 80 kg elsewhere.
    private static func load(pounds: Double, kilograms: Double) -> Double {
        weightUnit == .pounds ? pounds * 0.45359237 : kilograms
    }

    static func prepare(_ picture: PhoneStorePicture, context: ModelContext, settings: AppSettings,
                        active: ActiveWorkoutModel, fixtures: PhoneScreenshotFixtures) async {
        settings.unit = weightUnit
        settings.distanceUnit = DistanceFormat.storedUnit()
        ScreenshotSupport.moveSeedBack(in: context)
        switch picture {
        case .home:
            // Strength is due, so the coach recommends a strength workout.
            settings.excludedCardioTypeRawValues = CardioType.allCases.map(\.rawValue)
        case .workout:
            if let session = liveSession(in: context) { _ = active.startStrength(session) }
        case .race:
            ActivityPreferences.shared.racePlan = racePlan()
        default:
            break
        }
        await fixtures.prepareStorePicture(picture, context: context)
    }

    static func liveSession(in context: ModelContext) -> WorkoutSession? {
        let mark = device
        if let existing = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.originDevice == mark })))?.first { return existing }
        guard let session = ScreenshotSupport.makeScreenshotWorkout(in: context) else { return nil }
        session.originDevice = mark
        let loads = [load(pounds: 185, kilograms: 80), load(pounds: 95, kilograms: 45),
                     load(pounds: 135, kilograms: 60)]
        let names = session.plannedExerciseNames
        session.setPlannedPrescriptionsPreservingExerciseNames(zip(names, loads).map { name, weight in
            PlannedExercisePrescription(exerciseName: name, sets: (0..<3).map { _ in
                PlannedSetPrescription(targetReps: 8, targetWeightKg: weight)
            })
        })
        try? context.save()
        return session
    }

    static var muscleRows: [HomeDashboardState.VolumeRow] {
        HomeDashboardPresenter.volumeRows(
            setsByGroup: [.chest: 12, .shoulders: 11, .triceps: 9, .biceps: 8, .middleBack: 10, .lats: 9,
                          .quadriceps: 12, .glutes: 10, .hamstrings: 4, .calves: 6, .abdominals: 7],
            tracked: [.chest, .shoulders, .triceps, .biceps, .middleBack, .lats, .quadriceps,
                      .glutes, .hamstrings, .calves, .abdominals])
    }

    // MARK: - Run

    /// One lap of Central Park, New York, counterclockwise from Columbus Circle.
    private static let loop: [(Double, Double)] = [
        (40.76855, -73.98060), (40.76790, -73.97690), (40.76875, -73.97390), (40.77080, -73.97230),
        (40.77330, -73.97060), (40.77560, -73.96870), (40.77790, -73.96660), (40.78020, -73.96480),
        (40.78260, -73.96130), (40.78560, -73.95850), (40.78860, -73.95620), (40.79150, -73.95420),
        (40.79400, -73.95260), (40.79640, -73.95130), (40.79800, -73.95240), (40.79830, -73.95480),
        (40.79700, -73.95680), (40.79440, -73.95790), (40.79200, -73.96010), (40.78930, -73.96330),
        (40.78640, -73.96650), (40.78350, -73.96890), (40.78060, -73.97050), (40.77790, -73.97250),
        (40.77530, -73.97500), (40.77270, -73.97660), (40.77030, -73.97890), (40.76855, -73.98060),
    ]

    static func run(in context: ModelContext) -> CardioWorkout? {
        let mark = device
        if let existing = (try? context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.originDevice == mark })))?.first { return existing }
        let points = smoothLoop(steps: 24)
        var fixes: [LocationFix] = [], heart: [HRSamplePoint] = []
        var time = 0.0, meters = 0.0
        for (index, point) in points.enumerated() {
            let share = Double(index) / Double(points.count)
            if index > 0 {
                let step = distance(points[index - 1], point)
                meters += step
                // About 5:15 per kilometer, slower uphill and faster at the end.
                time += step / 1_000 * (318 + 16 * sin(share * 4 * .pi) - 14 * share)
            }
            fixes.append(LocationFix(t: time, lat: point.0, lon: point.1,
                                     elevation: 24 + 14 * sin(share * 2 * .pi) + 5 * sin(share * 6 * .pi)))
            heart.append(HRSamplePoint(t: time, bpm: 138 + 18 * share + 5 * sin(share * 8 * .pi)))
        }
        let start = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        let run = CardioWorkout(type: .run, start: start, end: start.addingTimeInterval(time), distance: meters,
                                activeEnergy: 640, avgHeartRate: 149, maxHeartRate: 164, source: .watch, originDevice: mark)
        run.trackArchive = ActivityTrackArchive(route: fixes, heartRate: heart).encoded()
        context.insert(run)
        try? context.save()
        return run
    }

    /// A Catmull-Rom curve through the loop, so the line bends like a road.
    private static func smoothLoop(steps: Int) -> [(Double, Double)] {
        let count = loop.count - 1
        var result: [(Double, Double)] = []
        for index in 0..<count {
            let p0 = loop[(index + count - 1) % count], p1 = loop[index]
            let p2 = loop[(index + 1) % count], p3 = loop[(index + 2) % count]
            for step in 0..<steps {
                let t = Double(step) / Double(steps)
                result.append((curve(p0.0, p1.0, p2.0, p3.0, t), curve(p0.1, p1.1, p2.1, p3.1, t)))
            }
        }
        result.append(loop[0])
        return result
    }

    private static func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ t: Double) -> Double {
        let linear = (c - a) * t
        let square = (2 * a - 5 * b + 4 * c - d) * t * t
        let cube = (3 * b - a - 3 * c + d) * t * t * t
        return 0.5 * (2 * b + linear + square + cube)
    }

    private static func distance(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let north = (b.0 - a.0) * 111_320
        let east = (b.1 - a.1) * 111_320 * cos(a.0 * .pi / 180)
        return (north * north + east * east).squareRoot()
    }

    // MARK: - Race plan

    /// A half marathon plan three weeks in.
    static func racePlan() -> RacePlan? {
        let calendar = Calendar.current
        guard let started = calendar.date(byAdding: .day, value: -24, to: Date()),
              let race = calendar.date(byAdding: .day, value: 58, to: Date()) else { return nil }
        let recent = RecentTraining(longestRunMeters: 11_000, weeklyRunMeters: 26_000,
                                    easySecondsPerKilometer: 345)
        return try? RacePlanBuilder.build(.init(goal: .halfMarathon, raceDate: race, days: 4, longDay: 1),
                                          recent: recent, now: started).plan
    }

    /// Every session so far was run.
    static func raceEntries() -> [DistanceEntry] {
        (ActivityPreferences.shared.racePlan?.sessions ?? []).filter { $0.date < Date() }.map {
            DistanceEntry(type: $0.type, start: $0.date, meters: $0.meters, movingSeconds: $0.meters * 0.34)
        }
    }
}
#endif
