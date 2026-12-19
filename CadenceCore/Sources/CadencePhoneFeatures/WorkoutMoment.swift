import CadenceCore
import Foundation

/// Time-of-day bucket used by Home recommendations and Coach says.
public enum WorkoutTimeOfDay: String, Codable, CaseIterable, Hashable, Sendable {
    case morning
    case afternoon
    case evening
    case night

    public init(hour: Int) {
        let value = ((hour % 24) + 24) % 24
        switch value {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<22: self = .evening
        default: self = .night
        }
    }

    public init(date: Date, calendar: Calendar = .current) {
        self.init(hour: calendar.component(.hour, from: date))
    }

    public var displayName: String {
        switch self {
        case .morning: return "morning"
        case .afternoon: return "afternoon"
        case .evening: return "evening"
        case .night: return "night"
        }
    }
}

/// Foundation-only weather categories mapped from WeatherKit in the app target.
public enum WorkoutWeatherCondition: String, Codable, CaseIterable, Hashable, Sendable {
    case clear
    case partlyCloudy
    case cloudy
    case fog
    case drizzle
    case rain
    case heavyRain
    case thunderstorms
    case snow
    case sleet
    case windy
    case extreme
    case unknown

    public var isPrecipitation: Bool {
        switch self {
        case .drizzle, .rain, .heavyRain, .thunderstorms, .snow, .sleet:
            return true
        default:
            return false
        }
    }

    public var isSevere: Bool {
        switch self {
        case .heavyRain, .thunderstorms, .snow, .sleet, .extreme:
            return true
        default:
            return false
        }
    }

    public var displayName: String {
        switch self {
        case .clear: return "clear"
        case .partlyCloudy: return "partly cloudy"
        case .cloudy: return "cloudy"
        case .fog: return "foggy"
        case .drizzle: return "drizzle"
        case .rain: return "rain"
        case .heavyRain: return "heavy rain"
        case .thunderstorms: return "thunderstorms"
        case .snow: return "snow"
        case .sleet: return "sleet"
        case .windy: return "windy"
        case .extreme: return "extreme weather"
        case .unknown: return "weather unavailable"
        }
    }
}

/// Small immutable weather snapshot safe to cross actors and to inject in tests.
public struct WorkoutWeatherSnapshot: Codable, Equatable, Hashable, Sendable {
    public let condition: WorkoutWeatherCondition
    public let temperatureCelsius: Double?
    public let feelsLikeCelsius: Double?
    public let precipitationChance: Double?
    public let windSpeedKph: Double?
    public let updatedAt: Date?

    public init(condition: WorkoutWeatherCondition,
                temperatureCelsius: Double? = nil,
                feelsLikeCelsius: Double? = nil,
                precipitationChance: Double? = nil,
                windSpeedKph: Double? = nil,
                updatedAt: Date? = nil) {
        self.condition = condition
        self.temperatureCelsius = temperatureCelsius
        self.feelsLikeCelsius = feelsLikeCelsius
        self.precipitationChance = precipitationChance.map { min(1, max(0, $0)) }
        self.windSpeedKph = windSpeedKph.map { max(0, $0) }
        self.updatedAt = updatedAt
    }

    public var isOutdoorUnsafe: Bool {
        if condition.isPrecipitation || condition.isSevere { return true }
        if let feels = feelsLikeCelsius ?? temperatureCelsius,
           feels <= 0 || feels >= 35 { return true }
        if let precipitationChance, precipitationChance >= 0.5 { return true }
        if let windSpeedKph, windSpeedKph >= 45 { return true }
        return false
    }

    public var isOutdoorFriendly: Bool {
        condition != .unknown && !isOutdoorUnsafe
    }

    /// Plain-language temperature feel used in grounded Coach says facts.
    public var temperatureFeel: String? {
        guard let temp = feelsLikeCelsius ?? temperatureCelsius else { return nil }
        if temp <= 0 { return "freezing" }
        if temp < 8 { return "cold" }
        if temp < 14 {
            return (condition == .clear || condition == .partlyCloudy) ? "cool crisp" : "cool"
        }
        if temp < 20 { return "mild" }
        if temp < 27 { return "warm" }
        if temp < 35 { return "hot" }
        return "very hot"
    }

