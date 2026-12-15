import Foundation
import Testing
@testable import Solar

struct WeekSummaryTests {
    /// A clock with only the totals that matter here; one logged usage bin marks it as having data.
    static func day(produced: Double, used: Double, selfUse: Double?, logged: Bool = true) -> ClockDay {
        ClockDay(date: "2026-12-14", usageKw: [logged ? 0.5 : nil], solarKw: [:],
                 totals: ClockTotals(producedKwh: produced, faceKwh: [:], usedKwh: used,
                                     fromGridKwh: 7.8, toGridKwh: 3.5, selfUsePct: selfUse),
                 weather: [], sun: ClockDayTests().day.sun, forecast: nil)
    }

    let d1 = Date(timeIntervalSince1970: 0), d2 = Date(timeIntervalSince1970: 86_400), d3 = Date(timeIntervalSince1970: 172_800)

    /// 50% of 10 kWh and 20% of 30 kWh: 11 of 40 kWh direct, 27.5%; not the 35% mean of the two.
    @Test func selfUseWeightsByUsage() throws {
        let summary = WeekSummary([(d1, Self.day(produced: 6, used: 10, selfUse: 50)),
                                   (d2, Self.day(produced: 3, used: 30, selfUse: 20))])
        #expect(summary.producedKwh == 9 && summary.usedKwh == 40)
        #expect(abs(try #require(summary.selfUsePct) - 27.5) < 1e-9)
        #expect(summary.best?.date == d1)
    }

    @Test func skipsMissingAndEmptyDays() {
        let summary = WeekSummary([(d1, nil), (d2, Self.day(produced: 9, used: 9, selfUse: nil, logged: false)),
                                   (d3, Self.day(produced: 2, used: 8, selfUse: 25))])
        #expect(summary.days.count == 1 && summary.producedKwh == 2)
        #expect(summary.selfUsePct == 25)
    }

    /// 7.8 in and 3.5 out on each of two days: 8.6 kWh net from the grid.
    @Test func netFromGridSubtractsExports() {
        let summary = WeekSummary([(d1, Self.day(produced: 1, used: 1, selfUse: nil)),
                                   (d2, Self.day(produced: 1, used: 1, selfUse: nil))])
        #expect(abs(summary.netFromGridKwh - 8.6) < 1e-9)
    }

    @Test func noDaysMeansNoSelfUse() {
        #expect(WeekSummary([]).selfUsePct == nil && WeekSummary([]).best == nil)
    }
}
