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
        // Landscape (wider than tall): clock left, panel right. Portrait and phone: stacked.
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let error = model.error {
                        Text("\(model.server): \(error)").foregroundStyle(.red)
                    }
                    if let clock = model.clock {
                        let layout = geo.size.width > geo.size.height
                            ? AnyLayout(HStackLayout(alignment: .top, spacing: 24))
                            : AnyLayout(VStackLayout(spacing: 24))
                        layout {
                            clockDisc(clock)
                            DayPanel(clock: clock, weatherNow: model.latest?.weather,
                                     panelCounts: model.today?.panelCounts ?? [:], now: .now)
                                .frame(maxWidth: 460)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    if let day = model.today {
                        PowerChart(rows: day.system)
                        // Proven on 2026-12-11: the grid meter posts a reading every 5 min, about 5 min late.
                        Text("Grid totals come from the meter and can lag up to 10 minutes.")
                            .font(.caption2).foregroundStyle(Palette.muted)
                        FaceChart(points: day.faceCurves, panelCounts: day.panelCounts)
                    }
                }
                .padding()
            }
        }
        .background { Backdrop() }
    }

    /// The clock on a round glass disc. TimelineView redraws the now hand each minute between fetches.
    private func clockDisc(_ clock: ClockDay) -> some View {
        TimelineView(.everyMinute) { timeline in
            ClockView(day: clock, now: timeline.date, netKw: model.latest?.system?.netP)
        }
        .padding(8)
        .glassEffect(.regular, in: .circle)
        .frame(maxWidth: 720)
    }
}

/// The design background: soft coloured glows over the base colour.
struct Backdrop: View {
    var body: some View {
        ZStack {
            Palette.base
            glow(Palette.faces["South"]!.opacity(0.20), .topLeading)
            glow(Palette.usage.opacity(0.18), .bottomTrailing)
            glow(Palette.faces["West"]!.opacity(0.10), .topTrailing)
        }
        .ignoresSafeArea()
    }

    private func glow(_ color: Color, _ at: UnitPoint) -> some View {
        RadialGradient(colors: [color, .clear], center: at, startRadius: 0, endRadius: 700)
    }
}