    public var outdoorUnsafeReason: String? {
        switch condition {
        case .drizzle, .rain: return "rain"
        case .heavyRain: return "heavy rain"
        case .thunderstorms: return "thunderstorms"
        case .snow: return "snow"
        case .sleet: return "sleet"
        case .extreme: return "extreme weather"
        case .clear, .partlyCloudy, .cloudy, .fog, .windy, .unknown:
            break
        }
        if let feels = feelsLikeCelsius ?? temperatureCelsius {
            if feels <= 0 { return "freezing temperatures" }
            if feels >= 35 { return "extreme heat" }
        }
        if let precipitationChance, precipitationChance >= 0.5 {
            return "likely precipitation"
        }
        if let windSpeedKph, windSpeedKph >= 45 {
            return "strong wind"
        }
        return nil
    }

    public var shortDescription: String {
        var pieces: [String] = []
        if let temperatureCelsius {
            pieces.append("\(Int(temperatureCelsius.rounded()))°C")
        }
        pieces.append(condition.displayName)
        if let temperatureFeel {
            pieces.append(temperatureFeel)
        }
        return pieces.joined(separator: " · ")
    }

    /// Grounded fact for Coach says. Weather values come only from this snapshot.
    public var coachFact: String {
        var pieces: [String] = []
        if let temperatureCelsius {
            pieces.append("\(Int(temperatureCelsius.rounded()))°C")
        }
        pieces.append(condition.displayName)
        if let temperatureFeel {
            pieces.append(temperatureFeel)
        }
        let summary = pieces.joined(separator: ", ")
        if isOutdoorUnsafe {
            let reason = outdoorUnsafeReason ?? "unsafe conditions"
            return "Current local weather: \(summary). Outdoor workouts are not recommended: \(reason)."
        }
        return "Current local weather: \(summary). Outdoor workouts are suitable."
    }
}

/// Async weather source. Production uses WeatherKit; tests inject a mock.
public protocol WorkoutWeatherProviding: Sendable {
    func currentWeather() async -> WorkoutWeatherSnapshot?
}

public enum HomeWorkoutModality: String, Codable, Hashable, Sendable {
    case strength
    case cardio
    case yoga
}

/// Value-only completed activity used for typical-time and modality habits.
public struct HomeActivityHistoryEntry: Equatable, Hashable, Sendable {
    public let modality: HomeWorkoutModality
    public let date: Date
    public let durationMinutes: Double
    public let cardioType: CardioType?
    /// False for records that belong only to a partner or were imported as a
    /// duplicate without owner sets; the recommendation evidence skips these.
    public let isOwnerOnly: Bool

    public init(modality: HomeWorkoutModality, date: Date,
                durationMinutes: Double, cardioType: CardioType? = nil,
                isOwnerOnly: Bool = true) {
        self.modality = modality
        self.date = date
        self.durationMinutes = max(0, durationMinutes)
        self.cardioType = cardioType
        self.isOwnerOnly = isOwnerOnly
    }
}

/// Deterministic inference of the user's typical workout time from history.
public struct WorkoutTimeHabit: Equatable, Sendable {
    public let typicalTimeOfDay: WorkoutTimeOfDay?
    public let typicalModality: HomeWorkoutModality?
    public let sampleCount: Int
    public let timeCounts: [WorkoutTimeOfDay: Int]

    public init(typicalTimeOfDay: WorkoutTimeOfDay? = nil,
                typicalModality: HomeWorkoutModality? = nil,
                sampleCount: Int = 0,
                timeCounts: [WorkoutTimeOfDay: Int] = [:]) {
        self.typicalTimeOfDay = typicalTimeOfDay
        self.typicalModality = typicalModality
        self.sampleCount = max(0, sampleCount)
        self.timeCounts = timeCounts
    }

