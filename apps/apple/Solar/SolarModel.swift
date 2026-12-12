import Foundation
import Observation

/// Fetches from the Mac's pvs-serve and keeps the latest results for the views.
@MainActor @Observable
final class SolarModel {
    /// The Mac running pvs-serve. Starts as SOLAR_HOST from Local.xcconfig and is
    /// editable in the app, because Bonjour can rename the Mac on a name clash.
    var host = UserDefaults.standard.string(forKey: "host")
        ?? Bundle.main.object(forInfoDictionaryKey: "SolarHost") as? String ?? "" {
        didSet { UserDefaults.standard.set(host, forKey: "host") }
    }

    var latest: Latest?
    var today: Day?
    var error: String?

    /// YYYY-MM-DD in local time; the default ISO 8601 style is GMT, which is tomorrow after 4pm here.
    private static let localDay = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601   // server sends local time with offset, no fractions
        return d
    }()

    /// Refresh now and then every minute, matching the logger's poll rate.
    func run() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(60))
        }
    }

    func refresh() async {
        do {
            latest = try await fetch("latest")
            today = try await fetch("day/" + Date.now.formatted(Self.localDay))
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func fetch<T: Decodable>(_ path: String) async throws -> T {
        guard let server = URL(string: "http://\(host):8080/api/") else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: server.appending(path: path))
        return try decoder.decode(T.self, from: data)
    }
}
