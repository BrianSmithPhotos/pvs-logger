import SwiftUI

@main
struct SolarApp: App {
    @State private var model = SolarModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .task { await model.run() }
                // Text(date, format:) and chart axes take the zone from here, ignoring the format's own.
                .environment(\.timeZone, .home)
                // The design is dark only; the light system appearance made the dark clock look pasted on.
                .preferredColorScheme(.dark)
        }
    }
}
