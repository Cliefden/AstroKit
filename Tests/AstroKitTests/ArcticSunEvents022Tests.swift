import Foundation
import Testing
@testable import AstroKit

// 0.2.2: sunrise, sunset and twilight use the sun's declination and equation
// of time at the event itself, not at solar noon. Reference values are from
// the US Naval Observatory (aa.usno.navy.mil/api/rstt/oneday, upper limb with
// 34′ refraction, rounded to the minute), fetched 2026-12-22; most are the rows
// of Otta's docs/LEGAL_HOURS_CHECK.md that 0.2.1 got wrong by 2–6 minutes.
// Before 0.2.2 the midnight-sun weeks were off by up to 5.7 min (and by up to
// 26 min on the day next to a polar period).

struct ArcticPlace: Sendable, CustomStringConvertible {
    let name: String
    let lat: Double
    let lon: Double
    let tz: TimeZone
    var description: String { name }
}

private let kiruna = ArcticPlace(name: "Kiruna", lat: 67.8558, lon: 20.2253, tz: TimeZone(identifier: "Europe/Stockholm")!)
private let tromso = ArcticPlace(name: "Tromsø", lat: 69.6496, lon: 18.9560, tz: TimeZone(identifier: "Europe/Oslo")!)
private let rovaniemi = ArcticPlace(name: "Rovaniemi", lat: 66.5039, lon: 25.7294, tz: TimeZone(identifier: "Europe/Helsinki")!)
private let longyearbyen = ArcticPlace(name: "Longyearbyen", lat: 78.2232, lon: 15.6267, tz: TimeZone(identifier: "Arctic/Longyearbyen")!)

/// Local wall-clock time on `date` (yyyy-MM-dd) at `place`; "24:18" is 00:18
/// the next day (USNO lists a sunset after midnight under the next date).
private func local(_ place: ArcticPlace, _ date: String, _ hm: String) -> Date {
    let d = date.split(separator: "-").map { Int($0)! }
    let t = hm.split(separator: ":").map { Int($0)! }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = place.tz
    let day = cal.date(from: DateComponents(year: d[0], month: d[1], day: d[2]))!
    return cal.date(byAdding: .minute, value: t[0] * 60 + t[1], to: day)!
}

private func noon(_ place: ArcticPlace, _ date: String) -> Date { local(place, date, "12:00") }

private func minutes(_ a: Date, _ b: Date) -> Double { a.timeIntervalSince(b) / 60 }

@Suite("SolarCalculator — event-time elements near the midnight sun (0.2.2)")
struct ArcticSunEventTests {

    /// Days with a normal sunrise and sunset, 1–3 weeks either side of the
    /// midnight sun. 0.2.1 error vs USNO in the comment (rise / set, minutes).
    static let usno: [(ArcticPlace, String, String, String)] = [
        (kiruna, "2026-05-15", "02:30", "22:46"),    // −2.7 / −2.4
        (kiruna, "2026-05-20", "02:01", "23:17"),    // −3.5 / −3.2
        (kiruna, "2026-05-25", "01:22", "24:01"),    // −5.2 / −5.7
        (kiruna, "2026-07-18", "01:22", "23:58"),    // +5.2 / +5.6
        (kiruna, "2026-07-20", "01:42", "23:41"),    // +4.0 / +4.0
        (kiruna, "2026-07-25", "02:18", "23:08"),    // +2.4 / +2.9
        (kiruna, "2026-07-30", "02:46", "22:41"),    // +2.2 / +1.9
        (tromso, "2026-05-05", "02:58", "22:29"),    // −2.8 / −2.4
        (tromso, "2026-05-10", "02:25", "23:02"),    // −3.0 / −2.8
        (tromso, "2026-05-15", "01:43", "23:48"),    // −4.9 / −5.0
        (tromso, "2026-07-27", "01:29", "23:59"),    // +7.1 / +6.4
        (tromso, "2026-07-30", "02:04", "23:29"),    // +4.2 / +4.0
        (tromso, "2026-08-05", "02:49", "22:46"),    // +2.7 / +2.7
        (rovaniemi, "2026-06-01", "02:12", "24:24"), // −3.4 / −2.7
        (rovaniemi, "2026-07-15", "02:38", "24:04"), // +1.8 / +2.4
    ]

    @Test(arguments: usno)
    func sunriseAndSunsetWithinOneMinuteOfUSNO(_ place: ArcticPlace, _ date: String, _ rise: String, _ set: String) throws {
        let times = try #require(SolarCalculator.sunTimes(date: noon(place, date), latitude: place.lat, longitude: place.lon, timeZone: place.tz))
        #expect(abs(minutes(times.sunrise, local(place, date, rise))) <= 1, "\(place) \(date) sunrise")
        #expect(abs(minutes(times.sunset, local(place, date, set))) <= 1, "\(place) \(date) sunset")
        #expect(SolarCalculator.polarState(date: noon(place, date), latitude: place.lat, longitude: place.lon, timeZone: place.tz) == nil)
    }

