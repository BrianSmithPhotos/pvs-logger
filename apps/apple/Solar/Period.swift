import Foundation

/// The days a Week or Month view covers, as local midnights.
enum Period {
    /// Seven days ending with `today`, oldest first.
    static func week(endingOn today: Date, calendar: Calendar = .home) -> [Date] {
        let end = calendar.startOfDay(for: today)
        return (0..<7).reversed().map { calendar.date(byAdding: .day, value: -$0, to: end)! }
    }

    /// The Day view's date moved by `days`: nil means today, so a view left open
    /// overnight follows the clock. Stepping onto or past today gives nil.
    static func step(_ day: Date?, by days: Int, today: Date, calendar: Calendar = .home) -> Date? {
        let start = calendar.startOfDay(for: day ?? today)
        let moved = calendar.date(byAdding: .day, value: days, to: start)!
        return moved < calendar.startOfDay(for: today) ? moved : nil
    }

    /// Days to step for a finished swipe: right is back a day, left is forward.
    /// It must be long and mostly sideways, so a vertical scroll never changes the day.
    static func swipeDays(_ translation: CGSize) -> Int {
        guard abs(translation.width) > 80, abs(translation.width) > 2 * abs(translation.height) else { return 0 }
        return translation.width > 0 ? -1 : 1
    }

    /// Every day of the month containing `day`, led by nil blanks so the 1st falls
    /// under its weekday in a grid whose first column is the calendar's first weekday.
    static func monthGrid(containing day: Date, calendar: Calendar = .home) -> [Date?] {
        let first = calendar.dateInterval(of: .month, for: day)!.start
        let count = calendar.range(of: .day, in: .month, for: first)!.count
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let days = (0..<count).map { calendar.date(byAdding: .day, value: $0, to: first)! }
        return Array(repeating: nil, count: blanks) + days
    }

    /// Weekday headings for that grid: "Sun", "Mon", ... from the calendar's first weekday.
    static func weekdayHeadings(calendar: Calendar = .home) -> [String] {
        let names = calendar.shortWeekdaySymbols
        return (0..<7).map { names[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    /// "December 8 – 14" in US English: the interval style puts day and month in the
    /// locale's order and names the month once when both ends share it.
    static func title(_ days: [Date], locale: Locale = .current) -> String {
        guard let first = days.first, let last = days.last else { return "" }
        return (first..<last).formatted(Date.IntervalFormatStyle(timeZone: .home).day().month(.wide).locale(locale))
    }

    /// An SF Symbol for the day's cloud cover.
    static func weatherSymbol(cloudPct: Double?) -> String {
        switch PanelText.conditions(cloudPct: cloudPct, precipMm: nil) {
        case "Clear": "sun.max"
        case "Partly cloudy": "cloud.sun"
        case "Cloudy": "cloud"
        default: "questionmark"
        }
    }
}
