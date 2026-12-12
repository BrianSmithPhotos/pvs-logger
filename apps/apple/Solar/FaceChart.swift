import Charts
import SwiftUI

/// Average watts per panel for each roof face across the day.
struct FaceChart: View {
    let points: [FacePoint]
    let panelCounts: [String: Int]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Panels by roof face (W per panel)").font(.headline)
            Chart(points) { p in
                LineMark(x: .value("Time", p.timestamp), y: .value("W", p.watts), series: .value("Face", p.face))
                    .foregroundStyle(by: .value("Face", p.face))
            }
            .chartForegroundStyleScale(["South": Color.orange, "West": Color.purple, "North": Color.teal])
            .chartLegend(position: .top, alignment: .leading) {
                ChartLegend(keys: [("South", Color.orange), ("West", .purple), ("North", .teal)]
                    .map { .init(name: "\($0.0) (\(panelCounts[$0.0] ?? 0))", color: $0.1, mark: .line) })
            }
            .frame(height: 200)
        }
    }
}
