import Foundation

public enum PrayerCalculationError: Error, Equatable {
    case invalidDate, invalidCoordinate, invalidAngle, sunDoesNotCrossAltitude
    case invalidMinutes, invalidSequence
}

public struct GregorianDay: Equatable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let ordinal: Int
    public let daysInYear: Int

    public init(year: Int, month: Int, day: Int) throws {
        guard (1901...2099).contains(year), (1...12).contains(month),
              (1...31).contains(day) else { throw PrayerCalculationError.invalidDate }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              calendar.component(.year, from: date) == year,
              calendar.component(.month, from: date) == month,
              calendar.component(.day, from: date) == day,
              let ordinal = calendar.ordinality(of: .day, in: .year, for: date),
              let range = calendar.range(of: .day, in: .year, for: date)
        else { throw PrayerCalculationError.invalidDate }
        self.year = year; self.month = month; self.day = day
        self.ordinal = ordinal; self.daysInYear = range.count
    }
}

public struct Coordinate: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double

    /// Positive latitude = north, positive longitude = east.
    public init(latitude: Double, longitude: Double) throws {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) < 90,
              abs(longitude) <= 180 else { throw PrayerCalculationError.invalidCoordinate }
        self.latitude = latitude; self.longitude = longitude
    }
}

public struct PrayerOffsets: Equatable, Sendable {
    /// Signed minutes relative to the reference city. Positive means later.
    public let dawn: Int
    public let noon: Int
    public let sunset: Int

    public init(dawn: Int, noon: Int, sunset: Int) {
        self.dawn = dawn; self.noon = noon; self.sunset = sunset
    }
}

public struct PrayerTimes: Equatable, Sendable {
    public let fajr: Int
    public let sunrise: Int
    public let dhuhr: Int
    public let asr: Int
    public let maghrib: Int
    public let isha: Int

    /// Times are minutes since local midnight on the given civil day.
    public init(fajr: Int, sunrise: Int, dhuhr: Int, asr: Int, maghrib: Int, isha: Int) throws {
        let all = [fajr, sunrise, dhuhr, asr, maghrib, isha]
        guard all.allSatisfy({ (0..<1440).contains($0) }) else {
            throw PrayerCalculationError.invalidMinutes
        }
        guard zip(all, all.dropFirst()).allSatisfy({ $0.0 < $0.1 }) else {
            throw PrayerCalculationError.invalidSequence
        }
        self.fajr = fajr; self.sunrise = sunrise; self.dhuhr = dhuhr
        self.asr = asr; self.maghrib = maghrib; self.isha = isha
    }

    /// Legacy regional-offset convention: dawn applies to Fajr and sunrise;
    /// sunset applies to Asr, Maghrib and Isha. The reference timetable is not altered.
    public func applying(_ offset: PrayerOffsets) throws -> PrayerTimes {
        // Bound the offsets before arithmetic to prevent integer overflow.
        guard [offset.dawn, offset.noon, offset.sunset].allSatisfy({ (-1440...1440).contains($0) })
        else { throw PrayerCalculationError.invalidMinutes }
        return try PrayerTimes(fajr: fajr + offset.dawn, sunrise: sunrise + offset.dawn,
                               dhuhr: dhuhr + offset.noon, asr: asr + offset.sunset,
                               maghrib: maghrib + offset.sunset, isha: isha + offset.sunset)
    }
}

public struct OffsetCalculator: Sendable {
    public let dawnDepression: Double
    public let sunsetDepression: Double

    /// 15.5° is an experimental calibration, not an official religious standard.
    /// 0.833° is the conventional approximate apparent sunset altitude.
    public init(dawnDepression: Double = 15.5, sunsetDepression: Double = 0.833) throws {
        guard dawnDepression.isFinite, sunsetDepression.isFinite,
              (0...30).contains(dawnDepression), (0...2).contains(sunsetDepression),
              dawnDepression > sunsetDepression else { throw PrayerCalculationError.invalidAngle }
        self.dawnDepression = dawnDepression; self.sunsetDepression = sunsetDepression
    }

    /// NOAA fractional-year approximation, evaluated at civil day noon.
    /// For two locations sharing a time zone, the equation of time cancels.
    public func offsets(on date: GregorianDay, reference: Coordinate,
                        destination: Coordinate) throws -> PrayerOffsets {
        let gamma = 2 * Double.pi * Double(date.ordinal - 1) / Double(date.daysInYear)
        let decl = 0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma)
                 - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
                 - 0.002697 * cos(3 * gamma) + 0.001480 * sin(3 * gamma)
        let noon = 4 * (reference.longitude - destination.longitude)
        let dawnReference = try hourAngle(reference.latitude, decl, dawnDepression)
        let dawnDestination = try hourAngle(destination.latitude, decl, dawnDepression)
        let sunsetReference = try hourAngle(reference.latitude, decl, sunsetDepression)
        let sunsetDestination = try hourAngle(destination.latitude, decl, sunsetDepression)
        return PrayerOffsets(
            dawn: Int((noon - 4 * (dawnDestination - dawnReference)).rounded()),
            noon: Int(noon.rounded()),
            sunset: Int((noon + 4 * (sunsetDestination - sunsetReference)).rounded())
        )
    }

    private func hourAngle(_ latitude: Double, _ declination: Double,
                           _ depression: Double) throws -> Double {
        let radians = Double.pi / 180
        let phi = latitude * radians
        let altitude = -depression * radians
        let ratio = (sin(altitude) - sin(phi) * sin(declination)) / (cos(phi) * cos(declination))
        guard ratio.isFinite, (-1...1).contains(ratio) else {
            throw PrayerCalculationError.sunDoesNotCrossAltitude
        }
        return acos(ratio) / radians
    }
}
