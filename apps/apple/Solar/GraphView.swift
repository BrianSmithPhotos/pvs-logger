import SwiftUI

/// The Day Graph: power and roof-face charts sharing one zoom and scroll window.
/// Opens at 6 am to now; pinch or the buttons zoom, dragging or a sideways
/// trackpad swipe scrolls, and both charts follow.
struct GraphView: View {
    let day: Day

    @State private var window: GraphWindow
    @State private var pinchStart: GraphWindow?   // the window when a pinch began

    init(day: Day) {
        self.day = day
        _window = State(initialValue: .opening(day: ChartAxes.day(of: day.sun.noon), now: .now))
    }

    private var domain: ClosedRange<Date> { ChartAxes.day(of: day.sun.noon) }

    /// Reads the live window, not a copy: the Mac wheel handler keeps this binding from
    /// the chart's first appearance, so a copy would zoom from the opening window every time.
    private var clampedWindow: Binding<GraphWindow> {
        Binding { window } set: { window = $0.clamped(to: domain) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            controls
            VStack(alignment: .leading, spacing: 8) {
                PowerChart(rows: day.system, domain: domain, window: clampedWindow)
                // Proven on 2026-12-11: the grid meter posts a reading every 5 min, about 5 min late.
                Text("Grid totals come from the meter and can lag up to 10 minutes.")
                    .font(.inter(.caption2)).foregroundStyle(Palette.muted)
            }
            .card()
            FaceStackChart(points: day.faceTotals, domain: domain, window: clampedWindow).card()
            FaceChart(points: day.faceCurves, panelCounts: day.panelCounts, domain: domain, window: clampedWindow).card()
        }
        .onAppear { window = .opening(day: domain, now: .now) }
        .simultaneousGesture(pinch)
    }

    private var controls: some View {
        HStack {
            // A past day opens full and has no "now" to zoom to.
            if domain.contains(.now) {
                Button("6 AM to now") { window = .opening(day: domain, now: .now) }
            }
            Button("Full day") { window = .full(day: domain) }
            Spacer()
            Button("Zoom out", systemImage: "minus.magnifyingglass") { zoom(by: 0.5) }
                .disabled(window.isFull)
            Button("Zoom in", systemImage: "plus.magnifyingglass") { zoom(by: 2) }
                .disabled(window.length <= GraphWindow.shortest)
        }
        .buttonStyle(.glass)
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStart == nil { pinchStart = window }
                window = pinchStart!.zoomed(by: value.magnification, within: domain)
            }
            .onEnded { _ in pinchStart = nil }
    }

    private func zoom(by factor: Double) {
        window = window.zoomed(by: factor, within: domain)
    }
}
