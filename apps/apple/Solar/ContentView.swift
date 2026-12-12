import Charts
import SwiftUI

struct ContentView: View {
    let model: SolarModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error = model.error {
                    Text(error).foregroundStyle(.red)
                }
                if let system = model.latest?.system {
                    NowTiles(system: system)
                }
                if let day = model.today {
                    PowerChart(rows: day.system)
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

struct PowerChart: View {
    let rows: [SystemRow]

    var body: some View {
        Chart(rows, id: \.timestamp) { row in
            LineMark(x: .value("Time", row.timestamp), y: .value("kW", row.pvP), series: .value("Series", "Solar"))
                .foregroundStyle(by: .value("Series", "Solar"))
            LineMark(x: .value("Time", row.timestamp), y: .value("kW", row.siteLoadP), series: .value("Series", "Home"))
                .foregroundStyle(by: .value("Series", "Home"))
        }
        .chartYAxisLabel("kW")
        .frame(height: 220)
    }
}
