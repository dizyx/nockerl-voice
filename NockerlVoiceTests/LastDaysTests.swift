import NockerlDesign
import XCTest

final class LastDaysTests: XCTestCase {
    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func at(_ day: String, _ time: String, in calendar: Calendar) -> Date {
        let form = DateFormatter()
        form.locale = Locale(identifier: "en_US_POSIX")
        form.timeZone = calendar.timeZone
        form.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return form.date(from: "\(day) \(time)")!
    }

    func testEveryDictationIsOnItsOwnDay() {
        let vienna = calendar("Europe/Vienna")
        let dates = [
            at("2026-12-31", "00:00:00", in: vienna), at("2026-12-31", "09:30:00", in: vienna),
            at("2026-12-30", "23:59:59", in: vienna),
            at("2026-12-02", "00:00:00", in: vienna),       // the first of the 30 days
            at("2026-12-01", "23:59:59", in: vienna),       // one second too old
        ]
        let days = LastDays.peaks(of: dates.shuffled(), now: at("2026-12-31", "10:00:00", in: vienna), calendar: vienna)

        XCTAssertEqual(days.count, 30)
        XCTAssertEqual(days.map(\.value), [1] + Array(repeating: 0, count: 27) + [1, 2])
        XCTAssertEqual(days.last?.label, "Today")
        XCTAssertEqual(Set(days.map(\.id)).count, 30, "two days have the same id")
        XCTAssertFalse(days.dropLast().contains { $0.label == "Today" })
    }

    /// Whoever dictates across the change of the clocks loses no day, and none is there twice.
    func testTheClocksChange() {
        for (zone, change) in [("Europe/Vienna", "2026-03-29"), ("Europe/Vienna", "2026-10-25"),
                               ("America/Los_Angeles", "2026-03-08"), ("America/Los_Angeles", "2026-11-01"),
                               ("Africa/Cairo", "2026-04-24"), ("Africa/Cairo", "2026-10-30")] {
            let calendar = calendar(zone)
            let noon = at(change, "12:00:00", in: calendar)
            let everyDay = (0..<30).map { calendar.date(byAdding: .day, value: -$0, to: noon)! }
            for today in 0...3 {
                let now = calendar.date(byAdding: .day, value: today, to: noon)!
                let days = LastDays.peaks(of: everyDay, now: now, calendar: calendar)
                XCTAssertEqual(days.map(\.value), Array(repeating: 1, count: 30 - today) + Array(repeating: 0, count: today),
                               "\(zone), \(today) days after \(change)")
                XCTAssertEqual(Set(days.map(\.id)).count, 30, "\(zone), \(today) days after \(change)")
            }
        }
    }
}