    public static func make(from history: [HomeActivityHistoryEntry],
                            now: Date,
                            calendar: Calendar = .current) -> WorkoutTimeHabit {
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        let recent = history.filter { $0.date <= now && $0.date >= cutoff }
        var counts: [WorkoutTimeOfDay: Int] = [:]
        var daysByBucket: [WorkoutTimeOfDay: Set<Date>] = [:]
        var allDays = Set<Date>()
        for entry in recent {
            let bucket = WorkoutTimeOfDay(date: entry.date, calendar: calendar)
            let day = calendar.startOfDay(for: entry.date)
            counts[bucket, default: 0] += 1
            daysByBucket[bucket, default: []].insert(day)
            allDays.insert(day)
        }
        let order: [WorkoutTimeOfDay] = [.morning, .afternoon, .evening, .night]
        let typicalTime = order.filter { bucket in
            let bucketDays = daysByBucket[bucket]?.count ?? 0
            return bucketDays >= 3 && bucketDays > allDays.count / 2
        }.max { lhs, rhs in
            let l = daysByBucket[lhs]?.count ?? 0
            let r = daysByBucket[rhs]?.count ?? 0
            if l != r { return l < r }
            let li = order.firstIndex(of: lhs) ?? 0
            let ri = order.firstIndex(of: rhs) ?? 0
            return li > ri
        }
        let typicalModality = typicalTime.flatMap { bucket in
            preferredModality(entries: recent, bucket: bucket, calendar: calendar)
        }
        return WorkoutTimeHabit(typicalTimeOfDay: typicalTime,
                                typicalModality: typicalModality,
                                sampleCount: recent.count,
                                timeCounts: counts)
    }

    public func count(for time: WorkoutTimeOfDay) -> Int { timeCounts[time] ?? 0 }

    public func preferredModality(at time: WorkoutTimeOfDay,
                                  history: [HomeActivityHistoryEntry],
                                  now: Date,
                                  calendar: Calendar = .current) -> HomeWorkoutModality? {
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        let recent = history.filter {
            $0.date <= now && $0.date >= cutoff
            && WorkoutTimeOfDay(date: $0.date, calendar: calendar) == time
        }
        return Self.preferredModality(entries: recent, bucket: time, calendar: calendar)
    }

    private static func preferredModality(entries: [HomeActivityHistoryEntry],
                                          bucket: WorkoutTimeOfDay,
                                          calendar: Calendar) -> HomeWorkoutModality? {
        var counts: [HomeWorkoutModality: Int] = [:]
        for entry in entries where WorkoutTimeOfDay(date: entry.date, calendar: calendar) == bucket {
            counts[entry.modality, default: 0] += 1
        }
        let order: [HomeWorkoutModality] = [.strength, .cardio, .yoga]
        return order.max { lhs, rhs in
            let l = counts[lhs] ?? 0
            let r = counts[rhs] ?? 0
            if l != r { return l < r }
            let li = order.firstIndex(of: lhs) ?? 0
            let ri = order.firstIndex(of: rhs) ?? 0
            return li > ri
        }.flatMap { (counts[$0] ?? 0) > 0 ? $0 : nil }
    }
}

/// Time/weather/recommendation facts that Home's Coach says may use.
public struct HomeCoachMoment: Equatable, Sendable {
    public let currentTimeOfDay: WorkoutTimeOfDay
    public let typicalTimeOfDay: WorkoutTimeOfDay?
    public let typicalWorkoutCount: Int
    public let weather: WorkoutWeatherSnapshot?
    public let recommendation: HomeRecommendation?
    public let scheduledToday: [HomeScheduledCoachItem]

