import Foundation

/// Reads the `activities.csv` in a Strava account export.
enum StravaCSV {
    static func rows(in data: Data) throws -> [ActivityImportPlan.StravaRow] {
        var text = String(decoding: data, as: UTF8.self)
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let table = parse(text)
        guard let header = table.first else { return [] }
        // "Distance" and "Elapsed Time" appear twice; the second one is in meters
        // and whole seconds, the first in the account's own units.
        func column(_ name: String, last: Bool = false) -> Int? {
            last ? header.lastIndex(of: name) : header.firstIndex(of: name)
        }
        guard let idColumn = column("Activity ID"), let dateColumn = column("Activity Date"),
              let sportColumn = column("Activity Type") else { return [] }
        let nameColumn = column("Activity Name"), fileColumn = column("Filename")
        let elapsedColumn = column("Elapsed Time", last: true), movingColumn = column("Moving Time")
        let metersColumns = header.indices.filter { header[$0] == "Distance" }
        let climbColumn = column("Elevation Gain"), averageColumn = column("Average Heart Rate")
        let maximumColumn = column("Max Heart Rate", last: true), caloriesColumn = column("Calories")
        return table.dropFirst().compactMap { row in
            func text(_ column: Int?) -> String? {
                guard let column, column < row.count, !row[column].isEmpty else { return nil }
                return row[column]
            }
            func number(_ column: Int?) -> Double? { text(column).flatMap(Double.init) }
            guard let id = text(idColumn), let start = text(dateColumn).flatMap(date),
                  let sport = text(sportColumn), let elapsed = number(elapsedColumn), elapsed > 0 else { return nil }
            var meters = metersColumns.count > 1 ? number(metersColumns.last) : nil
            if meters == nil, let kilometers = number(metersColumns.first) { meters = kilometers * 1_000 }
            return ActivityImportPlan.StravaRow(
                id: id, start: start, name: text(nameColumn) ?? "", sport: sport, file: text(fileColumn),
                elapsed: elapsed, moving: number(movingColumn), meters: meters.flatMap { $0 > 0 ? $0 : nil },
                climb: number(climbColumn), averageHR: number(averageColumn), maximumHR: number(maximumColumn),
                calories: number(caloriesColumn))
        }
    }

    /// "Dec 24, 2025, 3:04:05 PM", always in UTC.
    static func date(_ text: String) -> Date? {
        let clean = text.replacingOccurrences(of: "\u{202F}", with: " ")
        for format in ["MMM d, yyyy, h:mm:ss a", "d MMM yyyy, HH:mm:ss", "yyyy-MM-dd HH:mm:ss"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format
            if let date = formatter.date(from: clean) { return date }
        }
        return nil
    }

    /// Standard CSV: quoted fields may hold commas, line breaks and doubled quotes.
    static func parse(_ text: String, separator: Unicode.Scalar = ",") -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = ""
        var quoted = false
        var iterator = text.unicodeScalars.makeIterator()
        var pending: Unicode.Scalar?
        while let c = pending ?? iterator.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    let next = iterator.next()
                    if next == "\"" { field.append("\"") } else { quoted = false; pending = next }
                } else {
                    field.unicodeScalars.append(c)
                }
            } else if c == "\"" {
                quoted = true
            } else if c == separator {
                row.append(field); field = ""
            } else if c == "\n" {
                row.append(field); field = ""
                rows.append(row); row = []
            } else if c != "\r" {
                field.unicodeScalars.append(c)
            }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }
}
