import Foundation

/// Totals over the days of a Week or Month view that have logged data.
struct WeekSummary {
    let days: [(date: Date, clock: ClockDay)]

    init(_ days: [(date: Date, clock: ClockDay?)]) {
        self.days = days.compactMap { day in day.clock.flatMap { $0.hasData ? (day.date, $0) : nil } }
    }

    var producedKwh: Double { days.map(\.clock.totals.producedKwh).reduce(0, +) }
    var usedKwh: Double { days.map(\.clock.totals.usedKwh).reduce(0, +) }
    /// Imported less exported, as the meter counts them: negative means a net export.
    var netFromGridKwh: Double { days.map { $0.clock.totals.fromGridKwh - $0.clock.totals.toGridKwh }.reduce(0, +) }

    /// Direct solar over all usage, so a heavy-use day counts for more than a light one:
    /// each day's direct solar is its self-use share of its own usage.
    var selfUsePct: Double? {
        let rated = days.map(\.clock.totals).filter { $0.selfUsePct != nil }
        let used = rated.map(\.usedKwh).reduce(0, +)
        guard used > 0 else { return nil }
        return rated.map { $0.selfUsePct! / 100 * $0.usedKwh }.reduce(0, +) / used * 100
    }

    /// The day that produced most.
    var best: (date: Date, clock: ClockDay)? { days.max { $0.clock.totals.producedKwh < $1.clock.totals.producedKwh } }
}
