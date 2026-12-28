import Foundation

/// Distance, pace, speed and height in the person's own unit.
public enum DistanceFormat {
    public static let metersPerMile = 1_609.344
    public static let metersPerYard = 0.9144
    public static let metersPerFoot = 0.3048

    /// The unit chosen in Settings. Screens that already hold the setting pass
    /// it in; shared formatting without one reads it here.
    public static func storedUnit(_ defaults: UserDefaults = .standard) -> DistanceUnitPreference {
        defaults.string(forKey: SettingsKey.distanceUnit).flatMap(DistanceUnitPreference.init(rawValue:))
            ?? SettingsDefault.distanceUnit
    }

    /// Stores the region's own unit the first time the app runs. Returns whether it did.
    @discardableResult
    public static func seedUnitIfNeeded(_ defaults: UserDefaults = .standard, locale: Locale = .current) -> Bool {
        guard defaults.string(forKey: SettingsKey.distanceUnit) == nil else { return false }
        defaults.set(DistanceUnitPreference.unitDefault(locale: locale).rawValue, forKey: SettingsKey.distanceUnit)
        return true
    }

    /// Meters in one kilometer or mile.
    public static func unitMeters(_ unit: DistanceUnitPreference) -> Double {
        unit == .miles ? metersPerMile : 1_000
    }

    public static func distance(_ meters: Double, unit: DistanceUnitPreference) -> String {
        switch unit {
        case .kilometers:
            return meters >= 1_000 ? String(format: "%.2f km", meters / 1_000).withLocalDecimals : String(format: "%.0f m", meters)
        case .miles:
            return String(format: "%.2f mi", meters / metersPerMile).withLocalDecimals
        }
    }

    /// Whole-number totals for a week, month or year.
    public static func total(_ meters: Double, unit: DistanceUnitPreference) -> String {
        let value = meters / unitMeters(unit)
        return String(format: value >= 100 ? "%.0f %@" : "%.1f %@", value, unit.abbreviation).withLocalDecimals
    }

    public static func pace(secPerKm: Double?, unit: DistanceUnitPreference) -> String {
        guard let secPerKm, secPerKm.isFinite, secPerKm > 0 else { return "—" }
        guard let seconds = wholePaceSeconds(secPerKm * unitMeters(unit) / 1_000) else { return "—" }
        return String(format: "%d:%02d /%@", seconds / 60, seconds % 60, unit.abbreviation)
    }

    /// Whole seconds of a pace, or nil when nobody moves that slowly. In the first
    /// meters a pace can be any size, and turning a huge one into the Watch's
    /// 32-bit `Int` ends the app.
    public static func wholePaceSeconds(_ value: Double) -> Int? {
        value.isFinite && value >= 0 && value < 100 * 60 ? Int(value) : nil
    }

    public static func speed(secPerKm: Double?, unit: DistanceUnitPreference) -> String {
        guard let secPerKm, secPerKm.isFinite, secPerKm > 0 else { return "—" }
        return speed(metersPerSecond: 1_000 / secPerKm, unit: unit)
    }

    public static func speed(metersPerSecond: Double, unit: DistanceUnitPreference) -> String {
        let value = metersPerSecond * 3_600 / unitMeters(unit)
        return String(format: unit == .miles ? "%.1f mph" : "%.1f km/h", value).withLocalDecimals
    }

    /// Swimmers use time per 100, in the pool's own unit.
    public static func swimPace(secPerKm: Double?, yards: Bool) -> String {
        guard let secPerKm, secPerKm.isFinite, secPerKm > 0 else { return "—" }
        guard let seconds = wholePaceSeconds((secPerKm / 10 * (yards ? metersPerYard : 1)).rounded()) else { return "—" }
        return String(format: "%d:%02d /100 %@", seconds / 60, seconds % 60, yards ? "yd" : "m")
    }

    public static func swimDistance(_ meters: Double, yards: Bool) -> String {
        String(format: "%.0f %@", yards ? meters / metersPerYard : meters, yards ? "yd" : "m")
    }

    /// The rate a sport is usually read in: pace, speed, time per 100 or per 500.
    public static func rate(secPerKm: Double?, type: CardioType, unit: DistanceUnitPreference,
                            poolLengthMeters: Double? = nil) -> String {
        switch type {
        case .cycle:
            return speed(secPerKm: secPerKm, unit: unit)
        case .swim:
            return swimPace(secPerKm: secPerKm, yards: usesYards(poolLengthMeters: poolLengthMeters, unit: unit))
        default:
            return pace(secPerKm: secPerKm, unit: unit)
        }
    }

    /// Yard pools are 25 or 50 yards long; without a pool the setting decides.
    public static func usesYards(poolLengthMeters: Double?, unit: DistanceUnitPreference) -> Bool {
        guard let poolLengthMeters, poolLengthMeters > 0 else { return unit == .miles }
        let yards = poolLengthMeters / metersPerYard
        return abs(yards - yards.rounded()) < 0.05 && abs(poolLengthMeters - poolLengthMeters.rounded()) > 0.05
    }

    public static func elevation(_ meters: Double, unit: DistanceUnitPreference) -> String {
        unit == .miles ? String(format: "%.0f ft", meters / metersPerFoot) : String(format: "%.0f m", meters)
    }
}

/// Pounds and miles in the US, kilograms elsewhere, until the person chooses.
public enum RegionalUnits {
    /// Runs at launch. The distance unit is stored the first time the app opens, so
    /// an app already in use keeps the weight unit it has been showing.
    @discardableResult
    public static func seedIfNeeded(_ defaults: UserDefaults = .standard, locale: Locale = .current) -> Bool {
        let isNew = defaults.string(forKey: SettingsKey.distanceUnit) == nil
        guard isNew else { return false }
        if defaults.string(forKey: SettingsKey.unit) == nil {
            let unit: MeasurementUnitPreference = locale.measurementSystem == .us ? .pounds : .kilograms
            defaults.set(unit.rawValue, forKey: SettingsKey.unit)
        }
        return DistanceFormat.seedUnitIfNeeded(defaults, locale: locale)
    }
}

extension String {
    /// "2.14 km" as written in the person's language: "2,14 km" in German.
    public var withLocalDecimals: String {
        replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
    }
}
