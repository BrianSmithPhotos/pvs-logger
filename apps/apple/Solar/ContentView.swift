import Charts
import SwiftUI

struct ContentView: View {
    enum Tab: String, CaseIterable { case day = "Day", week = "Week", month = "Month" }
    enum DayView: String, CaseIterable { case clock = "Clock", graph = "Graph" }

    let model: SolarModel
    @State private var editingServer = false
    @AppStorage("tab") private var tab = Tab.day
    @AppStorage("dayView") private var dayView = DayView.clock
    /// The past day the Day view shows; nil is today (see Period.step).
    @State private var pastDay: Date?
    private var shownDay: Date { pastDay ?? .now }

    var body: some View {
        NavigationStack {
            dashboard
                // No title, so don't keep the empty large-title band under the toolbar (about 60 pt on iPad).
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    // In the toolbar, not the panel, so they stay put when Graph hides the panel.
                    ToolbarItem(placement: .principal) {
                        Picker("Period", selection: pickedTab) {
                            ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                        // Natural width: on iPad the centre slot otherwise stretches across the bar
                        // and squeezes the Clock / Graph switch down to "C G".
                        .fixedSize()
                    }
                    if tab == .day {
                        ToolbarItemGroup {
                            Button("Previous day", systemImage: "chevron.left") { step(-1) }
                            Button("Next day", systemImage: "chevron.right") { step(1) }
                                .disabled(pastDay == nil)
                        }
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
                .task(id: pastDay) { if let pastDay { await model.loadDay(pastDay) } }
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
                        TimelineView(.everyMinute) { WeekView(model: model, now: $0.date, open: open) }
                    }
                    if tab == .month {
                        TimelineView(.everyMinute) { MonthView(model: model, now: $0.date, size: geo.size, open: open) }
                    }
                    if tab == .day, dayView == .clock, let clock = model.clock(on: shownDay) {
                        let landscape = geo.size.width > geo.size.height
                        let layout = landscape
                            ? AnyLayout(HStackLayout(alignment: .top, spacing: 24))
                            : AnyLayout(VStackLayout(spacing: 24))
                        layout {
                            // Landscape: no taller than the screen (less the page padding), so it fits
                            // without scrolling. Portrait stacks and scrolls, so width alone sets it.
                            clockDisc(clock, maxSide: landscape ? geo.size.height - 32 : 720)
                            // Live weather belongs to today only; a past day shows none yet.
                            DayPanel(clock: clock, weatherNow: pastDay == nil ? model.latest?.weather : nil,
                                     panelCounts: model.today?.panelCounts ?? [:], now: .now)
                                .frame(maxWidth: 460)
                        }
                        .frame(maxWidth: .infinity)
                        #if os(iOS)
                        // Simultaneous, so the page still scrolls; the Mac has the chevrons.
                        .contentShape(.rect)
                        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
                            let days = Period.swipeDays(drag.translation)
                            if days != 0 { step(days) }
                        })
                        #endif
                    }
                    if tab == .day, dayView == .graph, let day = model.day(on: shownDay) {
                        // A new identity per day, so the zoom window opens fresh on each one.
                        GraphView(day: day).id(SolarModel.dayKey(shownDay))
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
            ClockView(day: clock, now: timeline.date, netKw: pastDay == nil ? model.latest?.system?.netP : nil)
        }
        .padding(8)
        .glassEffect(.regular, in: .circle)
        .frame(maxWidth: min(720, maxSide))
    }
}

extension ContentView {
    private func step(_ days: Int) {
        pastDay = Period.step(pastDay, by: days, today: .now)
    }

    /// The tab picker's selection: picking Day always shows today. Tiles set `tab`
    /// directly, so opening a past day is not undone by this.
    private var pickedTab: Binding<Tab> {
        Binding { tab } set: {
            if $0 == .day { pastDay = nil }
            tab = $0
        }
    }

    /// A Week or Month tile's day, in the Day view. Stepping by 0 gives nil for today.
    private func open(_ date: Date) {
        pastDay = Period.step(date, by: 0, today: .now)
        tab = .day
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
