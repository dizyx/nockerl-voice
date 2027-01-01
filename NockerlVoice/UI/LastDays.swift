import Foundation
import NockerlDesign

/// How often somebody has dictated on each of the last 30 days, for the mountains of the first page.
enum LastDays {
    static let count = 30

    /// One value for each day, the oldest first. The last one is today, and a day without a dictation is a zero.
    /// - Parameter dates: when each dictation was, in any order. What is older doesn't count.
    static func peaks(of dates: [Date], now: Date, calendar: Calendar = .current) -> [NockerlPeak] {
        let perDay = dates.reduce(into: [:]) { $0[calendar.startOfDay(for: $1), default: 0] += 1 }
        let today = calendar.startOfDay(for: now)
        let name = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        return (0..<count).reversed().map { back in
            // Asked for its start once more. In some countries, the day on which the clocks change
            // begins at one o'clock, and counted back from there no other day would be found.
            let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -back, to: today) ?? today)
            return NockerlPeak(
                id: day.ISO8601Format(),
                label: back == 0 ? "Today" : day.formatted(name),
                value: Double(perDay[day] ?? 0)
            )
        }
    }
}
