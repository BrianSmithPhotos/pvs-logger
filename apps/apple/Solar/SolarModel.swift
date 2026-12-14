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
    var error: String?

    /// YYYY-MM-DD in local time; the default ISO 8601 style is GMT, which is tomorrow after 4pm here.
    private static let localDay = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()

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
            let date = Date.now.formatted(Self.localDay)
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