    /// The day right next to a polar period, where the sun grazes the horizon
    /// around local midnight. 2-minute tolerance. 0.2.1 was off by 7–16 min.
    static let boundary: [(ArcticPlace, String, String, String)] = [
        (kiruna, "2026-05-26", "01:11", "24:18"),    // −7.6 / −9.1
        (kiruna, "2026-07-17", "01:06", "24:09"),    // +8.2 / +7.3
        (tromso, "2026-05-17", "01:18", "24:28"),    // −10.2 / −14.6
        (tromso, "2026-07-26", "01:06", "24:13"),    // +13.0 / +9.5
    ]

    @Test(arguments: boundary)
    func sunriseAndSunsetNextToMidnightSun(_ place: ArcticPlace, _ date: String, _ rise: String, _ set: String) throws {
        let times = try #require(SolarCalculator.sunTimes(date: noon(place, date), latitude: place.lat, longitude: place.lon, timeZone: place.tz))
        #expect(abs(minutes(times.sunrise, local(place, date, rise))) <= 2, "\(place) \(date) sunrise")
        #expect(abs(minutes(times.sunset, local(place, date, set))) <= 2, "\(place) \(date) sunset")
    }

    /// Kiruna 2026-05-27, the first midnight-sun day: USNO has the sun rise at
    /// 00:54 (after the previous evening's sunset at 00:18) and not set again.
    /// 0.2.1 dropped the sunrise and treated the whole day as polar day.
    @Test func firstMidnightSunDayKeepsItsSunrise() throws {
        let date = noon(kiruna, "2026-05-27")
        let rise = try #require(SolarCalculator.eventTime(date: date, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: true, timeZone: kiruna.tz))
        #expect(abs(minutes(rise, local(kiruna, "2026-05-27", "00:54"))) <= 2)
        #expect(SolarCalculator.eventTime(date: date, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: false, timeZone: kiruna.tz) == nil)

        // No sunrise–sunset pair, so the day is classified by the noon sun.
        #expect(SolarCalculator.sunTimes(date: date, latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz) == nil)
        #expect(SolarCalculator.polarState(date: date, latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz) == .polarDay)
        #expect(SolarCalculator.polarCondition(date: date, latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz) == .midnightSun)

        // Otta's legal-hours clamp: the real sunrise, and noon + 12 h for the
        // sunset that does not happen.
        let clampedRise = SolarCalculator.eventTimeClampingPolar(date: date, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: true, timeZone: kiruna.tz)
        #expect(clampedRise == rise)
        let clampedSet = SolarCalculator.eventTimeClampingPolar(date: date, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: false, timeZone: kiruna.tz)
        let previousNoon = try #require(SolarCalculator.sunTimes(date: noon(kiruna, "2026-05-26"), latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz)).solarNoon
        #expect(abs(minutes(clampedSet, previousNoon.addingTimeInterval(36 * 3600))) < 1)

        // Reported individually by twilightBoundaries and upcomingSunEvents.
        let twilight = try #require(SolarCalculator.twilightBoundaries(date: date, latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz))
        #expect(twilight.sunrise == rise)
        #expect(twilight.sunset == nil)

        let evening = local(kiruna, "2026-05-26", "22:00")
        let events = SolarCalculator.upcomingSunEvents(after: evening, until: local(kiruna, "2026-05-28", "23:00"),
                                                       latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz)
        #expect(events.map(\.kind) == [.sunset, .sunrise])
        #expect(abs(minutes(try #require(events.first).time, local(kiruna, "2026-05-26", "24:18"))) <= 2)
        #expect(events.last?.time == rise)
    }

