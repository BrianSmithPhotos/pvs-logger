import Foundation
import Testing
@testable import Solar

struct FaceTotalsTests {
    let t0 = Date(timeIntervalSince1970: 0)
    let faces = ["n1": "North", "n2": "North", "s1": "South", "w1": "West"]

    @Test func sumsEachFacesPanelsInWatts() {
        let rows = [PanelRow(timestamp: t0, serial: "n1", pKw: 0.02), PanelRow(timestamp: t0, serial: "n2", pKw: 0.03)]
        let points = Day.faceTotals(rows, faces: faces)
        #expect(points.count == 1)
        #expect(abs(points[0].watts - 50) < 1e-9)
    }

    /// Swift Charts stacks in data order, so South must come first at each time.
    @Test func sortsByTimeThenSouthWestNorth() {
        let t1 = t0.addingTimeInterval(300)
        let rows = ["n1", "w1", "s1"].flatMap { s in [t1, t0].map { PanelRow(timestamp: $0, serial: s, pKw: 0.1) } }
        let order = Day.faceTotals(rows, faces: faces).map { "\($0.timestamp == t0 ? 0 : 1) \($0.face)" }
        #expect(order == ["0 South", "0 West", "0 North", "1 South", "1 West", "1 North"])
    }
}
