import Testing

@testable import AlignmentCore

/// Japanese unit repair on synthetic forced units.
struct JapaneseRefinementTests {
    func row(_ units: [[Int]]) -> LineAlignment {
        let words = units.enumerated().map { WordSpan(startUTF16: $0.offset, lengthUTF16: 1, interval: $0.element) }
        return LineAlignment(
            id: 0, text: "あいうえお", alignmentText: "あいうえお", proposal: [units[0][0], units.last![1]],
            estimate: [units[0][0], units.last![1]], flags: [], support: nil, similarity: nil, words: words,
            wordEstimates: words, onsetTrim: nil, offsetExtension: nil)
    }

    @Test func movesUnitsStrandedAcrossAnInterlude() {
        // Three units sung from 1.0 s; the forced path leaves the last two 12 s later.
        var r = row([
            [1_000_000, 1_300_000], [1_300_000, 1_600_000], [1_600_000, 2_000_000], [14_000_000, 14_200_000],
            [14_200_000, 15_000_000],
        ])
        VocalRules.refineJapanese(&r)
        #expect(r.flags.contains("japanese_split_units"))
        #expect(r.wordEstimates!.map(\.interval)[3...] == [[2_000_000, 2_300_000], [2_300_000, 2_600_000]])
        #expect(r.estimate == [1_000_000, 2_600_000])
    }

    @Test func keepsAHeldNoteShorterThanTheGap() {
        let units = [[1_000_000, 1_500_000], [1_500_000, 5_800_000], [5_800_000, 6_200_000]]
        var r = row(units)
        VocalRules.refineJapanese(&r)
        #expect(r.flags.isEmpty)
        #expect(r.wordEstimates!.map(\.interval) == units)
        #expect(r.estimate == [1_000_000, 6_200_000])
    }

    @Test func movesALeadingMinorityBeforeTheMajority() {
        var r = row([[0, 300_000], [6_000_000, 6_200_000], [6_200_000, 6_400_000], [6_400_000, 7_000_000]])
        VocalRules.refineJapanese(&r)
        #expect(r.wordEstimates![0].interval == [5_800_000, 6_000_000])
        #expect(r.estimate == [5_800_000, 7_000_000])
    }

    @Test func leavesRowsWithoutWordTimingUnchanged() {
        var r = row([[0, 300_000], [9_000_000, 9_300_000]])
        r.wordEstimates = nil
        let before = r
        VocalRules.refineJapanese(&r)
        #expect(r == before)
    }
}
