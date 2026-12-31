import XCTest
@testable import NamozVaqtiKit

final class PrayerOffsetsTests: XCTestCase {
    let calculator = try! OffsetCalculator()
    let reference = try! Coordinate(latitude: 41.31, longitude: 69.28)

    func testIdentityEveryDayOfLeapYear() throws {
        for month in 1...12 {
            for day in 1...31 {
                guard let date = try? GregorianDay(year: 2028, month: month, day: day) else { continue }
                XCTAssertEqual(try calculator.offsets(on: date, reference: reference, destination: reference),
                               PrayerOffsets(dawn: 0, noon: 0, sunset: 0))
            }
        }
    }
    func testLongitudeOnlyAndSign() throws {
        let date = try GregorianDay(year: 2027, month: 6, day: 21)
        let east = try Coordinate(latitude: reference.latitude, longitude: reference.longitude + 3)
        let west = try Coordinate(latitude: reference.latitude, longitude: reference.longitude - 3)
        XCTAssertEqual(try calculator.offsets(on: date, reference: reference, destination: east),
                       PrayerOffsets(dawn: -12, noon: -12, sunset: -12))
        XCTAssertEqual(try calculator.offsets(on: date, reference: reference, destination: west),
                       PrayerOffsets(dawn: 12, noon: 12, sunset: 12))
    }
    func testLegacyMappingWithExample() throws {
        let base = try PrayerTimes(fajr: 360, sunrise: 470, dhuhr: 750, asr: 930, maghrib: 1030, isha: 1120)
        let result = try base.applying(.init(dawn: -9, noon: -12, sunset: -13))
        XCTAssertEqual(result, try PrayerTimes(fajr: 351, sunrise: 461, dhuhr: 738, asr: 917, maghrib: 1017, isha: 1107))
    }
    func testSeasonalVariationAndReverse() throws {
        let north = try Coordinate(latitude: 43, longitude: 69.28)
        let summer = try GregorianDay(year: 2027, month: 6, day: 21)
        let winter = try GregorianDay(year: 2027, month: 12, day: 21)
        let s = try calculator.offsets(on: summer, reference: reference, destination: north)
        let w = try calculator.offsets(on: winter, reference: reference, destination: north)
        XCTAssertLessThan(s.dawn, 0); XCTAssertGreaterThan(s.sunset, 0)
        XCTAssertGreaterThan(w.dawn, 0); XCTAssertLessThan(w.sunset, 0)
        let inverse = try calculator.offsets(on: summer, reference: north, destination: reference)
        XCTAssertEqual(inverse, .init(dawn: -s.dawn, noon: -s.noon, sunset: -s.sunset))
    }
    func testInvalidInputs() throws {
        XCTAssertThrowsError(try GregorianDay(year: 2027, month: 2, day: 29))
        XCTAssertNoThrow(try GregorianDay(year: 2028, month: 2, day: 29))
        XCTAssertThrowsError(try Coordinate(latitude: .nan, longitude: 1))
        XCTAssertThrowsError(try OffsetCalculator(dawnDepression: 90))
        let date = try GregorianDay(year: 2027, month: 6, day: 21)
        XCTAssertThrowsError(try calculator.offsets(on: date, reference: reference,
                                                   destination: Coordinate(latitude: 85, longitude: 69)))
        let base = try PrayerTimes(fajr: 360, sunrise: 470, dhuhr: 750, asr: 930, maghrib: 1030, isha: 1120)
        XCTAssertThrowsError(try base.applying(.init(dawn: Int.max, noon: 0, sunset: 0)))
        XCTAssertThrowsError(try base.applying(.init(dawn: -400, noon: 0, sunset: 0)))
    }
}
