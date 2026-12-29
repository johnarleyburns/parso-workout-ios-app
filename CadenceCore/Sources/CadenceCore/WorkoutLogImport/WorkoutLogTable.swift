import Foundation

/// The rows of an exported CSV and what its columns mean. The apps name the same
/// column differently ("Weight", "Weight (kg)", "weight_lbs"), and so do their versions.
struct WorkoutLogTable {
    enum Column { case date, end, title, duration, exercise, order, weight, reps, rpe, meters, seconds, notes, workoutNotes }

    private(set) var source: WorkoutLogFile.Source?
    private(set) var declaredUnit: MeasurementUnitPreference?
    private(set) var rows: [[String]] = []
    var fallbackUnit = MeasurementUnitPreference.kilograms
    private var columns: [Column: Int] = [:]
    private var weightUnitColumn: Int?, distanceUnitColumn: Int?
    /// Meters in one unit of the distance column, when its name says so.
    private var distanceScale: Double?

    init?(_ data: Data) {
        guard var text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { return nil }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        guard let first = text.split(whereSeparator: \.isNewline).first else { return nil }
        let separator: Unicode.Scalar = first.contains(";") ? ";" : first.contains("\t") ? "\t" : ","
        let table = StravaCSV.parse(text, separator: separator)
        guard let header = table.first?.map({ $0.trimmingCharacters(in: .whitespaces).lowercased() }) else { return nil }
        rows = Array(table.dropFirst())
        func index(_ names: String...) -> Int? {
            header.firstIndex { name in names.contains { name == $0 || name.hasPrefix($0 + " (") || name.hasPrefix($0 + "(") } }
        }
        if index("exercise_title") != nil, index("start_time") != nil {
            source = .hevy
        } else if index("exercise name") != nil, index("workout name") != nil, index("date") != nil {
            source = .strong
        } else if index("exercise") != nil, index("date") != nil, index("iswarmup", "multiplier") != nil {
            source = .fitbod
        } else if index("exercise") != nil, index("date") != nil, index("category") != nil {
            source = .fitNotes
        }
        columns[.date] = index("date", "start_time")
        columns[.end] = index("end_time")
        columns[.title] = index("workout name", "title")
        columns[.exercise] = index("exercise name", "exercise_title", "exercise")
        columns[.order] = index("set order", "set_type", "iswarmup")
        columns[.reps] = index("reps")
        columns[.rpe] = index("rpe")
        columns[.notes] = index("notes", "exercise_notes", "comment", "note")
        columns[.workoutNotes] = index("workout notes", "description")
        columns[.seconds] = index("seconds", "duration_seconds", "time")
        if source == .strong { columns[.duration] = index("duration") } else if source == .fitbod { columns[.seconds] = index("duration") }
        weightUnitColumn = index("weight unit")
        distanceUnitColumn = index("distance unit")

        if let weight = header.firstIndex(where: { $0.hasPrefix("weight") && $0 != "weight unit" }) {
            columns[.weight] = weight
            let name = header[weight]
            if name.contains("kg") { declaredUnit = .kilograms } else if name.contains("lb") { declaredUnit = .pounds }
        }
        if declaredUnit == nil, let weightUnitColumn, let unit = rows.lazy.compactMap({ Self.unit($0, weightUnitColumn) }).first {
            declaredUnit = unit
        }
        if let distance = header.firstIndex(where: { $0.hasPrefix("distance") && $0 != "distance unit" }) {
            columns[.meters] = distance
            let name = header[distance]
            if name.contains("mile") || name.contains("(mi)") { distanceScale = DistanceFormat.metersPerMile }
            else if name.contains("km") || name.contains("kilom") { distanceScale = 1_000 }
            else if name.contains("meter") || name.contains("(m)") { distanceScale = 1 }
        }
    }

    private static func unit(_ row: [String], _ column: Int) -> MeasurementUnitPreference? {
        guard column < row.count else { return nil }
        let text = row[column].lowercased()
        return text.hasPrefix("kg") ? .kilograms : text.hasPrefix("lb") ? .pounds : nil
    }

