import Charts
import SwiftUI

struct ContentView: View {
    enum Tab: String, CaseIterable { case day = "Day", week = "Week", month = "Month" }
    enum DayView: String, CaseIterable { case clock = "Clock", graph = "Graph" }

    let model: SolarModel
    @State private var editingServer = false
    @AppStorage("tab") private var tab = Tab.day
    @AppStorage("dayView") private var dayView = DayView.clock

    var body: some View {
        NavigationStack {
            dashboard
                // No title, so don't keep the empty large-title band under the toolbar (about 60 pt on iPad).
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    // In the toolbar, not the panel, so they stay put when Graph hides the panel.
                    ToolbarItem(placement: .principal) {
                        Picker("Period", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                        // Natural width: on iPad the centre slot otherwise stretches across the bar
                        // and squeezes the Clock / Graph switch down to "C G".
                        .fixedSize()
                    }
                    if tab == .day {
                        ToolbarItem {
                            Picker("View", selection: $dayView) {
                                ForEach(DayView.allCases, id: \.self) { Text($0.rawValue) }
                            }
                            .pickerStyle(.segmented)
                            .fixedSize()
                        }
                    }
                    ToolbarItem {
                        Button("Server", systemImage: "server.rack") { editingServer = true }
                    }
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
                    if tab == .week {
                        TimelineView(.everyMinute) { WeekView(model: model, now: $0.date) }
                    }
                    if tab == .month {
                        TimelineView(.everyMinute) { MonthView(model: model, now: $0.date, size: geo.size) }
                    }
                    if tab == .day, dayView == .clock, let clock = model.clock {
                        let landscape = geo.size.width > geo.size.height
                        let layout = landscape
                            ? AnyLayout(HStackLayout(alignment: .top, spacing: 24))
                            : AnyLayout(VStackLayout(spacing: 24))
                        layout {
                            // Landscape: no taller than the screen (less the page padding), so it fits
                            // without scrolling. Portrait stacks and scrolls, so width alone sets it.
                            clockDisc(clock, maxSide: landscape ? geo.size.height - 32 : 720)
                            DayPanel(clock: clock, weatherNow: model.latest?.weather,
                                     panelCounts: model.today?.panelCounts ?? [:], now: .now)
                                .frame(maxWidth: 460)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    if tab == .day, dayView == .graph, let day = model.today {
                        GraphView(day: day)
                    }
                }
                .padding()
            }
        }
        .font(.inter(.body))   // the default for any text without its own font
        .background { Backdrop() }
    }

    /// The clock on a round glass disc. TimelineView redraws the now hand each minute between fetches.
    private func clockDisc(_ clock: ClockDay, maxSide: CGFloat) -> some View {
        TimelineView(.everyMinute) { timeline in
            ClockView(day: clock, now: timeline.date, netKw: model.latest?.system?.netP)
        }
        .padding(8)
        .glassEffect(.regular, in: .circle)
        .frame(maxWidth: min(720, maxSide))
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
