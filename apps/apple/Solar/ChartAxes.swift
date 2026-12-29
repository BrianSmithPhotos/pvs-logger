import Charts
import SwiftUI

/// Shared by the Graph charts so their plot areas line up: the same time range and
/// ticks, and axis labels of a fixed width on both sides (Swift Charts sizes the
/// plot area by whatever its labels need, which differs between charts).
enum ChartAxes {
    static let labelWidth: CGFloat = 56
    static let labelFont = Font.inter(.caption2)
    /// Room between a chart's legend and its plot, so the legend doesn't sit on the top y label.
    static let legendSpacing: CGFloat = 14

    /// Midnight to midnight of the day that contains `date`.
    static func day(of date: Date, calendar: Calendar = .home) -> ClosedRange<Date> {
        let start = calendar.startOfDay(for: date)
        return start...calendar.date(byAdding: .day, value: 1, to: start)!
    }

    /// A 1, 2 or 5 x 10^n step giving at most `maxTicks` intervals up to `max`, as on Android.
    static func step(_ max: Double, maxTicks: Double = 5) -> Double {
        guard max > 0 else { return 1 }
        let raw = max / maxTicks
        let magnitude = pow(10, floor(log10(raw)))
        return [1.0, 2, 5, 10].map { $0 * magnitude }.first { $0 >= raw * (1 - 1e-9) }!
    }

    /// Axis top: `max` rounded up to a whole step, never zero. Swift Charts' automatic
    /// domain is 0...0 when every value is zero, and then it draws no y axis at all.
    static func top(_ max: Double) -> Double {
        let step = step(max)
        return Swift.max((max / step - 1e-9).rounded(.up) * step, step)
    }

    /// Hours between time ticks: fewer ticks the more of the day is shown.
    static func tickHours(for length: TimeInterval) -> Int {
        switch length / 3600 {
        case 12...: 3
        case 6...: 2
        default: 1
        }
    }
}

extension View {
    /// The shared time axis over the whole day, showing and scrolling through `window`.
    /// Scroll position is the window's leading edge, so every chart bound to it scrolls together.
    func dayXAxis(_ domain: ClosedRange<Date>, window: Binding<GraphWindow>) -> some View {
        timeScale(domain, window: window)
            .modifier(MacChartControls(window: window, domain: domain))
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: ChartAxes.tickHours(for: window.wrappedValue.length), calendar: .home)) {
                    AxisGridLine()
                    AxisValueLabel(format: .home.hour()).font(ChartAxes.labelFont)
                }
            }
    }
}

private extension View {
    #if os(macOS)
    /// Mac: the chart shows just the window and MacChartControls moves it. Swift Charts'
    /// own scrolling is not used here: its scroll view keeps a scroll bar over the hour
    /// labels even with .scrollIndicators(.never) (seen on macOS 27.3).
    func timeScale(_ domain: ClosedRange<Date>, window: Binding<GraphWindow>) -> some View {
        let w = window.wrappedValue
        return chartXScale(domain: w.start...w.start.addingTimeInterval(w.length))
            .chartPlotStyle { $0.clipped() }   // marks outside the window would otherwise spill over
    }
    #else
    /// iPad: Swift Charts scrolls the whole day natively, by touch.
    func timeScale(_ domain: ClosedRange<Date>, window: Binding<GraphWindow>) -> some View {
        chartXScale(domain: domain)
            .chartScrollableAxes(.horizontal)
            .chartXVisibleDomain(length: window.wrappedValue.length)
            .chartScrollPosition(x: window.start)
    }
    #endif
}

/// Mac only: click and drag to scroll, and the mouse wheel to zoom. The iPad already
/// drags and pinches charts natively, so this does nothing there.
struct MacChartControls: ViewModifier {
    @Binding var window: GraphWindow
    let domain: ClosedRange<Date>
    @State private var startedAt: Date?   // the window's start when the drag began
    @State private var pointerX: CGFloat?   // pointer position over the chart; nil when outside
    @State private var plotFrame = CGRect.zero
    @State private var wheelMonitor: Any?

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onContinuousHover { phase in
                if case .active(let location) = phase { pointerX = location.x } else { pointerX = nil }
            }
            // Where the plot sits inside the chart (after the y labels), to turn the pointer into a time.
            .chartOverlay { proxy in
                GeometryReader { geo in
                    let plot = proxy.plotFrame.map { geo[$0] } ?? .zero
                    Color.clear
                        .onAppear { plotFrame = plot }
                        .onChange(of: plot) { plotFrame = plot }
                }
                .allowsHitTesting(false)
            }
            .onAppear { wheelMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: zoom) }
            .onDisappear { wheelMonitor.map(NSEvent.removeMonitor) }
            .chartGesture { proxy in
                DragGesture()
                    .onChanged { drag in
                        if startedAt == nil { startedAt = window.start }
                        // Seconds per point of plot width, so the data follows the pointer.
                        let secondsPerPoint = window.length / max(proxy.plotSize.width, 1)
                        window.start = startedAt!.addingTimeInterval(-drag.translation.width * secondsPerPoint)
                    }
                    .onEnded { _ in startedAt = nil }
            }
        #else
        content
        #endif
    }

    #if os(macOS)
    /// SwiftUI has no scroll-wheel gesture, so watch the app's wheel events and take the
    /// ones over this chart: wheel up zooms in, down zooms out, about the time under the
    /// pointer. Returning nil stops the page scrolling at the same time; elsewhere the
    /// wheel still scrolls the page.
    private func zoom(_ event: NSEvent) -> NSEvent? {
        guard let pointerX, event.scrollingDeltaY != 0, plotFrame.width > 0 else { return event }
        let anchor = min(max((pointerX - plotFrame.minX) / plotFrame.width, 0), 1)
        // A trackpad or Magic Mouse sends many small pixel deltas; a wheel sends about 0.1
        // per click, more when rolled fast (measured), so about 10% zoom per click.
        let perStep = event.hasPreciseScrollingDeltas ? 0.01 : 1.0
        window = window.zoomed(by: exp(event.scrollingDeltaY * perStep), at: anchor, within: domain)
        return nil
    }
    #endif
}