    func text(_ row: [String], _ column: Column) -> String? {
        guard let index = columns[column], index < row.count else { return nil }
        let value = row[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// "82.5" and "82,5". A file separated by semicolons uses the comma for decimals.
    func number(_ row: [String], _ column: Column) -> Double? {
        text(row, column).flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) }.flatMap { $0.isFinite ? $0 : nil }
    }

    func kilograms(_ row: [String]) -> Double {
        let unit = weightUnitColumn.flatMap { Self.unit(row, $0) } ?? declaredUnit ?? fallbackUnit
        return WorkoutMath.canonical(max(0, number(row, .weight) ?? 0), from: unit)
    }

    func meters(_ row: [String]) -> Double? {
        guard let value = number(row, .meters), value > 0 else { return nil }
        var scale = distanceScale
        if let column = distanceUnitColumn, column < row.count {
            switch row[column].lowercased() {
            case "km", "kilometers", "kilometres": scale = 1_000
            case "mi", "miles": scale = DistanceFormat.metersPerMile
            case "m", "meters", "metres": scale = 1
            case "ft", "feet": scale = DistanceFormat.metersPerFoot
            default: break
            }
        }
        return value * (scale ?? ((declaredUnit ?? fallbackUnit) == .pounds ? DistanceFormat.metersPerMile : 1_000))
    }

    /// Seconds, or "0:32:10" as FitNotes writes them.
    func seconds(_ row: [String]) -> Double {
        guard let text = text(row, .seconds) else { return 0 }
        guard text.contains(":") else { return number(row, .seconds) ?? 0 }
        return text.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) }
    }

    /// nil for a row that is not a set, such as Strong's rest timer and note rows.
    func kind(_ row: [String]) -> SetKind? {
        guard let value = text(row, .order)?.lowercased() else { return .working }
        switch value {
        case "w", "warmup", "warm up", "true": return .warmup
        case "d", "dropset", "drop": return .drop
        case "f", "failure": return .failure
        case "normal", "false": return .working
        default: return Int(value) != nil ? .working : source == .strong ? nil : .working
        }
    }

    func end(_ row: [String], start: Date, dates: WorkoutLogDates) -> Date? {
        if let end = text(row, .end).flatMap(dates.date), end > start { return end }
        guard let duration = text(row, .duration).flatMap(Self.duration), duration > 0 else { return nil }
        return start.addingTimeInterval(duration)
    }

    /// "1h 5m", "45m", "01:02:00" or plain seconds.
    static func duration(_ text: String) -> Double? {
        if text.contains(":") { return text.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) } }
        if let seconds = Double(text) { return seconds }
        var total = 0.0, digits = ""
        for character in text.lowercased() {
            if character.isNumber { digits.append(character); continue }
            guard let value = Double(digits) else { continue }
            switch character {
            case "h": total += value * 3_600
            case "m": total += value * 60
            case "s": total += value
            default: continue
            }
            digits = ""
        }
        return total > 0 ? total : nil
    }
}

/// The date formats these apps have used. A date alone means midday, so it stays
/// on its day when the time zone changes.
struct WorkoutLogDates {
    private let formatters: [DateFormatter]
    private let dayOnly: DateFormatter

    init(timeZone: TimeZone) {
        func formatter(_ format: String) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = timeZone
            formatter.dateFormat = format
            return formatter
        }
        formatters = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm:ss Z", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ssZ",
                      "d MMM yyyy, HH:mm", "MMM d, yyyy, h:mm a", "MMM d, yyyy 'at' h:mm a"].map(formatter)
        dayOnly = formatter("yyyy-MM-dd")
    }

    func date(_ text: String) -> Date? {
        let clean = text.replacingOccurrences(of: "\u{202F}", with: " ")
        if clean.count == 10, let day = dayOnly.date(from: clean) { return day.addingTimeInterval(12 * 3_600) }
        for formatter in formatters { if let date = formatter.date(from: clean) { return date } }
        return nil
    }
}
