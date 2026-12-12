import SwiftUI

/// Today's energy so far, in kWh.
struct TodayTotals: View {
    let day: Day

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Today").font(.headline)
            HStack(spacing: 12) {
                total("Solar", \.pvEn)
                total("Home", \.siteLoadEn)
                total("From grid", \.gridImportEn)
                total("To grid", \.gridExportEn)
            }
            // Proven on 2026-12-11: the grid meter posts a reading every 5 min, about 5 min late.
            Text("Grid totals come from the meter and can lag up to 10 minutes.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func total(_ title: String, _ counter: KeyPath<SystemRow, Double>) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(day.total(counter), format: .number.precision(.fractionLength(1))) kWh").font(.title3.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }
}
