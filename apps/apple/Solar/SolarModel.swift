import Foundation
import Observation

/// Fetches from the Mac's pvs-serve and keeps the latest results for the views.
@MainActor @Observable
final class SolarModel {
    /// Base URL of pvs-serve: https://<mac>.<tailnet>.ts.net via Tailscale, or
    /// http://<mac>.local:8080 on the home LAN. Starts as SOLAR_SERVER from
    /// Local.xcconfig; editable in the app. A new key: the old "host" held a bare name.
    var server = UserDefaults.standard.string(forKey: "server")
        ?? Bundle.main.object(forInfoDictionaryKey: "SolarServer") as? String ?? "" {
        didSet { UserDefaults.standard.set(server, forKey: "server") }
    }

    var latest: Latest?
    var today: Day?
    var clock: ClockDay?
    /// Past days' clocks, by YYYY-MM-DD: they never change, so each is fetched once.
    var pastClocks: [String: ClockDay] = [:]
    /// Past days' full rows for the Graph, by YYYY-MM-DD; also fixed once the day is over.
    var pastDays: [String: Day] = [:]
    var error: String?

    /// YYYY-MM-DD in local time; the default ISO 8601 style is GMT, which is tomorrow after 4pm here.
    nonisolated private static let localDay = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()

    nonisolated static func dayKey(_ date: Date) -> String { date.formatted(localDay) }

    /// Today's clock from the minute refresh, earlier days from the cache.
    func clock(on date: Date) -> ClockDay? {
        Calendar.current.isDateInToday(date) ? clock : pastClocks[Self.dayKey(date)]
    }

    /// Today's rows from the minute refresh, earlier days from the cache.
    func day(on date: Date) -> Day? {
        Calendar.current.isDateInToday(date) ? today : pastDays[Self.dayKey(date)]
    }

    /// One past day for the Day view: its clock and rows, each fetched once.
    func loadDay(_ date: Date) async {
        guard !Calendar.current.isDateInToday(date) else { return }
        await loadPast([date])
        let key = Self.dayKey(date)
        guard pastDays[key] == nil else { return }
        do {
            pastDays[key] = try await fetch("day/" + key)
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Fetch the past days not cached yet, one at a time to stay gentle on the Mac.
    func loadPast(_ dates: [Date]) async {
        for date in dates where !Calendar.current.isDateInToday(date) && pastClocks[Self.dayKey(date)] == nil {
            do {
                pastClocks[Self.dayKey(date)] = try await fetch("clock/" + Self.dayKey(date))
            } catch {
                self.error = error.localizedDescription
                return
            }
        }
    }

    private let decoder = SolarModel.makeDecoder()

    /// Decoder for pvs-serve JSON; static so tests decode exactly as the app does.
    nonisolated static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601   // server sends local time with offset, no fractions
        return d
    }

    /// Refresh now and then every minute, matching the logger's poll rate.
    func run() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(60))
        }
    }

    func refresh() async {
        do {
            let date = Self.dayKey(.now)
            latest = try await fetch("latest")
            today = try await fetch("day/" + date)
            clock = try await fetch("clock/" + date)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func fetch<T: Decodable>(_ path: String) async throws -> T {
        // appending(path:) adds the slash itself, so a trailing slash on the base is harmless.
        guard let base = URL(string: server) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: base.appending(path: "api/" + path))
        return try decoder.decode(T.self, from: data)
    }
}
