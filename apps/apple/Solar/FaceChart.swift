import Charts
import SwiftUI

/// Average watts per panel for each roof face across the day.
struct FaceChart: View {
    let points: [FacePoint]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Panels by roof face (W per panel)").font(.headline)
            Chart(points) { p in
                LineMark(x: .value("Time", p.timestamp), y: .value("W", p.watts), series: .value("Face", p.face))
                    .foregroundStyle(by: .value("Face", p.face))
            }
            .chartForegroundStyleScale(["South": Color.orange, "West": Color.purple, "North": Color.teal])
            .frame(height: 200)
        }
    }
}
