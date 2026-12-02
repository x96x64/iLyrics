import Testing

@testable import AlignmentCore

/// Interior fallback runs on original numerical activity fixtures; no recordings or model inference are required.
struct InteriorFallbackTests {
    private typealias F = FallbackPlacementTests

    private func compacted(_ rows: [LineAlignment], _ duration: Int, _ regions: [[Int]], protected: Set<Int> = [])
        -> [Int: [Int]]
    {
        TTMLExport.compactInteriorFallbacks(
            rows, fills: TTMLExport.fillUnresolved(rows, duration: duration), level: F.levels(duration, regions),
            reference: 0, protectedLines: protected)
    }

    private let gap = [F.row(0, [0, 2_000_000]), F.row(1), F.row(2, [40_000_000, 42_000_000])]

    @Test func longGapPlacesTheRunAgainstTheMoreActiveSide() {
        #expect(compacted(gap, 42_000_000, [[36_000_000, 40_000_000]])[1] == [37_500_001, 40_000_000])
        #expect(compacted(gap, 42_000_000, [[2_000_000, 6_000_000]])[1] == [2_000_001, 4_500_000])
    }

    @Test func tieFavoursTheFollowingNeighbour() {
        #expect(compacted(gap, 42_000_000, [])[1] == [37_500_001, 40_000_000])
    }

    @Test func runsKeepPerLineSpacing() {
        let rows = [F.row(0, [0, 2_000_000]), F.row(1), F.row(2), F.row(3, [40_000_000, 42_000_000])]
        let result = compacted(rows, 42_000_000, [])
        #expect(result[1] == [35_000_001, 37_500_000])
        #expect(result[2] == [37_500_001, 40_000_000])
    }

    @Test func shortGapsBoundaryRunsAndProtectedLinesAreUnchanged() {
        let short = [F.row(0, [0, 2_000_000]), F.row(1), F.row(2, [4_000_000, 6_000_000])]
        #expect(compacted(short, 6_000_000, []) == TTMLExport.fillUnresolved(short, duration: 6_000_000))
        let trailing = [F.row(0, [0, 2_000_000]), F.row(1)]
        #expect(compacted(trailing, 40_000_000, []) == TTMLExport.fillUnresolved(trailing, duration: 40_000_000))
        #expect(compacted(gap, 42_000_000, [], protected: [1]) == TTMLExport.fillUnresolved(gap, duration: 42_000_000))
    }
}
