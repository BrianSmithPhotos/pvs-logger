import Foundation

/// The house's time zone. The server's bars and weather are by the hour at the house, so
/// every time in the app uses this, not the device's zone, which changes when travelling.
extension TimeZone {
    static let home = TimeZone(identifier: "America/Los_Angeles")!
}

extension Calendar {
    /// The user's calendar (language, first weekday) on the house's time.
    static var home: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = .home
        return calendar
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Like `.dateTime`, on the house's time: `.home.weekday().day()`.
    static var home: Date.FormatStyle { Date.FormatStyle(timeZone: .home) }
    /// "1:19 PM" on the house's time.
    static var homeClock: Date.FormatStyle { Date.FormatStyle(date: .omitted, time: .shortened, timeZone: .home) }
}