    public init(currentTimeOfDay: WorkoutTimeOfDay,
                typicalTimeOfDay: WorkoutTimeOfDay? = nil,
                typicalWorkoutCount: Int = 0,
                weather: WorkoutWeatherSnapshot? = nil,
                recommendation: HomeRecommendation? = nil,
                scheduledToday: [HomeScheduledCoachItem] = []) {
        self.currentTimeOfDay = currentTimeOfDay
        self.typicalTimeOfDay = typicalTimeOfDay
        self.typicalWorkoutCount = max(0, typicalWorkoutCount)
        self.weather = weather
        self.recommendation = recommendation
        self.scheduledToday = scheduledToday
    }

    public var facts: [String] {
        var output = ["Current time of day: \(currentTimeOfDay.displayName)."]
        if let typicalTimeOfDay, typicalWorkoutCount > 0 {
            if typicalTimeOfDay == currentTimeOfDay {
                // Avoid restating the time word: the first fact already supplied it.
                output.append("Workout habit: \(typicalWorkoutCount) recent workouts at this same time of day.")
            } else {
                output.append("Typical workout time from history: \(typicalTimeOfDay.displayName) (\(typicalWorkoutCount) recent workouts happened during the \(typicalTimeOfDay.displayName), not the current \(currentTimeOfDay.displayName)).")
            }
        }
        if let weather {
            output.append(weather.coachFact)
        }
        for item in scheduledToday.prefix(3) {
            output.append("Scheduled today: \(item.title) at \(item.timeText) (\(item.durationMinutes) min).")
        }
        if let recommendation {
            output.append("Recommended next workout: \(recommendation.title).")
            output.append("Why: \(recommendation.reason)")
            if let note = recommendation.contextNote {
                output.append("Context: \(note)")
            }
        }
        return output
    }

    /// Short deterministic Home fallback sentence when Foundation Models is unavailable.
    /// Repeated vocabulary is avoided: if the recommendation title already carries
    /// the time-of-day word (for example "Morning Run"), the weather and habit
    /// clauses use different wording so that word appears only once.
    public var fallbackSentence: String? {
        let timeWord = currentTimeOfDay.displayName
        let titleContainsTime = recommendation?.title
            .localizedCaseInsensitiveContains(timeWord) == true
        var pieces: [String] = []
        if let weather {
            if let feel = weather.temperatureFeel,
               weather.condition == .clear || weather.condition == .partlyCloudy {
                if titleContainsTime {
                    pieces.append("It's \(Self.weatherFeelPhrase(feel)) outside")
                } else {
                    pieces.append("It's a \(feel) \(timeWord)")
                }
            } else if weather.isOutdoorUnsafe {
                if titleContainsTime {
                    pieces.append("It's \(weather.condition.displayName) outside")
                } else {
                    pieces.append("It's \(weather.condition.displayName) this \(timeWord)")
                }
            } else if !titleContainsTime {
                pieces.append("It's \(timeWord)")
            }
        }
        if !scheduledToday.isEmpty {
            let scheduled = scheduledToday.prefix(2)
                .map { "\($0.title) at \($0.timeText)" }
                .joined(separator: " and ")
            pieces.append("Your schedule today includes \(scheduled)")
        }
        if let recommendation {
            if recommendation.modality == .cardio {
                pieces.append("a \(recommendation.title.lowercased()) fits well")
            } else {
                pieces.append("\(recommendation.title) is a solid next session")
            }
        }
        if typicalWorkoutCount > 0, typicalTimeOfDay == currentTimeOfDay {
            pieces.append("it matches your usual routine")
        }
        guard !pieces.isEmpty else { return nil }
        var sentence: String
        if pieces.count > 1, pieces[pieces.count - 1] == "it matches your usual routine" {
            let head = pieces.dropLast().joined(separator: ", ")
            sentence = "\(head), and \(pieces[pieces.count - 1])"
        } else {
            sentence = pieces.joined(separator: ", ")
        }
        if let first = sentence.first {
            sentence = String(first).uppercased() + String(sentence.dropFirst())
        }
        if !sentence.hasSuffix(".") { sentence += "." }
        return sentence
    }

    private static func weatherFeelPhrase(_ feel: String) -> String {
        feel == "cool crisp" ? "cool and crisp" : feel
    }
}
