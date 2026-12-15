import Foundation

/// The days a Week or Month view covers, as local midnights.
enum Period {
    /// Seven days ending with `today`, oldest first.
    static func week(endingOn today: Date, calendar: Calendar = .current) -> [Date] {
        let end = calendar.startOfDay(for: today)
        return (0..<7).reversed().map { calendar.date(byAdding: .day, value: -$0, to: end)! }
    }

    /// "December 8 – 14" in US English: the interval style puts day and month in the
    /// locale's order and names the month once when both ends share it.
    static func title(_ days: [Date], locale: Locale = .current) -> String {
        guard let first = days.first, let last = days.last else { return "" }
        return (first..<last).formatted(.interval.day().month(.wide).locale(locale))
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
