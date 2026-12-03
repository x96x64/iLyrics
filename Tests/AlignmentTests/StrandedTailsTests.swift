import Testing

@testable import AlignmentCore

/// Repair of stranded line tails on synthetic spans and emissions.
struct StrandedTailsTests {
    /// Line 0 has characters "a" and "b" (labels 1 and 2), line 1 has "c" (label 3).
    static let targets = TextTargets(tokens: ["A", "B", "|", "C"], owners: [0, 0, nil, 1])

    /// Spans in frames; the ordinary path rests "b" 100 frames (2 s) after "a".
    static let stranded = [[10, 12], [110, 112], [112, 114], [120, 122]]
    static let repaired = [[10, 12], [14, 16], [16, 18], [120, 122]]

    @Test func interiorBlankCostBringsTheTailBack() throws {
        // "a" is sung at frames 0-1; "b" is sung weakly at frames 3-4 and strongly at frames 40-41.
        func frame(_ best: Int, _ score: Double) -> [Double] {
            (0..<3).map { $0 == best ? score : ($0 == 0 ? -4 : -9) }
        }
        var emissions = [[Double]](repeating: frame(0, -0.01), count: 50)
        emissions[0] = frame(1, -0.05)
        emissions[1] = frame(1, -0.05)
        emissions[3] = frame(2, -0.6)
        emissions[4] = frame(2, -0.6)
        emissions[40] = frame(2, -0.05)
        emissions[41] = frame(2, -0.05)
        let free = try #require(try ctcPath(emissions, targets: [1, 2]))
        let costly = try #require(
            try ctcPath(emissions, targets: [1, 2], interiorBlanks: [1], interiorCost: StrandedTails.interiorBlankCost))
        #expect(free[1][0] >= 40)
        #expect(costly[1][0] <= 5)
    }

    @Test func interiorBlanksAreBetweenLabelsOfOneLine() {
        #expect(StrandedTails.interiorBlanks(Self.targets) == [1])
    }

    @Test func strandedTailTakesTheSecondPath() {
        let merged = StrandedTails.repair(Self.stranded, targets: Self.targets) { Self.repaired }
        #expect(merged[0...1] == Self.repaired[0...1])
        #expect(merged[2...3] == Self.stranded[2...3])
    }

    @Test func startMoveBeyondTheGuardKeepsTheOrdinaryPath() {
        // The second path starts the line 30 frames (0.6 s) earlier.
        var other = Self.repaired
        other[0] = [40, 42]
        other[1] = [44, 46]
        let merged = StrandedTails.repair(Self.stranded, targets: Self.targets) { other }
        #expect(merged == Self.stranded)
    }

    @Test func linesWithoutAStrandedTailNeverCallTheSecondPath() {
        let firm = [[10, 12], [20, 22], [22, 24], [30, 32]]
        var called = false
        let merged = StrandedTails.repair(firm, targets: Self.targets) {
            called = true
            return Self.repaired
        }
        #expect(merged == firm)
        #expect(!called)
    }

    @Test func gapsBeyondTheUnitRepairLimitAreLeftToIt() {
        var far = Self.stranded
        far[1] = [310, 312]
        var called = false
        let merged = StrandedTails.repair(far, targets: Self.targets) {
            called = true
            return Self.repaired
        }
        #expect(merged == far)
        #expect(!called)
    }

    @Test func secondPathOverlappingTheNextLineIsRejected() {
        var other = Self.repaired
        other[1] = [118, 124]
        let merged = StrandedTails.repair(Self.stranded, targets: Self.targets) { other }
        #expect(merged == Self.stranded)
    }

    @Test func repairIsDeterministic() {
        let a = StrandedTails.repair(Self.stranded, targets: Self.targets) { Self.repaired }
        let b = StrandedTails.repair(Self.stranded, targets: Self.targets) { Self.repaired }
        #expect(a == b)
    }
}