    /// The last midnight-sun day and Longyearbyen's first: the lone crossing
    /// belongs to the day, the day stays polar day.
    @Test func loneCrossingsOnPolarDayBoundaries() throws {
        // Kiruna 2026-07-16: up all calendar day, first sunset 00:25 on the 17th.
        let k = noon(kiruna, "2026-07-16")
        #expect(SolarCalculator.polarState(date: k, latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz) == .polarDay)
        #expect(SolarCalculator.eventTime(date: k, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: true, timeZone: kiruna.tz) == nil)
        let kSet = try #require(SolarCalculator.eventTime(date: k, latitude: kiruna.lat, longitude: kiruna.lon, zenith: 90.833, isSunrise: false, timeZone: kiruna.tz))
        #expect(abs(minutes(kSet, local(kiruna, "2026-07-16", "24:25"))) <= 2)

        // Rovaniemi 2026-07-06: up all calendar day, sets 01:05 on the 7th.
        // (0.2.1: a normal day, sunset 14 min late.)
        let r = noon(rovaniemi, "2026-07-06")
        #expect(SolarCalculator.polarState(date: r, latitude: rovaniemi.lat, longitude: rovaniemi.lon, timeZone: rovaniemi.tz) == .polarDay)
        let rSet = try #require(SolarCalculator.eventTime(date: r, latitude: rovaniemi.lat, longitude: rovaniemi.lon, zenith: 90.833, isSunrise: false, timeZone: rovaniemi.tz))
        #expect(abs(minutes(rSet, local(rovaniemi, "2026-07-06", "25:05"))) <= 2)

        // Longyearbyen 2026-04-18: rises 01:39 and does not set again.
        // (0.2.1: a normal day, sunrise 26 min early.)
        let l = noon(longyearbyen, "2026-04-18")
        #expect(SolarCalculator.polarState(date: l, latitude: longyearbyen.lat, longitude: longyearbyen.lon, timeZone: longyearbyen.tz) == .polarDay)
        let lRise = try #require(SolarCalculator.eventTime(date: l, latitude: longyearbyen.lat, longitude: longyearbyen.lon, zenith: 90.833, isSunrise: true, timeZone: longyearbyen.tz))
        #expect(abs(minutes(lRise, local(longyearbyen, "2026-04-18", "01:39"))) <= 2)
    }

    /// Civil twilight close to local midnight. 0.2.1: −5.0/−4.5 and +6.1/+5.9 min.
    @Test(arguments: [("2026-05-01", "01:52", "23:30"), ("2026-08-10", "01:36", "23:41")])
    func civilTwilightWithinOneMinuteOfUSNO(_ date: String, _ dawn: String, _ dusk: String) throws {
        let twilight = try #require(SolarCalculator.twilightTimes(date: noon(kiruna, date), latitude: kiruna.lat, longitude: kiruna.lon, timeZone: kiruna.tz))
        #expect(abs(minutes(try #require(twilight.civilDawn), local(kiruna, date, dawn))) <= 1)
        #expect(abs(minutes(try #require(twilight.civilDusk), local(kiruna, date, dusk))) <= 1)
    }

    /// Mid-latitude results barely move (USNO rows from the same check).
    @Test func midLatitudeStaysWithinOneMinute() throws {
        let stockholm = ArcticPlace(name: "Stockholm", lat: 59.3293, lon: 18.0686, tz: TimeZone(identifier: "Europe/Stockholm")!)
        let london = ArcticPlace(name: "London", lat: 51.5074, lon: -0.1278, tz: TimeZone(identifier: "Europe/London")!)
        for (place, date, rise, set) in [(stockholm, "2026-03-20", "05:50", "18:02"), (stockholm, "2026-06-21", "03:31", "22:08"),
                                         (stockholm, "2026-12-21", "08:43", "14:48"), (london, "2026-02-24", "06:56", "17:32")] {
            let times = try #require(SolarCalculator.sunTimes(date: noon(place, date), latitude: place.lat, longitude: place.lon, timeZone: place.tz))
            #expect(abs(minutes(times.sunrise, local(place, date, rise))) <= 1, "\(place) \(date)")
            #expect(abs(minutes(times.sunset, local(place, date, set))) <= 1, "\(place) \(date)")
        }
    }

    /// Every day of 2026 above the Arctic Circle: polar state agrees with
    /// sunTimes, events sit on the right side of solar noon, and consecutive
    /// days' crossings alternate without gaps or duplicates.
    @Test(arguments: [kiruna, tromso, longyearbyen])
    func polarClassificationAgreesWithCrossingsAllYear(_ place: ArcticPlace) throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = place.tz
        var day = noon(place, "2026-01-01")
        var crossings: [SolarCalculator.SunEvent] = []
        for _ in 0..<365 {
            let state = SolarCalculator.polarState(date: day, latitude: place.lat, longitude: place.lon, timeZone: place.tz)
            let times = SolarCalculator.sunTimes(date: day, latitude: place.lat, longitude: place.lon, timeZone: place.tz)
            #expect((state == nil) == (times != nil), "\(place) \(day)")
            if let times {
                #expect(times.sunrise < times.solarNoon && times.solarNoon < times.sunset, "\(place) \(day)")
            }
            for kind in SolarCalculator.SunEvent.Kind.allCases {
                if let t = SolarCalculator.eventTime(date: day, latitude: place.lat, longitude: place.lon, zenith: 90.833,
                                                     isSunrise: kind == .sunrise, timeZone: place.tz) {
                    crossings.append(.init(kind: kind, time: t))
                }
            }
            day = cal.date(byAdding: .day, value: 1, to: day)!
        }
        #expect(zip(crossings, crossings.dropFirst()).allSatisfy { $0.time < $1.time && $0.kind != $1.kind })
    }
}
