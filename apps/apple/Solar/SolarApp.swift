import SwiftUI

@main
struct SolarApp: App {
    @State private var model = SolarModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .task { await model.run() }
        }
    }
}
