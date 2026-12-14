import Charts
import SwiftUI

struct ContentView: View {
    let model: SolarModel
    @State private var editingServer = false

    var body: some View {
        NavigationStack {
            dashboard
                .toolbar {
                    Button("Server", systemImage: "server.rack") { editingServer = true }
                }
                .sheet(isPresented: $editingServer) { ServerSheet(model: model) }
        }
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error = model.error {
                    Text("\(model.server): \(error)").foregroundStyle(.red)
                }
                if let clock = model.clock {
                    // TimelineView redraws the now hand each minute between fetches.
                    TimelineView(.everyMinute) { timeline in
                        ClockView(day: clock, now: timeline.date, netKw: model.latest?.system?.netP)
                    }
                    .frame(maxWidth: 640)
                    .padding()
                    .background(Palette.base, in: .rect(cornerRadius: 24))
                    .frame(maxWidth: .infinity)
                }
                if let system = model.latest?.system {
                    NowTiles(system: system)
                }
                if let day = model.today {
                    TodayTotals(day: day)
                    PowerChart(rows: day.system)
                    FaceChart(points: day.faceCurves, panelCounts: day.panelCounts)
                    WeatherPanel(weather: model.latest?.weather, sun: day.sun)
                }
            }
            .padding()
        }
    }
}

struct NowTiles: View {
    let system: SystemRow

    var body: some View {
        HStack(spacing: 12) {
            tile("Solar", system.pvP)
            tile("Home", system.siteLoadP)
            tile(system.netP >= 0 ? "From grid" : "To grid", abs(system.netP))
        }
    }

    private func tile(_ title: String, _ kw: Double) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(kw, format: .number.precision(.fractionLength(2))) kW").font(.title.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }
}
